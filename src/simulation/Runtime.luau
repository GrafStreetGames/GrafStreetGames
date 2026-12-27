--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- All lanes share one simulation clock and one player-owned action context.
local groups = { require(script.Parent.Combat) }
local GAMEPLAY_CONTEXT_PRIORITY = 3000
local Runtime = {}

local function installInputs(player: Player)
	local existing = player:FindFirstChild("GameplayContext")
	local context: InputContext
	if existing and existing:IsA("InputContext") then
		context = existing
	else
		context = Instance.new("InputContext")
		context.Name = "GameplayContext"
		context.Enabled = true
	end
	if context.Priority < GAMEPLAY_CONTEXT_PRIORITY then
		context.Priority = GAMEPLAY_CONTEXT_PRIORITY
	end
	context.Sink = true
	for _, group in groups do
		for _, spec in group.Actions do
			if context:FindFirstChild(spec.Name) then
				continue
			end
			local action = Instance.new("InputAction")
			action.Name = spec.Name
			action.Type = spec.Type
			for _, key in spec.Keys do
				local binding = Instance.new("InputBinding")
				binding.KeyCode = key
				binding.Parent = action
			end
			if spec.Scriptable then
				local binding = Instance.new("InputBinding")
				binding.Name = "Source"
				binding.Type = Enum.InputBindingType.Scriptable
				binding.Parent = action
			end
			action.Parent = context
		end
	end
	context.Parent = player
end

local function simulate(dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local context = player:FindFirstChild("GameplayContext")
		if not character or not context then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid then
			continue
		end
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
			continue
		end
		for _, group in groups do
			group.SimulatePlayer(player, humanoid, root, context, dt)
		end
	end
	for _, group in groups do
		group.Simulate(dt)
	end
end

function Runtime.Start()
	local seen: { [string]: boolean } = {}
	for _, group in groups do
		for _, spec in group.Actions do
			assert(not seen[spec.Name] and spec.Name ~= "JumpAction", "Duplicate action " .. spec.Name)
			seen[spec.Name] = true
		end
		group.Start()
	end
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(installInputs)
		for _, player in Players:GetPlayers() do
			installInputs(player)
		end
	end
	RunService:BindToSimulation(simulate, Enum.StepFrequency.Hz60)
end

return Runtime
