--!strict
-- Flies the shuttles. Under Server Authority the rider is predicted, so both sides move the deck under his feet in the
-- same step: the place comes from the clock alone, and the velocity of the anchored parts carries who stands on them.
-- Only what can be touched or hit is moved here; the looks follow in src/client/CityMotion/Shuttles.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Shuttles"))
local Timetable = require(Shared:WaitForChild("ShuttleTimetable"))

type Shuttle = { route: any, mirror: boolean, parts: { BasePart }, offsets: { CFrame } }

local shuttles: { [Instance]: Shuttle } = {}

local Group = {}

-- Where over a shuttle a character counts as riding it, in the shuttle's frame. `standing` is the height of the root
-- of one who stands on the deck: above it, or moving up or down, he is in the air.
local AIR = { x = 9, z = 12, low = 6, high = 24, standing = 8.8 }

local function take(shuttle: Shuttle, item: Instance)
	if not item:IsA("BasePart") or not (item.CanCollide or item.CanQuery) then
		return
	end
	local offset = item:GetAttribute("Offset")
	if typeof(offset) ~= "CFrame" or table.find(shuttle.parts, item) then
		return
	end
	table.insert(shuttle.parts, item)
	table.insert(shuttle.offsets, offset)
	if RunService:IsClient() then
		-- Anchored parts are not predicted by themselves.
		RunService:SetPredictionMode(item, Enum.PredictionMode.On)
	end
end

local function add(model: Instance)
	local entry = Config.fleet[model:GetAttribute("Shuttle") :: string]
	if not entry or shuttles[model] then
		return
	end
	local shuttle: Shuttle =
		{ route = Config.routes[entry.route], mirror = entry.mirror, parts = {}, offsets = {} }
	shuttles[model] = shuttle
	model.DescendantAdded:Connect(function(item)
		take(shuttle, item)
	end)
	for _, item in model:GetDescendants() do
		take(shuttle, item)
	end
end

function Group.Setup()
	CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(function(model)
		shuttles[model] = nil
	end)
	for _, model in CollectionService:GetTagged(Config.tag) do
		add(model)
	end
end

-- A character in the air over a deck loses the deck's motion: without help a jump would leave him behind. Gives him
-- what his own velocity lacks of it, so that whoever keeps his momentum is not carried twice.
local function carry(pose: any, whole: CFrame, dt: number)
	local way = Vector3.new(pose.vx, 0, pose.vz)
	if way.Magnitude < 0.5 then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not root
			or not root:IsA("BasePart")
			or RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None
		then
			continue
		end
		local at = whole:PointToObjectSpace(root.Position)
		local velocity = root.AssemblyLinearVelocity
		local over = math.abs(at.X) <= AIR.x
			and math.abs(at.Z) <= AIR.z
			and at.Y > AIR.low
			and at.Y < AIR.high
		if not over or (at.Y < AIR.standing and math.abs(velocity.Y) < 2) then
			continue
		end
		local deck = way + Vector3.new(0, pose.turn, 0):Cross(root.Position - whole.Position)
		local along = deck.Unit
		local own = math.max(0, Vector3.new(velocity.X, 0, velocity.Z):Dot(along))
		local missing = math.max(0, deck.Magnitude - own)
		root.CFrame += along * missing * dt
	end
end

function Group.Step(dt: number)
	local now = time()
	for _, shuttle in shuttles do
		local pose = Timetable.pose(shuttle.route, shuttle.mirror, now)
		local centre = Vector3.new(pose.x, pose.y, pose.z)
		local whole = CFrame.new(centre) * CFrame.Angles(0, pose.yaw, 0)
		local velocity = Vector3.new(pose.vx, 0, pose.vz)
		local turn = Vector3.new(0, pose.turn, 0)
		for index, part in shuttle.parts do
			if RunService:GetPredictionStatus(part) == Enum.PredictionStatus.None then
				continue
			end
			local cf = whole * shuttle.offsets[index]
			part.CFrame = cf
			part.AssemblyLinearVelocity = velocity + turn:Cross(cf.Position - centre)
			part.AssemblyAngularVelocity = turn
		end
		carry(pose, whole, dt)
	end
end

return Group
