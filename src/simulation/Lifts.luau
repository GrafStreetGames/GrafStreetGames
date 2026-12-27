--!strict
-- Moves the tower lifts and whoever is in them. The car's parts keep no velocity: Movement would take a rising floor
-- for one that falls away. Each step a rider's root is shifted by what the car moved. The place comes from the
-- attributes on the car's floor (written by src/server/Lifts) and the clock, so both sides get the same.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lifts"))
local LiftMotion = require(Shared:WaitForChild("LiftMotion"))

type Piece = { part: BasePart, home: CFrame, stop: number? }
type Lift = { stops: { number }, state: BasePart?, centre: Vector3, car: { Piece }, doors: { Piece } }

local lifts: { [Instance]: Lift } = {}

local Group = {}

local function take(lift: Lift, item: Instance)
	if not item:IsA("BasePart") then
		return
	end
	local home = item:GetAttribute("Home")
	if typeof(home) ~= "CFrame" then
		return
	end
	local stop = item:GetAttribute("LiftStop")
	local piece: Piece = { part = item, home = home, stop = if type(stop) == "number" then stop else nil }
	table.insert(if piece.stop then lift.doors else lift.car, piece)
	if item:GetAttribute("LiftState") then
		lift.state = item
		lift.centre = home.Position
	end
	if RunService:IsClient() then
		-- Anchored parts are not predicted by themselves.
		RunService:SetPredictionMode(item, Enum.PredictionMode.On)
	end
end

local function add(model: Instance)
	local name = model:GetAttribute("Lift")
	if type(name) ~= "string" or lifts[model] then
		return
	end
	local lift: Lift =
		{ stops = Config.stops(name), state = nil, centre = Vector3.zero, car = {}, doors = {} }
	lifts[model] = lift
	model.DescendantAdded:Connect(function(item)
		take(lift, item)
	end)
	for _, item in model:GetDescendants() do
		take(lift, item)
	end
end

function Group.Setup()
	CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(function(model)
		lifts[model] = nil
	end)
	for _, model in CollectionService:GetTagged(Config.tag) do
		add(model)
	end
end

local function predicted(part: BasePart): boolean
	return RunService:GetPredictionStatus(part) ~= Enum.PredictionStatus.None
end

-- Carries whoever is in the car from `before` to `y`, the height of its floor, and sets nobody under it.
local function carry(lift: Lift, before: number, y: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or not predicted(root) then
			continue
		end
		local over = root.Position - lift.centre
		if math.abs(over.X) > Config.half or math.abs(over.Z) > Config.half then
			continue
		end
		local sole = humanoid.HipHeight + root.Size.Y / 2
		local feet = root.Position.Y - sole
		if feet < before - 2.5 or feet > before + Config.height then
			continue
		end
		local move = y - before
		if feet + move < y - 0.05 then
			move = y - feet
		end
		if move ~= 0 then
			root.CFrame += Vector3.yAxis * move
		end
	end
end

-- A body in the way of a door that is closing is moved to the nearer side of it.
local function ease(door: Piece, dt: number)
	local size = door.part.Size
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not predicted(root) then
			continue
		end
		local at = door.home:PointToObjectSpace(root.Position)
		if math.abs(at.X) < 1.2 and math.abs(at.Z) < size.Z / 2 and math.abs(at.Y) < size.Y / 2 then
			local side = if at.X < 0 then -1 else 1
			root.CFrame += door.home.RightVector * side * Config.easeSpeed * dt
		end
	end
end

function Group.Step(dt: number)
	local now = time()
	for _, lift in lifts do
		local part = lift.state
		if not part or not predicted(part) then
			continue
		end
		local state = {
			from = part:GetAttribute("From") :: number? or Config.street,
			to = part:GetAttribute("To") :: number? or Config.street,
			leaveAt = part:GetAttribute("LeaveAt") :: number? or 0,
		}
		local pose = LiftMotion.pose(lift.stops, state, now, Config)
		local before = LiftMotion.pose(lift.stops, state, now - dt, Config)
		carry(lift, before.y, pose.y)
		local shift = Vector3.yAxis * (pose.y - lift.stops[Config.street])
		for _, piece in lift.car do
			piece.part.CFrame = piece.home + shift
		end
		for _, door in lift.doors do
			local open = if pose.stop == door.stop then pose.open else 0
			door.part.CFrame = door.home + Vector3.yAxis * (open * Config.height)
			door.part.CanCollide = open < 0.05
			if open < 1 and pose.stop == door.stop then
				ease(door, dt)
			end
		end
	end
end

return Group
