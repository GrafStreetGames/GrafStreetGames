--!strict
-- Whoever shares a car with you is predicted like you: others are drawn a moment late, and in a car that climbs that
-- moment is several studs, so they would hang under its floor.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Lifts"))

local forced: { [Model]: boolean } = {}

local function floorOf(character: Model?): BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, model in CollectionService:GetTagged(Config.tag) do
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("LiftState") then
				local over = root.Position - item.Position
				if
					math.abs(over.X) <= Config.half
					and math.abs(over.Z) <= Config.half
					and over.Y > -4
					and over.Y < Config.height + 2
				then
					return item
				end
			end
		end
	end
	return nil
end

local function predict(character: Model, on: boolean)
	local mode = if on then Enum.PredictionMode.On else Enum.PredictionMode.Automatic
	for _, name in { "HumanoidRootPart", "Humanoid" } do
		local item = character:FindFirstChild(name)
		if item then
			RunService:SetPredictionMode(item, mode)
		end
	end
end

local since = 0
RunService.PreSimulation:Connect(function(dt)
	since += dt
	if since < 0.1 then
		return
	end
	since = 0
	local me = Players.LocalPlayer
	local mine = floorOf(me.Character)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player == me or not character then
			continue
		end
		local together = mine ~= nil and floorOf(character) == mine
		if together ~= (forced[character] == true) then
			forced[character] = if together then true else nil
			predict(character, together)
		end
	end
end)
