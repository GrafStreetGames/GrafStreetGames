--!strict
-- Flies the baked vehicles along their lanes and shuttles the train. Cosmetic: nothing here collides.
-- The parts belong to the baked map, so each keeps its first CFrame and moves relative to that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Ambient"))
local Path = require("./Path")

type Mover = {
	parts: { [BasePart]: boolean },
	path: Path.Path?, -- nil is the train
	start: number,
	speed: number,
	y: number,
	home: CFrame, -- inverse of the baked pose
	phase: number,
	place: Vector3,
}

local Movers = {}

local movers: { Mover } = {}
-- A part that streams out and back in may still stand where we moved it, so its first CFrame is kept.
local bases: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local paths: { [string]: Path.Path } = {}
local frame = 0
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}

local function pose(path: Path.Path, distance: number, y: number): CFrame
	local x, z, dx, dz = Path.at(path, distance)
	return CFrame.lookAlong(Vector3.new(x, y, z), Vector3.new(dx, 0, dz))
end

local function add(folder: Instance, laneName: string?, start: number)
	local mover: Mover = {
		parts = {},
		start = start,
		speed = 0,
		y = 0,
		home = CFrame.identity,
		phase = start % (2 * math.pi),
		place = Vector3.zero,
	}
	if laneName then
		local lane = Config.lanes[laneName]
		local path = paths[laneName] or Path.new(lane.points, lane.corner)
		paths[laneName] = path
		local baked = pose(path, start, lane.y)
		mover.path, mover.speed, mover.y = path, lane.speed, lane.y
		mover.home, mover.place = baked:Inverse(), baked.Position
	end
	local function take(part: Instance)
		if part:IsA("BasePart") then
			bases[part] = bases[part] or part.CFrame
			mover.parts[part] = true
		end
	end
	folder.ChildAdded:Connect(take)
	folder.ChildRemoved:Connect(function(part)
		mover.parts[part :: BasePart] = nil
	end)
	for _, part in folder:GetChildren() do
		take(part)
	end
	table.insert(movers, mover)
end

function Movers.start(air: Instance)
	local sparks: { [string]: { number } } = {}
	for _, group in Config.sparks do
		local lane = Config.lanes[group.lane]
		sparks[group.lane] = Path.spread(Path.new(lane.points, lane.corner), group.count, group.seed)
	end
	local function read(folder: Instance)
		local flight = folder.Name:match("^Vehicle (%d+)$")
		local lane, index = folder.Name:match("^Spark (%a+) (%d+)$")
		if folder.Name == "Train" then
			add(folder, nil, 0)
		elseif flight then
			local item = Config.flights[tonumber(flight) :: number]
			if item then
				add(folder, item.lane, item.at)
			end
		elseif lane and index and sparks[lane] then
			add(folder, lane, sparks[lane][tonumber(index) :: number])
		end
	end
	air.ChildAdded:Connect(read)
	for _, folder in air:GetChildren() do
		read(folder)
	end
end

-- Offset of the train along z: it rides south, waits, rides north, waits.
local function trainOffset(now: number): number
	local rule = Config.train
	local leg = rule.seconds + rule.wait
	local t = now % (2 * leg)
	local back = t >= leg
	local along = math.clamp((t - (if back then leg else 0)) / rule.seconds, 0, 1)
	local eased = along * along * (3 - 2 * along)
	local from, to = rule.north, rule.south
	if back then
		from, to = to, from
	end
	return from + (to - from) * eased
end

function Movers.step(now: number, eye: Vector3)
	frame += 1
	table.clear(partList)
	table.clear(cframeList)
	local rule = Config.motion
	for index, mover in movers do
		local change: CFrame
		local path = mover.path
		if path then
			if (mover.place - eye).Magnitude > rule.nearDistance and (frame + index) % rule.farStep ~= 0 then
				continue
			end
			local bob = math.sin(now * rule.bobSpeed + mover.phase) * rule.bob
			local target = pose(path, mover.start + mover.speed * now, mover.y + bob)
			mover.place = target.Position
			change = target * mover.home
		else
			change = CFrame.new(0, 0, trainOffset(now))
		end
		for part in mover.parts do
			table.insert(partList, part)
			table.insert(cframeList, change * bases[part])
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Movers
