--!strict
-- The baked map as columns of solid spans, 2 studs apart, for walking and looking without Studio.
local Layout = require("../layout")

local SIZE = 2
local X0, Z0, NX, NZ = Layout.X0, Layout.Z0, Layout.NX, Layout.NZ
local BODY = 0.9 -- how far a player's middle stays away from walls
local STEP, HEAD = 2.3, 5.4 -- what a player climbs without a jump, and how tall he is
local EDGE = 1e-3

export type Part = {
	name: string,
	group: string,
	cf: any,
	size: { number },
	wedge: boolean,
	solid: boolean,
	opaque: boolean,
	item: any,
}

local Space = {}
Space.SIZE, Space.STEP, Space.HEAD = SIZE, STEP, HEAD

-- Where the vertical line through x, z runs through the part, grown sideways by `grow`.
local function span(part: Part, x: number, z: number, grow: number): (number?, number?)
	local p, a, b, c = part.cf.Position, part.cf.RightVector, part.cf.UpVector, part.cf.LookVector
	local hx, hy, hz = part.size[1] / 2 + grow, part.size[2] / 2, part.size[3] / 2 + grow
	local dx, dz = x - p.X, z - p.Z
	local low, high = -math.huge, math.huge
	local function cut(ax: number, ay: number, az: number, half: number, add: number): boolean
		-- |dx*ax + dz*az + t*ay - add| <= half
		local base = dx * ax + dz * az - add
		if math.abs(ay) < 1e-6 then
			return math.abs(base) <= half + EDGE
		end
		local t0, t1 = (-half - base) / ay, (half - base) / ay
		low, high = math.max(low, math.min(t0, t1)), math.min(high, math.max(t0, t1))
		return low <= high
	end
	if not (cut(a.X, a.Y, a.Z, hx, 0) and cut(b.X, b.Y, b.Z, hy, 0) and cut(c.X, c.Y, c.Z, hz, 0)) then
		return nil, nil
	end
	if part.wedge then
		-- The slope rises towards the back of the part.
		local along = math.clamp((-(dx * c.X + dz * c.Z) + part.size[3] / 2) / part.size[3], 0, 1)
		high = -hy + 2 * hy * along
	end
	return p.Y + low, p.Y + high
end

function Space.read(model: any): { Part }
	local parts: { Part } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, {
				name = item.Name,
				group = item.Parent.Name,
				cf = item.CFrame,
				size = { item.Size.X, item.Size.Y, item.Size.Z },
				wedge = item.ClassName == "WedgePart",
				solid = item.CanCollide,
				opaque = item.Transparency < 0.4,
				item = item,
			})
		end
	end
	return parts
end

export type Columns = { [number]: { number } } -- low, high, flags (1 whole body, 2 opaque), ...

function Space.reach(part: Part): (number, number, number)
	local a, b, c, s = part.cf.RightVector, part.cf.UpVector, part.cf.LookVector, part.size
	return (math.abs(a.X) * s[1] + math.abs(b.X) * s[2] + math.abs(c.X) * s[3]) / 2,
		(math.abs(a.Y) * s[1] + math.abs(b.Y) * s[2] + math.abs(c.Y) * s[3]) / 2,
		(math.abs(a.Z) * s[1] + math.abs(b.Z) * s[2] + math.abs(c.Z) * s[3]) / 2
end

function Space.columns(parts: { Part }): Columns
	local columns: Columns = {}
	for _, part in parts do
		if not part.solid then
			continue
		end
		local rx, _, rz = Space.reach(part)
		local p = part.cf.Position
		local i0 = math.max(math.ceil((p.X - rx - BODY - X0) / SIZE - 0.5), 0)
		local i1 = math.min(math.floor((p.X + rx + BODY - X0) / SIZE - 0.5), NX - 1)
		local j0 = math.max(math.ceil((p.Z - rz - BODY - Z0) / SIZE - 0.5), 0)
		local j1 = math.min(math.floor((p.Z + rz + BODY - Z0) / SIZE - 0.5), NZ - 1)
		local up = part.cf.UpVector.Y > 0.9999 and math.abs(part.cf.RightVector.X) > 0.9999 and not part.wedge
		for j = j0, j1 do
			local z = Z0 + (j + 0.5) * SIZE
			for i = i0, i1 do
				local x = X0 + (i + 0.5) * SIZE
				local low, high, within
				if up then
					low, high = p.Y - part.size[2] / 2, p.Y + part.size[2] / 2
					within = math.abs(x - p.X) <= rx + EDGE and math.abs(z - p.Z) <= rz + EDGE
				else
					low, high = span(part, x, z, 0)
					within = low ~= nil
					if not low then
						low, high = span(part, x, z, BODY)
					end
				end
				if low and high then
					local key = i + j * NX
					local list = columns[key]
					if not list then
						list = {}
						columns[key] = list
					end
					table.insert(list, low)
					table.insert(list, high)
					table.insert(list, (if within then 1 else 0) + (if part.opaque then 2 else 0))
				end
			end
		end
	end
	return columns
