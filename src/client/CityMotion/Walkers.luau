--!strict
-- The people: they stroll their lane with knees and swinging arms, stop at windows, talk, sit and drink, and when shots
-- fall they run into the nearest shop door and come out again later. Cosmetic and client only, never solid, never hit.
-- Every part is named after the joint it turns with (tools/city/units/Motion/Person).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityWalkers"))
local J = Config.joints

type Angles = {
	lift: number, -- studs up (bob, duck, sitting down)
	lean: number,
	twist: number,
	roll: number,
	nod: number, -- head, up is positive
	turn: number, -- head
	thighL: number,
	thighR: number,
	kneeL: number,
	kneeR: number,
	armL: number,
	armR: number,
	elbowL: number,
	elbowR: number,
}

type Walker = {
	root: Instance,
	pivot: CFrame, -- the baked place: feet, looking ahead
	size: number,
	sit: boolean,
	hold: boolean,
	task: string,
	phase: number,
	-- A lane: either from a to b, or round the middle between two angles. Those who stay have neither.
	a: Vector3?,
	b: Vector3?,
	middle: Vector3?,
	radius: number,
	from: number,
	to: number,
	width: number,
	shop: Vector3?, -- the way to the window beside the lane
	at: number,
	speed: number,
	doors: { Vector3 },
	-- Fright.
	state: "calm" | "run" | "inside" | "back",
	since: number,
	lasts: number,
	start: Vector3,
	door: Vector3,
	until_: number,
	away: number, -- 1 as usual, -1 turned back (those with no door)
	extra: number,
	place: Vector3,
	heading: Vector3,
	parts: { BasePart },
	offsets: { CFrame }, -- as if standing straight
	joints: { string },
	-- What was written last, so that a joint that holds still costs nothing.
	whole: CFrame?,
	written: { [string]: CFrame },
}

local walkers: { Walker } = {}
local index: { [Instance]: number } = {}
-- What the parts were at first is kept: they may stream out and back while we have moved them.
local bases: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local clear: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local frame, first = 0, 1
-- Only what one cannot walk through.
local solidOnly = RaycastParams.new()
solidOnly.RespectCanCollide = true

local Walkers = {}

local function smooth(a: number): number
	local x = math.clamp(a, 0, 1)
	return x * x * (3 - 2 * x)
end

local function about(x: number, y: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, 0)
		* CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
		* CFrame.new(-x, -y, 0)
end

-- The transform of every joint for a pose.
local function frames(size: number, p: Angles): { [string]: CFrame }
	local body = CFrame.new(0, p.lift, 0)
	local upper = body * about(0, J.hip * size, p.lean, p.twist, p.roll)
	local out: { [string]: CFrame } = {
		torso = upper,
		head = upper * about(0, J.neck * size, p.nod, p.turn, 0),
	}
	for _, side in { -1, 1 } do
		local s = if side < 0 then "L" else "R"
		local thigh = body
			* about(side * J.hipSide * size, J.hip * size, if side < 0 then p.thighL else p.thighR, 0, 0)
		out["thigh " .. s] = thigh
		out["shin " .. s] = thigh * about(0, J.knee * size, if side < 0 then p.kneeL else p.kneeR, 0, 0)
		local arm = upper
			* about(side * J.armSide * size, J.shoulder * size, if side < 0 then p.armL else p.armR, 0, 0)
		out["arm " .. s] = arm
		out["fore " .. s] = arm * about(0, J.elbow * size, if side < 0 then p.elbowL else p.elbowR, 0, 0)
	end
	return out
end

local function still(walker: Walker): Angles
	local drop = if walker.sit then Config.sit.seat - J.hip * walker.size else 0
	return {
		lift = drop,
		lean = 0,
		twist = 0,
		roll = 0,
		nod = 0,
		turn = 0,
		thighL = if walker.sit then Config.sit.thigh else 0,
		thighR = if walker.sit then Config.sit.thigh else 0,
		kneeL = if walker.sit then Config.sit.shin else 0,
		kneeR = if walker.sit then Config.sit.shin else 0,
		armL = 0,
		armR = 0,
		elbowL = 0,
		elbowR = if walker.hold then Config.hold else 0,
	}
end

local function take(walker: Walker, item: Instance)
	if item:IsA("BasePart") and not table.find(walker.parts, item) then
		bases[item] = bases[item] or item.CFrame
		clear[item] = clear[item] or item.Transparency
		-- A sitting person's baked pivot is the floor under the hips, so the seated pose is taken out again here.
		local rest = still(walker)
		if walker.sit then
			rest.lift = Config.sit.seat - J.hip * walker.size
		end
		local baked = frames(walker.size, rest)[item.Name] or CFrame.identity
		table.insert(walker.parts, item)
		table.insert(walker.offsets, baked:Inverse() * walker.pivot:ToObjectSpace(bases[item]))
		table.insert(walker.joints, item.Name)
		walker.whole = nil -- it stands where it was baked: write everything again
		item.Transparency = if walker.state == "inside" then 1 else clear[item]
	end
