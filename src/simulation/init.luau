--!strict
-- The one entry point for predicted gameplay, started by the Client and Server scripts beside it.
-- Mechanics go in group modules (Movement, Portals, Combat), never here. To add yours, add one line to GROUPS.
-- Based on Roblox's rbx-server-authority template.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type ActionSpec = { Name: string, Type: Enum.InputActionType, Keys: { Enum.KeyCode } }

export type Group = {
	-- Input this group needs. Names must be unique across every group.
	Actions: { ActionSpec }?,
	-- Runs once on each side, outside the simulation.
	Start: (() -> ())?,
	-- Runs every step for each predicted player, inside the simulation.
	SimulatePlayer: ((
		player: Player,
		humanoid: Humanoid,
		root: BasePart,
		context: InputContext,
		deltaTime: number
	) -> ())?,
	-- Runs once every step, inside the simulation, for things that are not players.
	Simulate: ((deltaTime: number) -> ())?,
}

local CONTEXT_NAME = "GameplayContext"

-- Groups run in this order every step.
local GROUPS: { Group } = { require(script.Portals) :: any }

local Simulation = {}

local function ensureInputContext(player: Player)
	if player:FindFirstChild(CONTEXT_NAME) then
		return
	end
	local context = Instance.new("InputContext")
	context.Name = CONTEXT_NAME
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			local action = Instance.new("InputAction")
			action.Name = spec.Name
			action.Type = spec.Type
			for _, key in spec.Keys do
				local binding = Instance.new("InputBinding")
				binding.KeyCode = key
				binding.Parent = action
			end
			action.Parent = context
		end
	end
	context.Parent = player
end

local function checkActionNames()
	local seen: { [string]: boolean } = {}
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			assert(not seen[spec.Name], `Two groups declare the action {spec.Name}: names must be unique`)
			assert(spec.Name ~= "JumpAction", "JumpAction is a built-in action name: pick another")
			seen[spec.Name] = true
		end
	end
end

local function simulate(deltaTime: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local context = player:FindFirstChild(CONTEXT_NAME) :: InputContext?
		if not root or not humanoid or not context then
			continue -- Not ready yet. Skip, because the simulation must never wait.
		end
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
			continue
		end
		for _, group in GROUPS do
			if group.SimulatePlayer then
				group.SimulatePlayer(player, humanoid, root, context, deltaTime)
			end
		end
	end
	for _, group in GROUPS do
		if group.Simulate then
			group.Simulate(deltaTime)
		end
	end
end

function Simulation.Start()
	checkActionNames()
	for _, group in GROUPS do
		if group.Start then
			group.Start()
		end
	end
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(ensureInputContext)
		for _, player in Players:GetPlayers() do
			ensureInputContext(player)
		end
	end
	-- 60 Hz rather than the default 30: fast movement and portals need the shorter step.
	RunService:BindToSimulation(simulate, Enum.StepFrequency.Hz60)
end

return Simulation
