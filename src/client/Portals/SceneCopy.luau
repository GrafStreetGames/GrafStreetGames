--!strict
--!native
-- Keeps copies of the scene for the see-through views, because a ViewportFrame only draws its own children.
-- Every view needs its own copies: an instance has one parent.
--
-- A map can hold tens of thousands of parts, so a view only gets what can be made out from its exit: everything close,
-- and further away only what is large enough. The most noticeable parts come first, a few milliseconds' worth per frame.
-- What walls hide from the exit is left out: that is most of a city, and drawing it would take the room and the time.
-- Characters are always copied, whole, into every view.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PracticeView = require(script.Parent.Parent.PracticeView)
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
	moves: boolean, -- was seen in another place, so what hides it now says nothing
	changed: RBXScriptConnection?, -- while there are copies
}
type View = {
	target: ViewportFrame,
	exit: CFrame?,
	entry: Vector3, -- where the view is looked at, for its light
	isSeen: boolean, -- is on the screen now, so it goes first
	distance: number, -- from the player to the opening
	copied: { Scenery }, -- everything with a copy in this view, and some that had one
	fit: { distance: number, count: number, rounds: number }, -- what the last rounds over them were for
	fitted: number, -- how far the round over them has come
	sizes: { [number]: number }, -- in this round, how many there are of each smallness
	smallest: number, -- things smaller than this stay out of the picture
	hidden: Instance?, -- the exit portal itself: the eye looks out of it, so it is not in the picture
	lamps: { ViewLighting.Lamp },
	pool: { BasePart }, -- the light on the ground in front of the exit
	queue: { Scenery }, -- to copy if chosen and in sight, or else to remove, starting with the last
	chosen: { [Scenery]: true },
	count: number,
	added: number, -- of those, how many since it last chose
	moving: { [Scenery]: true },
	ready: boolean, -- has enough to be shown
	enough: number, -- it is ready once the queue is this short, or enough parts are in
	mustChoose: boolean,
	isStale: boolean, -- something new found no room, or something in sight is gone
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
			sample: ((Model) -> { [BasePart]: BasePart }?)?,
			dispose: (() -> ())?,
		},
	},
	staleActors: { [Model]: true },
}
export type SceneCopy = typeof(setmetatable({} :: Data, SceneCopy))

local SIZE_STEPS = 8 -- how finely smallness is told apart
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
	"SurfaceGui",
	"GuiObject",
	"UICorner",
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
		if property ~= "CFrame" and MIRRORED[property] then
			for _, copy in pair.copies do
				(copy :: any)[property] = (pair.source :: any)[property]
			end
		end
	end)
end

-- Layered garments retain their bind pose in a ViewportFrame. Use the
-- animated body mesh as a fitted silhouette for those garments.
local function fitClothes(model: Model)
	local top, bottom, shoes = false, false, false
	for _, item in model:GetChildren() do
		if not item:IsA("Accessory") then
			continue
		end
		local handle = item:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") or not handle:FindFirstChildOfClass("WrapLayer") then
			continue
		end
		local kind = item.AccessoryType.Name
		if kind == "Jacket" or kind == "Sweater" or kind == "Shirt" or kind == "TShirt" then
			top = true
		elseif kind == "Pants" or kind == "Shorts" or kind == "DressSkirt" then
			bottom = true
		elseif kind == "LeftShoe" or kind == "RightShoe" then
			shoes = true
		else
			continue
		end
		handle.LocalTransparencyModifier = 1
	end
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if top and (part.Name:match("Torso$") or part.Name:match("Arm$")) then
			part.Color = Color3.fromRGB(40, 48, 55)
		elseif bottom and part.Name:match("Leg$") then
			part.Color = Color3.fromRGB(30, 33, 39)
		elseif shoes and part.Name:match("Foot$") then
			part.Color = Color3.fromRGB(108, 115, 120)
		end
	end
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