end

local function add(root: Instance)
	local pivot = root:GetAttribute("Pivot")
	if index[root] or typeof(pivot) ~= "CFrame" then
		return
	end
	local function number(name: string, fallback: number): number
		local value = root:GetAttribute(name)
		return if typeof(value) == "number" then value else fallback
	end
	local function vector(name: string): Vector3?
		local value = root:GetAttribute(name)
		return if typeof(value) == "Vector3" then value else nil
	end
	local doors = {}
	for i = 1, 4 do
		local door = vector("Door" .. i)
		if door then
			table.insert(doors, door)
		end
	end
	local task = root:GetAttribute("Task")
	local walker: Walker = {
		root = root,
		pivot = pivot,
		size = number("Size", 0.86),
		sit = root:GetAttribute("Sit") == true,
		hold = false,
		task = if typeof(task) == "string" then task else "walk",
		phase = number("Phase", 0),
		a = vector("A"),
		b = vector("B"),
		middle = vector("Middle"),
		radius = number("Radius", 0),
		from = number("From", 0),
		to = number("To", 0),
		width = number("Width", 2),
		shop = vector("Shop"),
		at = number("At", 0),
		speed = number("Speed", 0),
		doors = doors,
		state = "calm",
		since = 0,
		lasts = 0,
		start = pivot.Position,
		door = pivot.Position,
		until_ = 0,
		away = 1,
		extra = 0,
		place = pivot.Position,
		heading = pivot.LookVector,
		parts = {},
		offsets = {},
		joints = {},
		written = {},
	}
	walker.hold = root:GetAttribute("Hold") == true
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

-- Walking time into distance: stretches of walking with a changing pace, and a stop between them.
-- Returns the distance, the pace (0 standing, 1 usual) and how much one has turned to the window.
local function pace(walker: Walker, t: number): (number, number, number)
	local walk = Config.walkSeconds + (walker.speed * 7) % 5
	local whole = walk + Config.stopSeconds
	local n = math.floor(t / whole)
	local tau = t - n * whole
	local ramp = 1
	local d, rate = walk - ramp, 0
	if tau < ramp then
		d, rate = tau * tau / (2 * ramp), tau / ramp
	elseif tau < walk - ramp then
		d, rate = ramp / 2 + tau - ramp, 1
	elseif tau < walk then
		local left = walk - tau
		d, rate = walk - ramp - left * left / (2 * ramp), left / ramp
	end
	if tau < walk then
		local bend = math.sin(math.pi * tau / walk) ^ 2
		d += 0.35 * bend * math.sin(4 * math.pi * tau / walk)
	end
	local turned = smooth((tau - walk) / 0.6) - smooth((tau - (whole - 0.6)) / 0.6)
	return (n * (walk - ramp) + d) * walker.speed, rate, turned
end

-- Where and which way one is at a distance along the lane: up one side, round the end, down the other.
local function spot(walker: Walker, distance: number): (Vector3, Vector3)
	local half = walker.width / 2
	local long: number
	local middle = walker.middle
	if middle then
		long = (walker.to - walker.from) * walker.radius
	else
		long = ((walker.b :: Vector3) - (walker.a :: Vector3)).Magnitude
	end
	-- The sideways and forward directions at a distance along the middle of the lane.
	local function at(d: number): (Vector3, Vector3, Vector3)
		if middle then
			local a = walker.from + d / walker.radius
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			return middle + out * walker.radius, out, Vector3.new(-out.Z, 0, out.X)
		end
		local a, b = walker.a :: Vector3, walker.b :: Vector3
		local along = (b - a).Unit
		local side = if walker.shop then -(walker.shop :: Vector3) else Vector3.new(-along.Z, 0, along.X)
		return a + along * d, side, along
	end
	local turn = math.pi * half
	local s = distance % (2 * long + 2 * turn)
	if s < long then
		local p, side, along = at(s)
		return p + side * half, along
	elseif s < long + turn then
		local p, side, along = at(long)
		local q = (s - long) / half
		return p + (side * math.cos(q) + along * math.sin(q)) * half, along * math.cos(q) - side * math.sin(q)
	elseif s < 2 * long + turn then
		local p, side, along = at(long - (s - long - turn))
		return p - side * half, -along
	end
	local p, side, along = at(0)
	local q = (s - 2 * long - turn) / half
	return p - (side * math.cos(q) + along * math.sin(q)) * half, side * math.sin(q) - along * math.cos(q)
end

