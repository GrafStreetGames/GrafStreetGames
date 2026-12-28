--!strict
--!native
-- Keeps copies of the scene for the see-through views, because a ViewportFrame only draws its own children.
-- Every view needs its own copies: an instance has one parent.
--
-- A map can hold tens of thousands of parts, so a view only gets what can be made out from its exit: everything close,
-- and further away only what is large enough. The most noticeable parts come first, a few milliseconds' worth per frame.
-- Characters are always copied, whole, into every view.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RemoteBody = require(script.Parent.Parent.RemoteBody)

local PortalLook = require(script.Parent.PortalLook)
local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)
local Projection = require(script.Parent.Projection)
local ViewLighting = require(script.Parent.ViewLighting)

-- One part of a character and its copy in each view, in the same order as `targets`.
type Pair = { source: BasePart, copies: { BasePart } }

-- A part of the scenery. The centre and size are kept here because reading them from 20,000 parts is slow.
type Scenery = {
	source: BasePart,
	place: number, -- where it is in `scenery`
	center: Vector3,
	width: number, -- lit things count as wider, because they stand out at night
	copies: { [number]: BasePart }, -- by view
	changed: RBXScriptConnection?, -- while there are copies
}
type View = {
	target: ViewportFrame,
	exit: CFrame?,
	hidden: Instance?, -- the exit portal itself: the eye looks out of it, so it is not in the picture
	lamps: { ViewLighting.Lamp },
	queue: { Scenery }, -- to copy if chosen, or else to remove, starting with the last
	chosen: { [Scenery]: true },
	count: number,
	moving: { [Scenery]: true },
	ready: boolean, -- has enough to be shown
	enough: number, -- it is ready once the queue is this short
	mustChoose: boolean,
	isFull: boolean, -- something new found no room
	chosenAt: number,
	chosenFrom: Vector3, -- where the exit was then
	limit: number, -- copies it may hold
}

local SceneCopy = {}
SceneCopy.__index = SceneCopy

type Data = {
	targets: { ViewportFrame },
	views: { View },
	pending: { [BasePart]: true },
	scenery: { Scenery },
	find: { [BasePart]: Scenery },
	lights: { [Light]: true },
	checked: number, -- how far the round that catches slow changes has come
	actors: {
		[Model]: {
			models: { Model },
			pairs: { Pair },
			connections: { RBXScriptConnection },
			sample: (() -> { [BasePart]: BasePart }?)?,
			dispose: (() -> ())?,
		},
	},
	staleActors: { [Model]: true },
}
export type SceneCopy = typeof(setmetatable({} :: Data, SceneCopy))

local ACTOR_RADIUS = 8 -- reaches every part of a character from any other

local MIRRORED: { [string]: true } = {
	CFrame = true,
	Size = true,
	Color = true,
	Transparency = true,
	Material = true,
	MaterialVariant = true,
}
-- What a copy keeps besides its parts. Scripts, sounds, lights, joints and effects are dropped.
local KEPT_IN_PART = { "DataModelMesh", "Decal", "SurfaceAppearance" }
local KEPT_IN_ACTOR = {
	"BasePart",
	"DataModelMesh",
	"Decal",
	"SurfaceAppearance",
	"Humanoid",
	"Accoutrement",
	"Model",
	"Folder",
	"CharacterAppearance",
	"Attachment",
	"BaseWrap",
}

-- A change to any of these on a character means copying it again.
local SHOWN_IN_ACTOR = { "BasePart", "DataModelMesh", "Decal", "SurfaceAppearance", "CharacterAppearance" }

local function isAny(instance: Instance, classes: { string }): boolean
	for _, class in classes do
		if instance:IsA(class) then
			return true
		end
	end
	return false
end

local function strip(copy: Instance, kept: { string })
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag) -- or code that looks things up by tag would find the copies
	end
	for _, child in copy:GetChildren() do
		if isAny(child, kept) then
			strip(child, kept)
		else
			child:Destroy()
		end
	end
end