-- Whether any of an item is in sight from the opening: rays from its middle and corners to the item's. Glass hides
-- nothing. A miss now and then is caught by the slow round, from other points.
local eyes = {
	Vector3.new(0, 0.5, -0.5),
	Vector3.new(-2, 2.5, -0.5),
	Vector3.new(2, -2.5, -0.5),
	Vector3.new(2, 2.5, -0.5),
}
local SPOTS = {
	{ eyes[1], Vector3.zero },
	{ eyes[2], Vector3.new(0.45, 0.45, 0.45) },
	{ eyes[3], Vector3.new(-0.45, -0.45, -0.45) },
	{ eyes[4], Vector3.new(0.45, -0.45, -0.45) },
	{ eyes[1], Vector3.new(-0.45, 0.45, 0.45) },
	{ eyes[1], Vector3.new(0.45, 0.45, 0.45) },
	{ eyes[1], Vector3.new(-0.45, -0.45, -0.45) },
}
local NEARLY = 0.6 -- things set into a wall count as in front of it
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
local function isInSight(item: Scenery, exit: CFrame): boolean
	local source = item.source
	if item.moves or not source.Anchored or (remoteness(item, exit) or 0) < 1 then
		return true
	end
	local at, size = source.CFrame, source.Size
	for _, spot in SPOTS do
		local eye = exit * spot[1]
		local offset = at * (spot[2] * size) - eye
		local hit = workspace:Raycast(eye, offset, sightParams)
		if
			not hit
			or hit.Instance == source
			or hit.Distance > offset.Magnitude - NEARLY
			or hit.Instance.Transparency > 0
		then
			return true
		end
	end
	return false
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
			entry = Vector3.zero,
			isSeen = false,
			distance = 0,
			copied = {},
			fit = { distance = 0, count = 0, rounds = 0 },
			fitted = 0,
			sizes = {},
			smallest = math.huge,
			hidden = nil,
			lamps = {},
			pool = {},
			queue = {},
			chosen = {},
			count = 0,
			added = 0,
			moving = {},
			ready = false,
			enough = 0,
			mustChoose = false,
			isStale = false,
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
	RunService.Heartbeat:Connect(function(deltaTime: number)
		self:_build(math.min(deltaTime, 1 / 20))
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
		self.views[index].isStale = true -- it may have hidden others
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

function SceneCopy._bake(_self: SceneCopy, source: BasePart, view: View): Color3
	return ViewLighting.bake(source, view.lamps, (view.exit :: CFrame).Position, view.entry)
end

-- How far away an item looks from where the player is, in its own widths.
local function smallness(item: Scenery, view: View): number
	local distance = (item.center - (view.exit :: CFrame).Position).Magnitude - item.width / 2
	return (math.max(0, distance) + view.distance) / item.width
end

-- Puts copies into the picture and takes them out, some of them each frame. Every copy in a picture costs time to draw,
-- so the smaller the opening is on the screen, the fewer it holds, the most noticeable ones.
function SceneCopy._fit(self: SceneCopy, index: number)
	local view = self.views[index]
	local copied = view.copied
	local fit = view.fit
	if view.count ~= fit.count or math.abs(view.distance - fit.distance) > fit.distance * 0.05 then
		fit.distance, fit.count, fit.rounds = view.distance, view.count, 0
	elseif fit.rounds > 2 then
		return -- one round finds the size, the next goes by it
	end
	for _ = 1, math.min(#copied, PortalView.FittedPerFrame) do
		view.fitted += 1
		if view.fitted > #copied then
			-- A round is over: see how small things can be for as many as the picture may hold.
			local room = view.limit * math.min(1, PortalView.FullDistance / view.distance) ^ 2
			view.smallest = math.huge
			for step = 0, table.maxn(view.sizes) do
				room -= view.sizes[step] or 0
				if room < 0 then
					view.smallest = step / SIZE_STEPS
					break
				end
			end
			view.sizes, view.fitted = {}, 1
			fit.rounds += 1
		end
		local item = copied[view.fitted]
		local copy = item.copies[index]
		if copy then
			local value = smallness(item, view)
			local step = math.floor(value * SIZE_STEPS)
			view.sizes[step] = (view.sizes[step] or 0) + 1
			local parent = if value < view.smallest then view.target else nil
			if copy.Parent ~= parent then
				copy.Parent = parent
			end
		else
			copied[view.fitted] = copied[#copied]
			copied[#copied] = nil
			view.fitted -= 1
			if #copied == 0 then
				break
			end
		end
	end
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
	copy.Color = self:_bake(source, view)
	copy.Parent = if smallness(item, view) < view.smallest then view.target else nil
	item.copies[index] = copy
	table.insert(view.copied, item)
	view.count += 1
	view.added += 1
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
						each.Color = self:_bake(source, at)
					else
						(each :: any)[property] = (source :: any)[property]
					end
				end
			end
		end)
	end
end

-- Points a view at an exit. Copies the old exit had in common stay; the rest go once the new ones are in.
-- `isCarried` is for an entry under a flying shuttle: the place it is looked at from changes all the time.
-- `hidden` is the exit portal's own look, and `entry` where the view is looked at from. `isRiding` is for an exit under
-- a shuttle, which moves every frame: the view stays up, and what to copy is chosen again only now and then.
function SceneCopy.look(
	self: SceneCopy,
	index: number,
	exit: CFrame,
	entry: Vector3,
	hidden: Instance?,
	isRiding: boolean?,
	isCarried: boolean?
)
	local view = self.views[index]
	if view.exit == exit and view.hidden == hidden and (isCarried or view.entry == entry) then
		view.entry = entry
		return
	end
	if isRiding and view.exit and view.hidden == hidden then
		view.exit, view.entry = exit, entry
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
	view.exit, view.entry, view.hidden, view.ready = exit, entry, hidden, false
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
	for _, disc in view.pool do
		disc:Destroy()
	end
	view.pool = ViewLighting.pool(view.lamps, exit, view.entry, sightParams)
	for _, disc in view.pool do
		disc.Parent = view.target
	end
	view.mustChoose, view.isStale, view.chosenAt = false, false, os.clock()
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
	local chosen: { [Scenery]: true } = {}
	view.chosen = chosen
	for bucket = PortalView.Detail, 0, -1 do
		for _, item in buckets[bucket] or {} do
			chosen[item] = true
			if not item.copies[index] then
				table.insert(queue, item)
			end
		end
	end
	view.enough = math.max(0, #queue - PortalView.ReadyChecks)
	-- What is there already comes first: it gets the new light, or goes and makes room.
	view.copied = {}
	for _, item in self.scenery do
		if item.copies[index] then
			table.insert(queue, item)
			table.insert(view.copied, item)
		end
	end
	view.queue, view.added = queue, 0
end

-- Whether a view has enough to be shown: what is close and what is large. Small things keep arriving for a moment.
function SceneCopy.isReady(self: SceneCopy, index: number): boolean
	return self.views[index].ready
end

function SceneCopy.setSeen(self: SceneCopy, index: number, isSeen: boolean, distance: number)
	local view = self.views[index]
	view.isSeen, view.distance = isSeen, distance
end

-- Does a few milliseconds of work per frame, so neither a new portal nor a loading map stalls the game.
function SceneCopy._build(self: SceneCopy, deltaTime: number)
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	sightParams.FilterDescendantsInstances = characters

	local start = os.clock()
	local budget = PortalView.CopyTime * deltaTime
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
					moves = false,
					changed = nil,
				}
				self.scenery[item.place] = item
				self.find[part] = item
				for index, view in self.views do
					-- A portal's own parts must show at once. Scenery that streams in is looked at in its turn.
					if view.exit and isInSight(item, view.exit) then
						self:_put(item, index)
					end
					view.isStale = view.isStale or view.count >= view.limit
				end
			end
		end
		if not hasTime() then
			break
		end
	end

	-- Choosing goes through every part of the map, so only one view does it per frame.
	for index, view in self.views do
		if
			view.mustChoose
			or (view.isStale and #view.queue == 0 and os.clock() - view.chosenAt > PortalView.LookAgainTime)
		then
			self:_choose(index)
			break
		end
	end
	local function work(index: number, untilLeft: number)
		local view = self.views[index]
		while #view.queue > untilLeft and hasTime() do
			local item = table.remove(view.queue) :: Scenery
			if self.find[item.source] == item then
				local copy = item.copies[index]
				if view.chosen[item] and view.exit and isInSight(item, view.exit) then
					if copy then
						copy.Color = self:_bake(item.source, view)
					elseif view.count < view.limit - PortalView.SpareCopies then
						self:_put(item, index)
					end
				else
					self:_drop(item, index)
				end
			end
		end
	end
	-- First whatever keeps a view from being shown, with more time for it and the ones on the screen in front.
	local order: { number } = {}
	for index, view in self.views do
		table.insert(order, if view.isSeen then 1 else #order + 1, index)
	end
	for _, index in order do
		local view = self.views[index]
		if view.exit and not view.ready and not view.mustChoose then
			budget = PortalView.CopyTimeWaiting * deltaTime
			work(index, view.enough)
			view.ready = isLoaded(view.exit)
				and (
					view.added >= PortalView.ReadyCopies
					or (#view.queue <= view.enough and next(self.pending) == nil)
				)
		end
	end
	for _, index in order do
		work(index, 0)
		if self.views[index].isSeen then
			self:_fit(index)
		end
	end

	-- A slow round over everything catches what no event reports: rubble that has rolled away, parts that were moved
	-- or became visible.
	local looks = PortalView.LooksPerFrame
	for _ = 1, math.min(#self.scenery, PortalView.CheckedPerFrame) do
		if looks <= 0 then
			break
		end
		self.checked = self.checked % #self.scenery + 1
		local item = self.scenery[self.checked]
		local position = item.source.Position
		item.moves = item.moves or not position:FuzzyEq(item.center, 0.1)
		item.center, item.width = position, widthOf(item.source)
		for index, view in self.views do
			if not self:_belongs(item, view) then
				self:_drop(item, index)
			elseif
				not item.copies[index]
				and view.ready
				and #view.queue == 0
				and view.count < view.limit - PortalView.SpareCopies
			then
				looks -= 1
				if isInSight(item, view.exit :: CFrame) then
					self:_put(item, index)
				end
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
		fitClothes(model)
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
		sample = nil :: ((Model) -> { [BasePart]: BasePart }?)?,
		dispose = nil :: (() -> ())?,
	}
	if player then
		entry.sample, entry.dispose = RemoteBody.portalSource(player, actor)
	elseif actor:GetAttribute("PracticeIndex") then
		entry.sample = function()
			return PracticeView.parts(actor)
		end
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
			local animated = if actor.sample then actor.sample(actor.models[index]) else nil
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