local function gait(p: Angles, distance: number, amount: number)
	local S = Config.swing
	local phase = distance / Config.stride * math.pi
	local s, c = math.sin(phase), math.cos(phase)
	p.thighL, p.thighR = s * S.thigh * amount, -s * S.thigh * amount
	p.kneeL = -(math.max(0, c) * S.knee + 3) * amount
	p.kneeR = -(math.max(0, -c) * S.knee + 3) * amount
	p.armL, p.armR = -s * S.arm * amount, p.armR + s * S.arm * amount
	p.elbowL = (8 + math.max(0, -s) * S.elbow) * amount
	p.elbowR += (8 + math.max(0, s) * S.elbow) * amount
	p.lean = -S.lean * amount
	p.twist = s * S.twist * amount
	p.roll = c * S.roll * amount
	p.lift += math.abs(c) * Config.bob * amount
end

-- What someone does who stays in one place.
local function idle(walker: Walker, p: Angles, t: number)
	-- Those who stay keep the body still: only head and arms move, which is what one sees.
	p.roll = if walker.speed == 0 then 0 else math.sin(t * 0.55) * 2.5
	if walker.task == "talk" then
		local mine = smooth(math.sin(t * 0.8) * 2 + 0.4) -- whose turn it is to speak
		p.armR += mine * (26 + math.sin(t * 3.1) * 12)
		p.elbowR += mine * (55 + math.sin(t * 4.3) * 22)
		p.armL += mine * math.max(0, math.sin(t * 1.7)) * 18
		p.elbowL += mine * 30
		p.nod = math.sin(t * 2.6) * 7 * (1 - mine)
		p.turn = math.sin(t * 0.47) * 16
		p.lean = -mine * 3
	elseif walker.task == "look" then
		p.nod = 9 + math.sin(t * 0.9) * 5
		p.turn = math.sin(t * 0.42) * 34
		local point = smooth(math.sin(t * 0.57) * 4 - 3)
		p.armR += point * 82
		p.elbowR += point * 6
	elseif walker.task == "drink" then
		local sip = smooth(math.sin(t * 1.25) * 3 - 1.8)
		p.armR += sip * 30
		p.elbowR += sip * 42
		p.nod = sip * 11
		p.turn = (1 - sip) * math.sin(t * 0.5) * 28
	else
		p.turn = math.sin(t * 0.42) * 38
		p.nod = math.sin(t * 0.77) * 6
		p.lean = math.sin(t * 0.31) * 4
		p.armL += math.max(0, math.sin(t * 0.63)) * 16
		p.elbowL += math.max(0, math.sin(t * 0.63)) * 40
	end
end

local function show(walker: Walker, seen: boolean)
	for _, part in walker.parts do
		part.Transparency = if seen then clear[part] else 1
	end
end

-- Shots or a blast at `position`: those nearby run to a door away from it, or back along their lane.
function Walkers.scatter(position: Vector3, radius: number?)
	local reach = radius or Config.fright
	local now = os.clock()
	for _, walker in walkers do
		local away = walker.place - position
		if away.Magnitude > reach then
			continue
		end
		local calm = walker.until_ < now
		walker.until_ = now + Config.fleeSeconds
		if walker.state ~= "calm" and walker.state ~= "back" then
			continue
		end
		local best, score = nil, math.huge
		for _, door in walker.doors do
			-- Doors were chosen from where one started: from here the way may lead through a wall.
			local from = Vector3.new(walker.place.X, door.Y + 2.5, walker.place.Z)
			local way = Vector3.new(door.X, door.Y + 2.5, door.Z) - from
			local side = way:Cross(Vector3.yAxis)
			side = if side.Magnitude > 0.1 then side.Unit * 0.6 else Vector3.zero
			local blocked = false
			for _, x in { -1, 1 } do
				local hit = Workspace:Raycast(from + side * x, way, solidOnly)
				blocked = blocked or (hit ~= nil and (hit.Position - from).Magnitude < way.Magnitude - 1.2)
			end
			if blocked then
				continue
			end
			-- Near, and not towards the shot.
			local worth = (door - walker.place).Magnitude - 0.7 * math.min((door - position).Magnitude, 40)
			if worth < score then
				best, score = door, worth
			end
		end
		if best then
			walker.state, walker.since = "run", now
			walker.start = Vector3.new(walker.place.X, best.Y, walker.place.Z)
			walker.door = best
			walker.lasts = math.max(0.15, (best - walker.start).Magnitude / Config.runSpeed)
		elseif calm and walker.a == nil and walker.middle == nil then
			walker.away = 1
		elseif calm then
			walker.away = if walker.heading:Dot(away) < 0 then -1 else 1
		end
	end
end