-- The outermost model with a Humanoid that holds this part. Clothing and body colours only draw on whole characters.
local function actorOf(part: Instance): Model?
	local actor: Model? = nil
	local ancestor = part.Parent
	while ancestor and ancestor ~= workspace do
		if ancestor:IsA("Model") and ancestor:FindFirstChildOfClass("Humanoid") then
			actor = ancestor
		end
		ancestor = ancestor.Parent
	end
	return actor
end

-- The parts that end up in a clone, in the same order as in the clone.
local function archivableParts(model: Instance, parts: { BasePart }?): { BasePart }
	local found = parts or {}
	for _, child in model:GetChildren() do
		if child.Archivable then
			if child:IsA("BasePart") then
				table.insert(found, child)
			end
			archivableParts(child, found)
		end
	end
	return found
end

-- Keeps the copies looking like their source.
local function mirror(pair: Pair): RBXScriptConnection
	return pair.source.Changed:Connect(function(property)
		if MIRRORED[property] then
			for _, copy in pair.copies do
				(copy :: any)[property] = (pair.source :: any)[property]
			end
		end
	end)
end

local function cloneActor(actor: Model): Model?
	local archivable = actor.Archivable
	actor.Archivable = true -- characters can't be cloned by default
	local copy = actor:Clone()
	actor.Archivable = archivable
	return copy
end

local function widthOf(part: BasePart): number
	return part.Size.Magnitude * (if part.Material == Enum.Material.Neon then PortalView.LitWidth else 1)
end

-- How noticeable a part is from an exit: its distance measured in its own widths. nil if it can't be made out.
local function remoteness(item: Scenery, exit: CFrame): number?
	local offset = item.center - exit.Position
	if offset:Dot(exit.LookVector) < -item.width / 2 then
		return nil -- behind the exit wall
	end
	local value = math.max(0, offset.Magnitude - item.width / 2) / item.width
	return if value < PortalView.Detail then value else nil
end

-- With streaming, the place an exit is at may not have reached this client yet. Its wall tells.
local function isLoaded(exit: CFrame): boolean
	return #workspace:GetPartBoundsInBox(exit, Vector3.new(4, 4, 1)) > 0
end

-- `targets` are the ViewportFrames to fill.
function SceneCopy.new(targets: { ViewportFrame }): SceneCopy
	local self = setmetatable(
		{
			targets = targets,
			views = {},
			pending = {},
			scenery = {},
			find = {},
			lights = {},
			checked = 0,
			actors = {},
			staleActors = {},
		} :: Data,
		SceneCopy
	)
	for index, target in targets do
		self.views[index] = {
			target = target,
			exit = nil,
			hidden = nil,
			lamps = {},
			queue = {},
			chosen = {},
			count = 0,
			moving = {},
			ready = false,
			enough = 0,
			mustChoose = false,
			isFull = false,
			chosenAt = 0,
			chosenFrom = Vector3.zero,
			limit = PortalView.MaxCopies,
		}
	end

	for _, descendant in workspace:GetDescendants() do
		self:_added(descendant)
	end
	workspace.DescendantAdded:Connect(function(descendant)
		self:_added(descendant)
	end)
	workspace.DescendantRemoving:Connect(function(descendant)
		self:_removing(descendant)
	end)
	RunService.Heartbeat:Connect(function()
		self:_build()
	end)
	return self
end

function SceneCopy._added(self: SceneCopy, descendant: Instance)
	if descendant:IsA("Terrain") then
		return -- can't be drawn in a ViewportFrame
	end
	if descendant:IsA("BasePart") then
		self.pending[descendant] = true
	elseif descendant:IsA("Light") and descendant.Name ~= "flash" then -- a portal's flash is gone in a moment
		self.lights[descendant] = true
	elseif descendant:IsA("Humanoid") and descendant.Parent then
		-- Parts that arrived before their Humanoid were taken for scenery.
		for _, part in descendant.Parent:GetDescendants() do
			if part:IsA("BasePart") then
				self:_forgetScenery(part)
				self.pending[part] = true
			end
		end
	end
end

