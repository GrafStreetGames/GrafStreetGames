--!strict
-- The people: they walk their lane with swinging legs, stand and look about, and scatter when told to. Cosmetic and
-- client only, never solid, never hit. `Walkers.scatter(position)` is for whoever hears shots; nothing calls it yet.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CityMotion = require(Shared:WaitForChild("CityMotion"))
local Config = require(Shared:WaitForChild("CityWalkers"))
local Path = require("../Ambient/Path")

type Walker = {
	root: Instance,
	pivot: CFrame, -- the baked place: feet, looking ahead
	lane: Path.Path?,
	y: number,
	circle: number, -- radius of a round walk about the pivot of the circle, 0 if on a lane
	middle: Vector3,
	at: number,
	speed: number,
	extra: number, -- studs gained or lost by running away
	way: number, -- 1 as usual, -1 turned back
	until_: number,
	place: Vector3,
	heading: Vector3,
	phase: number,
	parts: { BasePart },
	offsets: { CFrame },
}

local walkers: { Walker } = {}
local index: { [Instance]: number } = {}
local lanes: { [string]: Path.Path } = {}
-- What the parts were at first is kept: they may stream out and back while we have moved them.
local bases: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local frame, first = 0, 1

local Walkers = {}

local function take(walker: Walker, item: Instance)
	if item:IsA("BasePart") and not table.find(walker.parts, item) then
		bases[item] = bases[item] or item.CFrame
		table.insert(walker.parts, item)
		table.insert(walker.offsets, (walker.pivot:ToObjectSpace(bases[item])))
	end
end

local function number(root: Instance, name: string): number
	local value = root:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function add(root: Instance)
	local pivot = root:GetAttribute("Pivot")
	if index[root] or typeof(pivot) ~= "CFrame" then
		return
	end
	local lane: Path.Path? = nil
	local y = pivot.Position.Y
	local name = root:GetAttribute("Path")
	local data = if typeof(name) == "string" then CityMotion.paths[name] else nil
	if data then
		local key = name :: string
		lanes[key] = lanes[key] or Path.new(data.points, data.corner)
		lane, y = lanes[key], data.y
	end
	local middle = root:GetAttribute("Middle")
	local walker: Walker = {
		root = root,
		pivot = pivot,
		lane = lane,
		y = y,
		circle = number(root, "Radius"),
		middle = if typeof(middle) == "Vector3" then middle else Vector3.zero,
		at = number(root, "At"),
		speed = number(root, "Speed"),
		extra = 0,
		way = 1,
		until_ = 0,
		place = pivot.Position,
		heading = pivot.LookVector,
		phase = number(root, "Phase"),
		parts = {},
		offsets = {},
	}
	table.insert(walkers, walker)
	index[root] = #walkers
	root.DescendantAdded:Connect(function(item)
		take(walker, item)
	end)
	for _, item in root:GetDescendants() do
		take(walker, item)
	end
end

local function remove(root: Instance)
	local at = index[root]
	if not at then
		return
	end
	local last = table.remove(walkers) :: Walker
	index[root] = nil
	if last.root ~= root then
		walkers[at] = last
		index[last.root] = at
	end
end

function Walkers.start()
	CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(remove)
	for _, root in CollectionService:GetTagged(Config.tag) do
		add(root)
	end
end

-- Where and which way a walker on a lane or circle is at a distance along it.
local function spot(walker: Walker, distance: number): (Vector3?, Vector3?)
	local lane = walker.lane
	if lane then
		local x, z, dx, dz = Path.at(lane, distance)
		return Vector3.new(x, walker.y, z), Vector3.new(dx, 0, dz)
	elseif walker.circle > 0 then
		local angle = distance / walker.circle
		local c, s = math.cos(angle), math.sin(angle)
		return walker.middle + Vector3.new(c * walker.circle, 0, s * walker.circle), Vector3.new(-s, 0, c)
	end
	return nil, nil
end

-- Shots or a blast at `position`: those nearby run the other way along their lane, those who stand duck.
function Walkers.scatter(position: Vector3, radius: number?)
	local reach = radius or Config.fright
	local now = os.clock()
	for _, walker in walkers do
		local away = walker.place - position
		if away.Magnitude > reach then
			continue
		end
		if walker.speed ~= 0 and walker.until_ < now then
			walker.way = if walker.heading:Dot(away) < 0 then -1 else 1
		end
		walker.until_ = now + Config.fleeSeconds
	end
end

function Walkers.step(step: number)
	local camera = Workspace.CurrentCamera
	local count = #walkers
	if not camera or count == 0 then
		return
	end
	frame += 1
	table.clear(partList)
	table.clear(cframeList)
	local eye = camera.CFrame.Position
	local now = Workspace:GetServerTimeNow() % 86400
	local clock = os.clock()

	-- Running away is kept for everyone, seen or not, so that nobody jumps back later.
	for _, walker in walkers do
		if walker.until_ > clock and walker.speed ~= 0 then
			local run = walker.way * math.abs(walker.speed) * Config.flee
			walker.extra += (run - walker.speed) * step
		end
	end

	local start = if first <= count then first else 1
	first = 1
	for offset = 0, count - 1 do
		local at = (start + offset - 1) % count + 1
		local walker = walkers[at]
		local far = (walker.place - eye).Magnitude
		if far > Config.range or (far > Config.near and (frame + at) % 3 ~= 0) then
			continue
		end
		if #partList > 0 and #partList + #walker.parts > Config.partsPerFrame then
			first = at
			break
		end
		local scared = walker.until_ > clock
		local distance = walker.at + walker.speed * (now + walker.phase) + walker.extra
		local position, ahead = spot(walker, distance)
		local whole: CFrame
		local stride = 0
		if position and ahead then
			local going = if scared then walker.way else math.sign(walker.speed)
			whole = CFrame.lookAlong(position, ahead * going)
			walker.heading = ahead * going
			stride = distance / Config.stride * math.pi
		else
			-- Standing: shifts the weight and looks about, or ducks.
			local t = now + walker.phase
			local turn = math.sin(t * 0.7) * 0.25 + math.sin(t * 0.23) * 0.2
			local down = if scared then Config.duck else 0
			whole = walker.pivot * CFrame.new(0, -down, 0) * CFrame.Angles(0, turn, 0)
		end
		walker.place = whole.Position
		for i, part in walker.parts do
			local local_ = walker.offsets[i]
			local own = whole
			if stride ~= 0 then
				if part.Name == "leg" then
					local side = if local_.Position.X < 0 then 0 else math.pi
					local swing = math.sin(stride + side)
					-- The baked stride is taken out again: the feet swing about the middle.
					own = whole
						* CFrame.new(
							0,
							math.max(0, math.cos(stride + side)) * Config.lift,
							-swing * Config.swing - local_.Position.Z
						)
				else
					own = whole * CFrame.new(0, math.abs(math.cos(stride)) * 0.12, 0)
				end
			end
			table.insert(partList, part)
			table.insert(cframeList, own * local_)
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Walkers
