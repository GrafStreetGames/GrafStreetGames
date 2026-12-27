--!strict
-- Keeps copies of everything visible in Workspace, because a ViewportFrame only draws its own children.
-- Every view needs its own copies: an instance has one parent. The copies don't depend on where portals are,
-- so placing a portal copies nothing.

local RunService = game:GetService("RunService")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

-- One source part and its copy in each view. Both lists stay in the same order as `targets`.
type Pair = { source: BasePart, copies: { BasePart } }
local Projection = require(script.Parent.Projection)

local SceneCopy = {}
SceneCopy.__index = SceneCopy

type Data = {
	targets: { ViewportFrame },
	pending: { [BasePart]: true },
	parts: { [BasePart]: { pair: Pair, changed: RBXScriptConnection } },
	moving: { [BasePart]: Pair },
	actors: { [Model]: { models: { Model }, pairs: { Pair } } },
	staleActors: { [Model]: true },
	connections: { RBXScriptConnection },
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
	Reflectance = true,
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

local function strip(copy: Instance, kept: { string })
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag) -- or code that looks things up by tag would find the copies
	end
	for _, child in copy:GetChildren() do
		local keep = false
		for _, class in kept do
			keep = keep or child:IsA(class)
		end
		if keep then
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

local function archivableParts(model: Model): { BasePart }
	local parts: { BasePart } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Archivable then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function cloneActor(actor: Model): Model?
	local archivable = actor.Archivable
	actor.Archivable = true -- characters can't be cloned by default
	local copy = actor:Clone()
	actor.Archivable = archivable
	return copy
end

-- `targets` are the ViewportFrames to fill.
function SceneCopy.new(targets: { ViewportFrame }): SceneCopy
	local self = setmetatable(
		{
			targets = targets,
			pending = {},
			parts = {},
			moving = {},
			actors = {},
			staleActors = {},
			connections = {},
		} :: Data,
		SceneCopy
	)

	for _, descendant in workspace:GetDescendants() do
		self:_added(descendant)
	end
	self.connections = {
		workspace.DescendantAdded:Connect(function(descendant)
			self:_added(descendant)
		end),
		workspace.DescendantRemoving:Connect(function(descendant)
			self:_removing(descendant)
		end),
		RunService.Heartbeat:Connect(function()
			self:_build()
		end),
	}
	return self
end

function SceneCopy._added(self: SceneCopy, descendant: Instance)
	if descendant:IsA("Terrain") then
		return -- can't be drawn in a ViewportFrame
	end
	if descendant:IsA("BasePart") then
		self.pending[descendant] = true
	elseif descendant:IsA("Humanoid") and descendant.Parent then
		-- Parts that arrived before their Humanoid were taken for scenery.
		for _, part in descendant.Parent:GetDescendants() do
			if part:IsA("BasePart") then
				self:_forgetPart(part)
				self.pending[part] = true
			end
		end
	elseif descendant:IsA("CharacterAppearance") then
		local actor = actorOf(descendant)
		if actor then
			self.staleActors[actor] = true
		end
	end
end

function SceneCopy._removing(self: SceneCopy, descendant: Instance)
	if descendant:IsA("BasePart") then
		self.pending[descendant] = nil
		self:_forgetPart(descendant)
		local actor = actorOf(descendant)
		if actor and self.actors[actor] then
			self.staleActors[actor] = true
		end
	elseif descendant:IsA("Model") then
		self.staleActors[descendant] = nil
		self:_forgetActor(descendant)
	end
end

function SceneCopy._forgetPart(self: SceneCopy, part: BasePart)
	local entry = self.parts[part]
	if entry then
		entry.changed:Disconnect()
		for _, copy in entry.pair.copies do
			copy:Destroy()
		end
		self.parts[part] = nil
		self.moving[part] = nil
	end
end

function SceneCopy._forgetActor(self: SceneCopy, actor: Model)
	local entry = self.actors[actor]
	if entry then
		for _, model in entry.models do
			model:Destroy()
		end
		self.actors[actor] = nil
	end
end

-- Makes a limited number of copies per frame, so loading a map doesn't stall the game.
function SceneCopy._build(self: SceneCopy)
	for actor in self.staleActors do
		self.staleActors[actor] = nil
		self:_forgetActor(actor)
		if actor:IsDescendantOf(workspace) then
			self:_copyActor(actor)
		end
	end
	local budget = PortalView.PartsPerFrame
	for part in self.pending do
		self.pending[part] = nil
		local camera = workspace.CurrentCamera
		if not (camera and part:IsDescendantOf(camera)) then -- first-person models are only for this screen
			local actor = actorOf(part)
			if actor then
				self.staleActors[actor] = true -- copied whole next frame, once all its parts are in
			else
				self:_copyPart(part)
				budget -= 1
			end
		end
		if budget <= 0 then
			break
		end
	end
end

function SceneCopy._copyPart(self: SceneCopy, part: BasePart)
	self:_forgetPart(part)
	local pair: Pair = { source = part, copies = {} }
	if part.Archivable and part.Transparency < 1 then
		for index, target in self.targets do
			local copy = part:Clone()
			strip(copy, KEPT_IN_PART)
			copy.Anchored = true
			copy.Parent = target
			pair.copies[index] = copy
		end
		if not part.Anchored then
			self.moving[part] = pair
		end
	end
	local changed = part.Changed:Connect(function(property)
		if property == "Anchored" or (property == "Transparency" and #pair.copies == 0) then
			self.pending[part] = true
		elseif MIRRORED[property] then
			for _, copy in pair.copies do
				(copy :: any)[property] = (part :: any)[property]
			end
		end
	end)
	self.parts[part] = { pair = pair, changed = changed }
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
	self.actors[actor] = { models = models, pairs = pairs }
end

-- Moves the copies of everything that moves, in one view. Call it for views that are showing, after placing the camera.
function SceneCopy.follow(self: SceneCopy, index: number)
	local camera = (self.targets[index].CurrentCamera :: Camera).CFrame
	local function move(pair: Pair)
		local copy = pair.copies[index]
		if copy and copy.CFrame ~= pair.source.CFrame then
			copy.CFrame = pair.source.CFrame
		end
	end
	for _, pair in self.moving do
		move(pair)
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
			for _, pair in actor.pairs do
				move(pair)
			end
		end
	end
end

return SceneCopy