end

-- Heights in each column where a player can stand.
function Space.floors(columns: Columns): { [number]: { number } }
	local floors: { [number]: { number } } = {}
	for key, list in columns do
		local found: { number } = {}
		for n = 1, #list, 3 do
			local y = list[n + 1]
			if list[n + 2] % 2 == 0 or table.find(found, y) then
				continue
			end
			local free = true
			for m = 1, #list, 3 do
				if list[m] < y + HEAD and list[m + 1] > y + STEP then
					free = false
					break
				end
			end
			-- A step that is hidden just below another floor is not a floor.
			for m = 1, #list, 3 do
				if free and list[m + 2] % 2 == 1 and list[m] <= y + 0.05 and list[m + 1] > y + 0.05 then
					free = false
				end
			end
			if free then
				table.insert(found, y)
			end
		end
		if #found > 0 then
			floors[key] = found
		end
	end
	return floors
end

function Space.key(x: number, z: number): number
	return math.floor((x - X0) / SIZE) + math.floor((z - Z0) / SIZE) * NX
end

function Space.place(key: number): (number, number)
	return X0 + (key % NX + 0.5) * SIZE, Z0 + (key // NX + 0.5) * SIZE
end

local AROUND = {}
for dx = -1, 1 do
	for dz = -1, 1 do
		if dx ~= 0 or dz ~= 0 then
			table.insert(AROUND, { dx, dz, math.sqrt(dx * dx + dz * dz) * SIZE })
		end
	end
end

export type Walk = { [number]: { number } } -- distance on foot per column and floor (same order as in floors)

-- Shortest way on foot, without jumps and without drops, from the given spots to everywhere.
function Space.walk(floors: { [number]: { number } }, from: { { number } }): Walk
	local best: Walk = {}
	local heapCost: { number }, heapKey: { number }, heapFloor: { number } = {}, {}, {}
	local function push(cost: number, key: number, floor: number)
		local list = best[key]
		if not list then
			list = table.create(#floors[key], math.huge)
			best[key] = list
		end
		if cost >= list[floor] then
			return
		end
		list[floor] = cost
		local n = #heapCost + 1
		while n > 1 do
			local parent = n // 2
			if heapCost[parent] <= cost then
				break
			end
			heapCost[n], heapKey[n], heapFloor[n] = heapCost[parent], heapKey[parent], heapFloor[parent]
			n = parent
		end
		heapCost[n], heapKey[n], heapFloor[n] = cost, key, floor
	end
	for _, spot in from do
		local key = Space.key(spot[1], spot[3])
		for index, y in floors[key] or {} do
			if math.abs(y - spot[2]) < 2 then
				push(0, key, index)
			end
		end
	end
	while #heapCost > 0 do
		local cost, key, floor = heapCost[1], heapKey[1], heapFloor[1]
		local n = #heapCost
		local lastCost, lastKey, lastFloor = heapCost[n], heapKey[n], heapFloor[n]
		heapCost[n], heapKey[n], heapFloor[n] = nil, nil, nil
		n -= 1
		if n > 0 then
			local at = 1
			while true do
				local down = at * 2
				if down > n then
					break
				end
				if down < n and heapCost[down + 1] < heapCost[down] then
					down += 1
				end
				if heapCost[down] >= lastCost then
					break
				end
				heapCost[at], heapKey[at], heapFloor[at] = heapCost[down], heapKey[down], heapFloor[down]
				at = down
			end
			heapCost[at], heapKey[at], heapFloor[at] = lastCost, lastKey, lastFloor
		end
		if cost > best[key][floor] then
			continue
		end
		local y = floors[key][floor]
		local i, j = key % NX, key // NX
		local function near(dx: number, dz: number): number?
			if i + dx < 0 or i + dx >= NX or j + dz < 0 or j + dz >= NZ then
				return nil
			end
			for index, other in floors[key + dx + dz * NX] or {} do
				if math.abs(other - y) <= STEP then
					return index
				end
			end
			return nil
		end
		for _, way in AROUND do
			local index = near(way[1], way[2])
			if index and (way[1] == 0 or way[2] == 0 or (near(way[1], 0) and near(0, way[2]))) then
				local other = key + way[1] + way[2] * NX
				local rise = floors[other][index] - y
				push(cost + math.sqrt(way[3] * way[3] + rise * rise), other, index)
			end
		end
	end
	return best
end

-- How far one sees from a point in a direction before something solid and opaque stands in the way.
function Space.look(
	columns: Columns,
	x: number,
	y: number,
	z: number,
	dx: number,
	dz: number,
	most: number,
	dy: number?
): number
	local far = SIZE
	while far < most do
		local at = y + (dy or 0) * far
		local list = columns[Space.key(x + dx * far, z + dz * far)]
		if not list then
			return far
		end
		for n = 1, #list, 3 do
			if list[n + 2] == 3 and list[n] <= at and list[n + 1] >= at then
				return far
			end
		end
		far += SIZE * 0.75
	end
	return most
end

return Space