function SceneCopy._removing(self: SceneCopy, descendant: Instance)
	if descendant:IsA("BasePart") then
		self.pending[descendant] = nil
		self:_forgetScenery(descendant)
	elseif descendant:IsA("Light") then
		self.lights[descendant] = nil
	elseif descendant:IsA("Model") then
		self.staleActors[descendant] = nil
		self:_forgetActor(descendant)
	end
end

function SceneCopy._forgetScenery(self: SceneCopy, part: BasePart)
	local item = self.find[part]
	if not item then
		return
	end
	for index in table.clone(item.copies) do
		self:_drop(item, index)
	end
	-- The last one takes its place, so the list stays without gaps.
	local last = table.remove(self.scenery) :: Scenery
	if last ~= item then
		self.scenery[item.place] = last
		last.place = item.place
	end
	self.find[part] = nil
end

function SceneCopy._forgetActor(self: SceneCopy, actor: Model)
	local entry = self.actors[actor]
	if entry then
		if entry.dispose then
			entry.dispose()
		end
		for _, model in entry.models do
			model:Destroy()
		end
		for _, connection in entry.connections do
			connection:Disconnect()
		end
		self.actors[actor] = nil
	end
end

-- Takes one copy out of one view.
function SceneCopy._drop(self: SceneCopy, item: Scenery, index: number)
	local copy = item.copies[index]
	if copy then
		copy:Destroy()
		item.copies[index] = nil
		self.views[index].count -= 1
		self.views[index].moving[item] = nil
		if item.changed and next(item.copies) == nil then
			item.changed:Disconnect()
			item.changed = nil
		end
	end
end

-- Whether a piece of scenery belongs in a view.
function SceneCopy._belongs(_self: SceneCopy, item: Scenery, view: View): boolean
	local source = item.source
	return view.exit ~= nil
		and source.Transparency < 1
		and source.Archivable
		and not (view.hidden and source:IsDescendantOf(view.hidden))
		and remoteness(item, view.exit) ~= nil
end

function SceneCopy._put(self: SceneCopy, item: Scenery, index: number)
	local view = self.views[index]
	local source = item.source
	if item.copies[index] or view.count >= view.limit or not self:_belongs(item, view) then
		return
	end
	local still = PortalLook.still(source)
	local copy = (still or source):Clone()
	if still then
		copy.Size, copy.CFrame = source.Size, source.CFrame
	end
	strip(copy, KEPT_IN_PART)
	copy.Anchored = true
	copy.Reflectance = 0 -- a view has no scene to reflect, only a grey sky
	copy.Color = ViewLighting.bake(source, view.lamps, (view.exit :: CFrame).Position)
	copy.Parent = view.target
	item.copies[index] = copy
	view.count += 1
	if not source.Anchored then
		view.moving[item] = true
	end
	if not item.changed then
		item.changed = source.Changed:Connect(function(property)
			if property == "Anchored" then
				for other in item.copies do
					self.views[other].moving[item] = if source.Anchored then nil else true
				end
			elseif MIRRORED[property] then
				for other, each in item.copies do
					local at = self.views[other]
					if property == "Color" or property == "Material" then
						each.Material = source.Material
						each.Color = ViewLighting.bake(source, at.lamps, (at.exit :: CFrame).Position)
					else
						(each :: any)[property] = (source :: any)[property]
					end
				end
			end
		end)
	end
end

-- Points a view at an exit. Copies the old exit had in common stay; the rest go once the new ones are in.
-- `hidden` is the exit portal's own look. `isRiding` is for an exit under a shuttle, which moves every frame: the
-- view stays up, and what to copy is chosen again only now and then.
function SceneCopy.look(self: SceneCopy, index: number, exit: CFrame, hidden: Instance?, isRiding: boolean?)
	local view = self.views[index]
	if view.exit == exit and view.hidden == hidden then
		return
	end
	if isRiding and view.exit and view.hidden == hidden then
		view.exit = exit
		if
			(exit.Position - view.chosenFrom).Magnitude > PortalView.RidingStep
			and os.clock() - view.chosenAt > PortalView.RidingPause
		then
			view.lamps = ViewLighting.lampsNear(self.lights, exit)
			view.mustChoose = true
		end
		return
	end
	view.limit = if isRiding then PortalView.RidingCopies else PortalView.MaxCopies
	view.exit, view.hidden, view.ready = exit, hidden, false
	view.queue = {}
	for _, descendant in if hidden then hidden:GetDescendants() else {} do
		self:_added(descendant) -- a portal placed on this frame hasn't been reported yet
	end
	view.lamps = ViewLighting.lampsNear(self.lights, exit)
	view.mustChoose = true