-- The whole body at this moment.
local function posed(walker: Walker, now: number, clock: number): (CFrame, Angles)
	local scared = walker.until_ > clock
	local p = still(walker)
	local lane = walker.a ~= nil or walker.middle ~= nil
	local t = now + walker.phase

	local function home(): (Vector3, Vector3, number, number)
		if not lane then
			return walker.pivot.Position, walker.pivot.LookVector, 0, 0
		end
		local d, rate, turned = pace(walker, t)
		d += walker.at + walker.extra
		local position, ahead = spot(walker, d)
		if walker.shop and turned > 0 then
			ahead = ahead:Lerp(walker.shop :: Vector3, turned).Unit
		end
		return position, ahead, d, rate
	end

	if walker.state == "run" or walker.state == "back" then
		local goal, _, _, _ = home()
		local from: Vector3, to: Vector3 = walker.start, walker.door
		if walker.state == "back" then
			from, to = walker.door, Vector3.new(goal.X, walker.door.Y, goal.Z)
		end
		local share = math.clamp((clock - walker.since) / walker.lasts, 0, 1)
		local position = (from :: Vector3):Lerp(to :: Vector3, share)
		local ahead = (to :: Vector3) - (from :: Vector3)
		local way = Vector3.new(ahead.X, 0, ahead.Z)
		if way.Magnitude < 0.1 then
			way = walker.pivot.LookVector
		end
		p.lift, p.thighL, p.thighR, p.kneeL, p.kneeR = 0, 0, 0, 0, 0
		local running = walker.state == "run"
		gait(p, (position - (from :: Vector3)).Magnitude, if running then 1.5 else 0.9)
		if running then
			p.lean = -16
			p.armL += 30
			p.armR += 30
			p.turn = math.sin(clock * 9) * 30
		end
		return CFrame.lookAlong(position, way.Unit), p
	end

	local position, ahead, distance, rate = home()
	walker.heading = ahead
	if lane then
		if scared then
			-- No door: hurry back along the lane.
			gait(p, distance, 1.5)
			p.lean = -14
			ahead = ahead * walker.away
		elseif rate > 0.02 then
			gait(p, distance, rate)
		else
			idle(walker, p, t)
		end
	elseif scared then
		p.lift -= Config.duck
		p.lean = -32
		p.nod = 14
		p.armL, p.armR, p.elbowL, p.elbowR = 120, 120, 70, 70
		p.kneeL, p.kneeR, p.thighL, p.thighR = -70, -70, 45, 45
	else
		idle(walker, p, t)
	end
	return CFrame.lookAlong(position, ahead), p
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

	-- Fright goes on for everyone, seen or not, so that nobody jumps back later.
	for _, walker in walkers do
		if walker.state == "run" and clock - walker.since >= walker.lasts then
			walker.state, walker.since, walker.place = "inside", clock, walker.door
			show(walker, false)
		elseif
			walker.state == "inside"
			and walker.until_ < clock
			and clock - walker.since >= Config.hideSeconds + walker.phase % 4
		then
			walker.state, walker.since = "back", clock
			local home = walker.pivot.Position
			if walker.a ~= nil or walker.middle ~= nil then
				local d = pace(walker, now + walker.phase + walker.lasts)
				home = spot(walker, d + walker.at + walker.extra)
			end
			walker.lasts = math.max(0.5, (home - walker.door).Magnitude / (Config.runSpeed * 0.4))
			show(walker, true)
		elseif walker.state == "back" and clock - walker.since >= walker.lasts then
			walker.state = "calm"
		elseif
			walker.state == "calm"
			and walker.until_ > clock
			and #walker.doors == 0
			and walker.speed ~= 0
		then
			walker.extra += walker.speed * (walker.away * 4 - 1) * step
		end
	end

	local start = if first <= count then first else 1
	first = 1
	for offset = 0, count - 1 do
		local at = (start + offset - 1) % count + 1
		local walker = walkers[at]
		if walker.state == "inside" then
			continue
		end
		local far = (walker.place - eye).Magnitude
		local resting = walker.speed == 0 and walker.state == "calm" and walker.until_ < clock
		local every = if far > Config.near then 3 else 1
		if resting then
			every = if far > Config.calmNear then 4 else 2
		end
		if far > Config.range or (frame + at) % every ~= 0 then
			continue
		end
		if #partList > 0 and #partList + #walker.parts > Config.partsPerFrame then
			first = at
			break
		end
		local whole, p = posed(walker, now, clock)
		walker.place = whole.Position
		local joints = frames(walker.size, p)
		local moved = whole ~= walker.whole
		walker.whole = whole
		local written = walker.written
		for i, part in walker.parts do
			local name = walker.joints[i]
			local joint = joints[name] or joints.torso
			if moved or joint ~= written[name] then
				table.insert(partList, part)
				table.insert(cframeList, whole * joint * walker.offsets[i])
			end
		end
		for name, joint in joints do
			written[name] = joint
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Walkers
