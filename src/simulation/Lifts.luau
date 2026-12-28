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
type Lift = {
	stops: { number },
	home: number,
	state: BasePart?,
	frame: CFrame, -- the car's floor at home: its rotation is the shaft's
	car: { Piece },
	doors: { Piece },
}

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
		lift.frame = home
	end
	if RunService:IsClient() then
		-- Anchored parts are not predicted by themselves. src/client/Lifts lets go of a car that others ride.
		RunService:SetPredictionMode(item, Enum.PredictionMode.On)
	end
end

local function add(model: Instance)
	if type(model:GetAttribute("Lift")) ~= "string" or lifts[model] then
		return
	end
	local stops, _, home = Config.read(model)
	local lift: Lift =
		{ stops = stops, home = home, state = nil, frame = CFrame.identity, car = {}, doors = {} }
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

local function stateOf(part: BasePart, home: number): LiftMotion.State
	return {
		from = part:GetAttribute("From") :: number? or home,
		to = part:GetAttribute("To") :: number? or home,
		leaveAt = part:GetAttribute("LeaveAt") :: number? or 0,
	}
end

local function predicted(part: BasePart): boolean
	return RunService:GetPredictionStatus(part) ~= Enum.PredictionStatus.None
end

-- Carries whoever is in the car from `before` to `y`, the height of its floor. Whoever is in the shaft outside the
-- car, under it or above it, is put on its floor.
local function carry(lift: Lift, before: number, y: number)
	local head = lift.stops[#lift.stops] + Config.height + 1.5
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or not predicted(root) then
			continue
		end
		local over = lift.frame:PointToObjectSpace(root.Position)
		local feet = root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
		if LiftMotion.aboard(over, feet - before, Config.half, Config.height) then
			local move = y - before
			if feet + move < y - 0.05 then
				move = y - feet
			end
			if move ~= 0 then
				root.CFrame += Vector3.yAxis * move
			end
		else
			local move = LiftMotion.rescue(over, feet - y, Config.half, Config.height, head - y)
			if move then
				root.CFrame += Vector3.yAxis * move
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end

-- A body in the way of a door that is closing is moved to the nearer side of it.
local function ease(doorway: CFrame, dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not predicted(root) then
			continue
		end
		local at = doorway:PointToObjectSpace(root.Position)
		if
			math.abs(at.X) < 1.2
			and math.abs(at.Z) < Config.doorHalf
			and math.abs(at.Y) < Config.height / 2
		then
			local side = if at.X < 0 then -1 else 1
			root.CFrame += doorway.RightVector * side * Config.easeSpeed * dt
		end
	end
end

-- Each leaf draws back into its jamb: it gets narrower, and the stile at its meeting edge goes with it.
local function slide(door: Piece, open: number)
	local part = door.part
	local way = part:GetAttribute("Slide") :: Vector3
	local wide = part:GetAttribute("Wide") :: number
	if part:GetAttribute("Stile") then
		part.CFrame = door.home + way * math.min(wide * open, wide - part.Size.Z)
		return
	end
	local left = math.max(wide * (1 - open), 0.05)
	part.Size = Vector3.new(part.Size.X, part.Size.Y, left)
	part.CFrame = door.home + way * ((wide - left) / 2)
	part.CanCollide = open < 0.9
end

function Group.Step(dt: number)
	local now = time()
	for _, lift in lifts do
		local part = lift.state
		if not part or not predicted(part) then
			continue
		end
		local state = stateOf(part, lift.home)
		local pose = LiftMotion.pose(lift.stops, state, now, Config)
		local before = LiftMotion.pose(lift.stops, state, now - dt, Config)
		carry(lift, before.y, pose.y)
		local shift = Vector3.yAxis * (pose.y - lift.stops[lift.home])
		for _, piece in lift.car do
			piece.part.CFrame = piece.home + shift
		end
		for _, door in lift.doors do
			local open = if pose.stop == door.stop then pose.open else 0
			slide(door, open)
			local doorway = door.part:GetAttribute("Doorway")
			if typeof(doorway) == "CFrame" and open < 1 and pose.stop == door.stop then
				ease(doorway, dt)
			end
		end
	end
end

-- A shot judged in the past meets each car where it was then, so that its floor and roof cover what they covered
-- for the shooter. Returns the parts to leave out of the ordinary ray, and the hit on a car.
function Group.cars(): { Instance }
	local list: { Instance } = {}
	for _, lift in lifts do
		for _, piece in lift.car do
			table.insert(list, piece.part)
		end
	end
	return list
end

function Group.cast(origin: Vector3, displacement: Vector3, delay: number): (RaycastResult?, Vector3)
	local best: RaycastResult?, bestShift = nil, Vector3.zero
	local now = time()
	local params = RaycastParams.new()
	params.CollisionGroup = Config.shots
	params.FilterType = Enum.RaycastFilterType.Include
	for _, lift in lifts do
		local part = lift.state
		if not part then
			continue
		end
		local state = stateOf(part, lift.home)
		local then_ = LiftMotion.pose(lift.stops, state, now - delay, Config).y
		local shift = Vector3.yAxis * (LiftMotion.pose(lift.stops, state, now, Config).y - then_)
		local parts = {}
		for _, piece in lift.car do
			table.insert(parts, piece.part)
		end
		params.FilterDescendantsInstances = parts
		local hit = workspace:Raycast(origin + shift, displacement, params)
		if hit and (not best or hit.Distance < best.Distance) then
			best, bestShift = hit, shift
		end
	end
	return best, bestShift
end

return Group