end

-- Queues up the most noticeable parts for a view, and what has to go.
function SceneCopy._choose(self: SceneCopy, index: number)
	local view = self.views[index]
	local exit = view.exit :: CFrame
	view.mustChoose, view.isFull, view.chosenAt = false, false, os.clock()
	view.chosenFrom = exit.Position

	-- Sorted by whole widths of distance, which is close enough and takes one pass.
	local buckets: { { Scenery } } = {}
	for _, item in self.scenery do
		local value = remoteness(item, exit)
		if value then
			local bucket = math.floor(value)
			local list = buckets[bucket]
			if not list then
				list = {}
				buckets[bucket] = list
			end
			table.insert(list, item)
		end
	end
	local queue: { Scenery } = {}
	local room = view.limit - PortalView.SpareCopies
	local chosen: { [Scenery]: true } = {}
	view.chosen = chosen
	for bucket = 0, PortalView.Detail do
		for _, item in buckets[bucket] or {} do
			if room > 0 then
				room -= 1
				chosen[item] = true
				table.insert(queue, item)
			end
		end
	end
	-- What this view no longer needs makes room at once if it must, or later if it can wait.
	local spare: { Scenery } = {}
	for _, item in self.scenery do
		if item.copies[index] and not chosen[item] then
			table.insert(spare, item)
		end
	end
	view.queue = {}
	local isFull = #queue + #spare > view.limit
	if not isFull then
		table.move(spare, 1, #spare, 1, view.queue)
	end
	for place = #queue, 1, -1 do
		table.insert(view.queue, queue[place])
	end
	view.enough = math.max(0, #view.queue - PortalView.ReadyCopies)
	if isFull then
		table.move(spare, 1, #spare, #view.queue + 1, view.queue)
	end
end

-- Whether a view has enough to be shown: what is close and what is large. Small things keep arriving for a moment.
function SceneCopy.isReady(self: SceneCopy, index: number): boolean
	return self.views[index].ready
end

-- Does a few milliseconds of work per frame, so neither a new portal nor a loading map stalls the game.
function SceneCopy._build(self: SceneCopy)
	local start = os.clock()
	local budget = PortalView.CopyTime
	local function hasTime(): boolean
		return os.clock() - start < budget
	end
	for actor in self.staleActors do
		self.staleActors[actor] = nil
		self:_forgetActor(actor)
		if actor:IsDescendantOf(workspace) then
			self:_copyActor(actor)
		end
	end

	local camera = workspace.CurrentCamera
	for part in self.pending do
		self.pending[part] = nil
		if part:IsDescendantOf(workspace) and not (camera and part:IsDescendantOf(camera)) then -- first-person models are only for this screen
			local actor = actorOf(part)
			if actor then
				self.staleActors[actor] = true -- copied whole next frame, once all its parts are in
			elseif not self.find[part] then
				local item: Scenery = {
					source = part,
					place = #self.scenery + 1,
					center = part.Position,
					width = widthOf(part),
					copies = {},
					changed = nil,
				}
				self.scenery[item.place] = item
				self.find[part] = item
				for index, view in self.views do
					self:_put(item, index)
					view.isFull = view.isFull or view.count >= view.limit
				end
			end
		end
		if not hasTime() then
			break
		end
	end

	-- Choosing goes through every part of the map, so only one view does it per frame.
	for index, view in self.views do
		if view.mustChoose or (view.isFull and os.clock() - view.chosenAt > 1) then
			self:_choose(index)
			break
		end
	end
	local function work(index: number, untilLeft: number)
		local view = self.views[index]
		while #view.queue > untilLeft and hasTime() do
			local item = table.remove(view.queue) :: Scenery
			if self.find[item.source] == item then
				if view.chosen[item] then
					self:_put(item, index)
				else
					self:_drop(item, index)
				end
			end
		end
	end
	-- First whatever keeps a view from being shown, with more time for it. A map that is still arriving isn't ready.
	for index, view in self.views do
		if view.exit and not view.ready and not view.mustChoose then
			budget = PortalView.CopyTimeWaiting
			work(index, view.enough)
			view.ready = #view.queue <= view.enough and next(self.pending) == nil and isLoaded(view.exit)
		end
	end
	for index in self.views do
		work(index, 0)
	end

	-- A slow round over everything catches what no event reports: rubble that has rolled away, parts that were moved
	-- or became visible.
	for _ = 1, math.min(#self.scenery, PortalView.CheckedPerFrame) do
		self.checked = self.checked % #self.scenery + 1
		local item = self.scenery[self.checked]
		item.center, item.width = item.source.Position, widthOf(item.source)
		for index, view in self.views do
			if not self:_belongs(item, view) then
				self:_drop(item, index)
			elseif view.ready and view.count < view.limit - PortalView.SpareCopies then
				self:_put(item, index)
			end
		end
	end
end

function SceneCopy._copyActor(self: SceneCopy, actor: Model)
	local sources = archivableParts(actor)
	local pairs: { Pair } = {}
	for index, source in sources do
		pairs[index] = { source = source, copies = {} }
	end
	local models: { Model } = {}
	for index, target in self.targets do
		local model = cloneActor(actor)
		if not model then
			break
		end
		for partIndex, copy in archivableParts(model) do
			copy.Anchored = true
			copy.LocalTransparencyModifier = 0
			pairs[partIndex].copies[index] = copy
		end
		strip(model, KEPT_IN_ACTOR)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.EvaluateStateMachine = false
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		model.Parent = target
		models[index] = model
	end

	-- Listening on the character itself still says whose part it was once a weapon has been put away.
	local function refresh(descendant: Instance)
		if isAny(descendant, SHOWN_IN_ACTOR) then
			self.staleActors[actor] = true
		end
	end
	local connections = {
		actor.DescendantAdded:Connect(refresh),
		actor.DescendantRemoving:Connect(function(descendant)
			refresh(descendant)
			if descendant:IsA("BasePart") then
				self.pending[descendant] = true -- it may have been dropped, and is scenery now
			end
		end),
	}
	for _, pair in pairs do
		table.insert(connections, mirror(pair))
	end
	local player = Players:GetPlayerFromCharacter(actor)
	local entry = {
		models = models,
		pairs = pairs,
		connections = connections,
		sample = nil :: (() -> { [BasePart]: BasePart }?)?,
		dispose = nil :: (() -> ())?,
	}
	if player then
		entry.sample, entry.dispose = RemoteBody.portalSource(player, actor)
	end
	self.actors[actor] = entry
end

-- Moves the copies of everything that moves, in one view. Call it for views that are showing, after placing the camera.
function SceneCopy.follow(self: SceneCopy, index: number)
	local camera = (self.targets[index].CurrentCamera :: Camera).CFrame
	for item in self.views[index].moving do
		local copy = item.copies[index]
		if copy.CFrame ~= item.source.CFrame then
			copy.CFrame = item.source.CFrame
		end
	end
	for _, actor in self.actors do
		local first = actor.pairs[1]
		local copy = if first then first.copies[index] else nil
		-- Moving characters is most of a view's cost, so skip those out of sight. A copy that was left in sight
		-- still has to go.
		if
			copy
			and (
				Projection.canSee(camera, first.source.Position, ACTOR_RADIUS)
				or Projection.canSee(camera, copy.Position, ACTOR_RADIUS)
			)
		then
			local animated = if actor.sample then actor.sample() else nil
			for _, pair in actor.pairs do
				local part = pair.copies[index]
				local source = (animated and animated[pair.source]) or pair.source
				if part and part.CFrame ~= source.CFrame then
					part.CFrame = source.CFrame
				end
			end
		end
	end
end

return SceneCopy
