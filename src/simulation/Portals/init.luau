--!strict
-- Placing portals and travelling through them. Q places A and E places B.
-- The parts and attributes other code can read are documented in PortalRegistry.
--
-- Attributes on the HumanoidRootPart that the client shows:
--   PortalYaw        radians turned about world Y by every trip so far. Turn the camera by the change.
--   PortalTrips      how many trips so far
--   PortalRefusedAt  time() of the last placement that found no room
--
-- Streaming: a client can only predict arriving somewhere it has loaded. The test map is Persistent. A map that
-- streams needs the walls and floor around every placed portal to be loaded for everyone, by making its
-- collision Persistent or by calling Player:AddReplicationFocus on the portals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Placement = require(script.Placement)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local Travel = require(script.Travel)

local SLOTS = {
	{ name = "A", action = "PortalAAction", held = "PortalAHeld", readyAt = "PortalAReadyAt" },
	{ name = "B", action = "PortalBAction", held = "PortalBHeld", readyAt = "PortalBReadyAt" },
}

-- Created together, so that names and types never change afterwards.
local ROOT_ATTRIBUTES: { [string]: any } = {
	PortalYaw = 0,
	PortalTrips = 0,
	PortalRefusedAt = 0,
	PortalExit = "", -- see Travel
	PortalExitUntil = 0,
	-- Held until seen released, so a key kept down through a respawn doesn't place a portal.
	PortalAHeld = true,
	PortalBHeld = true,
	PortalAReadyAt = 0,
	PortalBReadyAt = 0,
}

local function partName(userId: number, slot: string): string
	return `{userId}{slot}`
end

local function place(player: Player, root: BasePart, slot: string): boolean
	local container = PortalRegistry.getContainer()
	local part = container and container:FindFirstChild(partName(player.UserId, slot)) :: BasePart?
	if not part or RunService:GetPredictionStatus(part) == Enum.PredictionStatus.None then
		return true -- Not ready on this client. The server decides, so don't show a refusal.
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
	local cframe = direction
		and Placement.find(origin, direction, others, characters, Config.RequireMarkedWalls)
	if not cframe then
		return false
	end
	part.CFrame = cframe
	part:SetAttribute("Placed", true)
	return true
end

local function simulatePlacing(player: Player, root: BasePart, context: InputContext)
	for _, slot in SLOTS do
		local action = context:FindFirstChild(slot.action) :: InputAction?
		local held = action ~= nil and action:GetState() == true
		local pressed = held and not root:GetAttribute(slot.held)
		root:SetAttribute(slot.held, held)
		if not pressed or time() < root:GetAttribute(slot.readyAt) :: number then
			continue
		end
		if place(player, root, slot.name) then
			root:SetAttribute(slot.readyAt, time() + Config.PlaceCooldown)
		else
			root:SetAttribute("PortalRefusedAt", time())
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
		part.Parent = container
	end
end

local function startServer()
	local container = Instance.new("Model")
	container.Name = PortalRegistry.ContainerName
	container.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	container.Parent = workspace

	Players.PlayerAdded:Connect(function(player)
		createPair(container, player)
	end)
	for _, player in Players:GetPlayers() do
		createPair(container, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, slot in SLOTS do
			local part = container:FindFirstChild(partName(player.UserId, slot.name))
			if part then
				part:Destroy()
			end
		end
	end)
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

local Portals = {
	Actions = {
		{ Name = "PortalAAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.Q } },
		{ Name = "PortalBAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.E } },
	},
}

function Portals.Start()
	if RunService:IsServer() then
		startServer()
	else
		task.spawn(startClient) -- It waits, and Start must not.
	end
end

function Portals.SimulatePlayer(
	player: Player,
	humanoid: Humanoid,
	root: BasePart,
	context: InputContext,
	deltaTime: number
)
	for name, default in ROOT_ATTRIBUTES do
		if root:GetAttribute(name) == nil then
			root:SetAttribute(name, default)
		end
	end
	if humanoid.Health <= 0 then
		return
	end
	-- A client only knows its own player's camera and keys.
	if RunService:IsServer() or player == Players.LocalPlayer then
		simulatePlacing(player, root, context)
	end
	if not humanoid.Sit then
		Travel.step(humanoid, root, deltaTime)
	end
end

return Portals
