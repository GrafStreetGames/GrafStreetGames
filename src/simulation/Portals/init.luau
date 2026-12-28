--!strict
-- Placing portals and travelling through them. F places A and G places B.
-- The parts and attributes other code can read are documented in PortalRegistry.
--
-- Attributes on the HumanoidRootPart that the client shows:
--   PortalYaw        radians turned about world Y by every trip so far. Turn the camera by the change.
--   PortalTrips      how many trips so far
--   PortalFace       where to look after a trip with an end facing down, else zero
--   PortalRefusedAt  time() of the last refused placement
--   PortalRefusedWhy why it was refused (Placement.Reason)
--
-- Streaming: a client can only predict arriving somewhere it has loaded, and see through a portal what it has loaded.
-- Anyone can use any portal, so the surroundings of every placed one are kept loaded for everyone.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Placement = require(script.Placement)
local PortalHosts = require(ReplicatedStorage.Shared.PortalHosts)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local Travel = require(script.Travel)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local CONTEXT_NAME = "PortalContext"

local SLOTS = {
	{
		name = "A",
		action = "PortalAAction",
		key = Enum.KeyCode.F,
		held = "PortalAHeld",
		readyAt = "PortalAReadyAt",
	},
	{
		name = "B",
		action = "PortalBAction",
		key = Enum.KeyCode.G,
		held = "PortalBHeld",
		readyAt = "PortalBReadyAt",
	},
}

-- Created together, so that names and types never change afterwards.
local ROOT_ATTRIBUTES: { [string]: any } = {
	PortalYaw = 0,
	PortalTrips = 0,
	PortalRefusedAt = 0,
	PortalRefusedWhy = 0,
	PortalExitUntil = 0, -- see Travel
	PortalFace = Vector3.zero,
	PortalInside = CFrame.identity,
	-- Held until seen released, so a key kept down through a respawn doesn't place a portal.
	PortalAHeld = true,
	PortalBHeld = true,
	PortalAReadyAt = 0,
	PortalBReadyAt = 0,
}

local function partName(userId: number, slot: string): string
	return `{userId}{slot}`
end

-- Nil when the portal was placed, or else why not.
local function place(player: Player, root: BasePart, slot: string): number?
	local container = PortalRegistry.getContainer()
	local part = container and container:FindFirstChild(partName(player.UserId, slot)) :: BasePart?
	if not part or RunService:GetPredictionStatus(part) == Enum.PredictionStatus.None then
		return nil -- Not ready on this client. The server decides, so don't show a refusal.
	end

	local characters: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(characters, other.Character)
		end
	end
	local others: { PortalMath.Portal } = {}
	for _, portal in PortalRegistry.getPlaced() do
		if portal.part ~= part then
			table.insert(others, portal)
		end
	end

	local origin, direction = Placement.aim(player:GetCameraState().CFrame, root, characters)
	if not direction then
		return Placement.Reason.NoRoom
	end
	local cframe, walls, refusal, host, offset =
		Placement.find(origin, direction, others, characters, Config.RequireMarkedWalls)
	if not cframe or not walls then
		return refusal
	end
	for wall in walls do
		wall.CollisionGroup = Config.WallGroup -- changes nothing except for a body in a portal, so it can stay
	end
	part.CFrame = cframe
	part:SetAttribute("Rides", if host then host.Name else "")
	part:SetAttribute("RideOffset", offset or CFrame.identity)
	part:SetAttribute("PlacedCount", (part:GetAttribute("PlacedCount") :: number) + 1)
	part:SetAttribute("Placed", true)
	return nil
end

local function simulatePlacing(player: Player, root: BasePart, context: InputContext)
	for _, slot in SLOTS do
		local action = context:FindFirstChild(slot.action) :: InputAction?
		local held = action ~= nil and action:GetState() == true
		local pressed = held and not portalState(root):GetAttribute(slot.held)
		portalState(root):SetAttribute(slot.held, held)
		if not pressed or time() < portalState(root):GetAttribute(slot.readyAt) :: number then
			continue
		end
		local refusal = place(player, root, slot.name)
		if refusal then
			portalState(root):SetAttribute("PortalRefusedWhy", refusal)
			portalState(root):SetAttribute("PortalRefusedAt", time())
		else
			portalState(root):SetAttribute(slot.readyAt, time() + Config.PlaceCooldown)
		end
	end
end

-- What the surroundings of a portal are loaded around: the shuttle panel it rides, or else its own part.
local focusOf: { [BasePart]: BasePart } = {}

