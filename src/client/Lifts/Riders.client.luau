--!strict
-- Whoever shares a car with you is predicted like you: others are drawn a moment late, and in a car that climbs that
-- moment is several studs, so they would hang under its floor.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lifts"))
local LiftMotion = require(Shared:WaitForChild("LiftMotion"))

local forced: { [Model]: boolean } = {}

local function floorOf(character: Model?): BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, model in CollectionService:GetTagged(Config.tag) do
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("LiftState") then
				-- In the frame of the floor, which stands turned with its shaft.
				local over = item.CFrame:PointToObjectSpace(root.Position)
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

-- A moving car that I do not ride is left unpredicted: it is then drawn at the same late moment as the players in it,
-- so they stand on its floor, and a shot at what is seen is judged the same way (src/simulation/Combat/Rewind).
local loose: { [Instance]: boolean } = {}

local function follow(mine: BasePart?)
	for _, model in CollectionService:GetTagged(Config.tag) do
		local floor: BasePart? = nil
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("LiftState") then
				floor = item
			end
		end
		if not floor or type(model:GetAttribute("Lift")) ~= "string" then
			continue
		end
		local stops, _, home = Config.read(model)
		local pose = LiftMotion.pose(stops, {
			from = floor:GetAttribute("From") :: number? or home,
			to = floor:GetAttribute("To") :: number? or home,
			leaveAt = floor:GetAttribute("LeaveAt") :: number? or 0,
		}, time(), Config)
		local off = floor ~= mine and pose.stop == nil
		if off == (loose[model] == true) then
			continue
		end
		loose[model] = if off then true else nil
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("Home") then
				RunService:SetPredictionMode(
					item,
					if off then Enum.PredictionMode.Off else Enum.PredictionMode.On
				)
			end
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
	follow(mine)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player == me or not character then
			continue
		end
		local floor = floorOf(character)
		character:SetAttribute("InLiftCar", floor ~= nil) -- src/client/RemoteBody
		local together = mine ~= nil and floor == mine
		if together ~= (forced[character] == true) then
			forced[character] = if together then true else nil
			predict(character, together)
		end
	end
end)