local function updateFocus(part: BasePart, isGone: boolean?)
	local focus: BasePart? = nil
	if not isGone and part:GetAttribute("Placed") == true then
		local rides = part:GetAttribute("Rides") :: string
		focus = (if rides ~= "" then PortalHosts.get(rides) else nil) or part
	end
	local old = focusOf[part]
	if focus == old then
		return
	end
	focusOf[part] = focus :: any
	local stillUsed = false
	for _, other in focusOf do
		stillUsed = stillUsed or other == old -- two portals can ride one panel
	end
	for _, player in Players:GetPlayers() do
		if old and not stillUsed then
			player:RemoveReplicationFocus(old)
		end
		if focus then
			player:AddReplicationFocus(focus)
		end
	end
end

local function createPair(container: Model, player: Player)
	for _, slot in SLOTS do
		local part = Instance.new("Part")
		part.Name = partName(player.UserId, slot.name)
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Transparency = 1
		part.Size = Vector3.new(Config.Size.X, Config.Size.Y, 0.1)
		part:SetAttribute("OwnerId", player.UserId)
		part:SetAttribute("Slot", slot.name)
		part:SetAttribute("Placed", false)
		part:SetAttribute("PlacedCount", 0)
		part:SetAttribute("Rides", "")
		part:SetAttribute("RideOffset", CFrame.identity)
		part.Parent = container
		part:GetAttributeChangedSignal("Placed"):Connect(function()
			updateFocus(part)
		end)
		part:GetAttributeChangedSignal("Rides"):Connect(function()
			updateFocus(part)
		end)
		part.Destroying:Connect(function()
			updateFocus(part, true) -- its owner left
		end)
	end
end

local function createInput(player: Player)
	local context = Instance.new("InputContext")
	context.Name = CONTEXT_NAME
	for _, slot in SLOTS do
		local action = Instance.new("InputAction")
		action.Name = slot.action
		action.Type = Enum.InputActionType.Bool
		local binding = Instance.new("InputBinding")
		binding.KeyCode = slot.key
		binding.Parent = action
		action.Parent = context
	end
	context.Parent = player
end

local function startServer()
	PhysicsService:RegisterCollisionGroup(Config.WallGroup)
	PhysicsService:RegisterCollisionGroup(Config.BodyGroup)
	PhysicsService:CollisionGroupSetCollidable(Config.WallGroup, Config.BodyGroup, false)

	local container = Instance.new("Model")
	container.Name = PortalRegistry.ContainerName
	container.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	container.Parent = workspace

	local function join(player: Player)
		for _, focus in focusOf do
			player:AddReplicationFocus(focus)
		end
		createPair(container, player)
		createInput(player)
	end
	-- Makes the shuttle undersides take portals, and solid, so that nobody flies into a hull.
	if PortalHosts.isEnabled() then
		PortalHosts.watch(function(panel)
			panel:AddTag(Config.WallTag)
			panel.CanCollide = true
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	-- ServerScriptService.Server.PortalClosing takes a leaver's parts away again.
end

-- Anchored parts are never predicted by themselves, so your own portals would appear one round trip late.
local function startClient()
	local container = workspace:WaitForChild(PortalRegistry.ContainerName)
	local function predictOwn(part: Instance)
		if part:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			RunService:SetPredictionMode(part, Enum.PredictionMode.On)
		end
	end
	container.ChildAdded:Connect(predictOwn)
	for _, part in container:GetChildren() do
		predictOwn(part)
	end
end

local Portals = {}

-- Runs once on each side, before the simulation starts.
function Portals.Setup()
	PortalHosts.start()
	if RunService:IsServer() then
		startServer()
	else
		task.spawn(startClient) -- It waits, and Setup must not.
	end
end

local function stepPlayer(player: Player, deltaTime: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local context = player:FindFirstChild(CONTEXT_NAME) :: InputContext?
	if not root or not humanoid or not context then
		return -- Not ready yet.
	end
	if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
		return
	end
	for name, default in ROOT_ATTRIBUTES do
		if portalState(root):GetAttribute(name) == nil then
			portalState(root):SetAttribute(name, default)
		end
	end
	if humanoid.Health <= 0 then
		Travel.stop(root)
		return
	end
	-- A client only knows its own player's camera and keys.
	if RunService:IsServer() or player == Players.LocalPlayer then
		simulatePlacing(player, root, context)
	end
	if humanoid.Sit then
		Travel.stop(root)
	else
		Travel.step(humanoid, root, deltaTime)
	end
end

function Portals.Step(deltaTime: number)
	for _, player in Players:GetPlayers() do
		stepPlayer(player, deltaTime)
	end
end

return Portals
