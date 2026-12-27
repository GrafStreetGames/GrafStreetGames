--!strict
-- The approved layout as numbers and questions: what lies where, and is this spot free? Data for the north half is in
-- plan.json; the south half is the same turned by 180 degrees. No unit changes anything here.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

export type Box = { number } -- x0, z0, x1, z1
export type Tower = { name: string, box: Box, notch: Box?, top: number, wall: string }
type Test = (number, number) -> boolean

local plan = serde.decode("json", fs.readFile("tools/city/plan.json"))
local sqrt, abs, rad = math.sqrt, math.abs, math.rad

local UP, SLAB = plan.levels.upper, 3
local UNDER = UP - SLAB
local GALLERY, PLAZA, RING, TERRACE =
	plan.levels.gallery, plan.levels.plaza, plan.levels.ring, plan.levels.terrace
-- Radii of the round plaza: glass roof, inner ring, open gap, promenade, raised terraces.
local R_GLASS, R_RING, R_RIM, R_STREET, R_T0, R_T1 = 44, 62, 84, 108, 112, 132
local R_GALLERY, R_ARCADE = 52, 78
local WAY = { ["+x"] = { 1, 0 }, ["-x"] = { -1, 0 }, ["+z"] = { 0, 1 }, ["-z"] = { 0, -1 } }
local FLIP = { ["+x"] = "-x", ["-x"] = "+x", ["+z"] = "-z", ["-z"] = "+z" }
local FACE = { ["+x"] = "Right", ["-x"] = "Left", ["+z"] = "Back", ["-z"] = "Front" }
local BRIDGES = { 0, 90, 180, 270 }
local DIAGONALS = { 45, 135, 225, 315 }
local STAIRS8 = {}
for i = 0, 7 do
	STAIRS8[i + 1] = i * 45 + 22.5
end

local function radius(x, z)
	return sqrt(x * x + z * z)
end
-- Angle between a point and the nearest of the four axes directions given in degrees.
local function off(x, z, degrees)
	local a = (math.deg(math.atan2(z, x)) - degrees) % 360
	return math.min(a, 360 - a)
end
local function near(mid, list, width)
	for _, a in list do
		local d = (mid - a) % 360
		if math.min(d, 360 - d) < width then
			return true
		end
	end
	return false
end

-- Turn the north half into both halves.
local blocks, towers, stairs, runs, signs = {}, {}, {}, {}, {}
-- A portal spot: a sheet 12.5 high lying flat on a wall. `x, y, z` is the middle of its foot on the wall face.
export type Spot = {
	code: string,
	twin: string,
	pair: number, -- one per twin pair; 13 and 14 are the shuttle routes
	level: string,
	x: number,
	y: number,
	z: number,
	face: string,
	width: number,
}
local spots: { Spot } = {}
local function turned(b)
	return { -b[3], -b[4], -b[1], -b[2] }
end
for _, b in plan.blocks do
	for _, bx in { b.box, turned(b.box) } do
		table.insert(blocks, { name = b.name, box = bx, top = b.top, bottom = b.bottom or 0, look = b.look })
	end
end
local TWIN = { ORVANE = "KALLUM", TESSUM = "BRISK" }
for _, t in plan.towers do
	table.insert(towers, { name = t.name, box = t.box, notch = t.notch, top = t.top, wall = t.wall })
	table.insert(towers, {
		name = TWIN[t.name],
		box = turned(t.box),
		notch = t.notch and turned(t.notch),
		top = t.top,
		wall = FLIP[t.wall],
	})
end
for _, s in plan.stairs do
	table.insert(stairs, { name = s.name, low = s.low, way = s.way, wide = s.wide })
	table.insert(
		stairs,
		{ name = s.name, low = { -s.low[1], -s.low[2] }, way = { -s.way[1], -s.way[2] }, wide = s.wide }
	)
end
for index, p in plan.spots do
	-- A1's twin is C1; B1's twin is B2.
	local letter, number = p.spot:sub(1, 1), tonumber(p.spot:sub(2)) :: number
	local twin = if letter == "A" then `C{number}` else `B{number + 1}`
	local pair = if index > 12 then index + 2 else index
	for i = 1, 2 do
		local k = if i == 1 then 1 else -1
		table.insert(spots, {
			code = if i == 1 then p.spot else twin,
			twin = if i == 1 then twin else p.spot,
			pair = pair,
			level = p.level,
			x = k * p.at[1],
			y = p.at[2],
			z = k * p.at[3],
			face = if i == 1 then p.face else FLIP[p.face],
			width = p.width,
		})
	end
end
for _, w in plan.wallRuns do
	table.insert(runs, w)
	table.insert(runs, { face = FLIP[w.face], at = -w.at, from = -w.to, to = -w.from })
end
for _, s in plan.signs do
	table.insert(signs, s)
	table.insert(signs, { at = { -s.at[1], -s.at[2] }, face = FLIP[s.face], rgb = s.rgb })
end

-- Rectangles of the stairwells, and what is cut out of the ground.
local wells = {}
for _, s in stairs do
	local hx, hz = s.way[1] * 56, s.way[2] * 56
	local wx, wz = if s.way[1] == 0 then s.wide / 2 else 0, if s.way[2] == 0 then s.wide / 2 else 0
	local x0, z0, x1, z1 = s.low[1] - wx, s.low[2] - wz, s.low[1] + hx + wx, s.low[2] + hz + wz
	s.box = {
		math.min(x0, x1, s.low[1] + wx, s.low[1] + hx - wx),
		math.min(z0, z1, s.low[2] + wz, s.low[2] + hz - wz),
		math.max(x0, x1, s.low[1] + wx, s.low[1] + hx - wx),
		math.max(z0, z1, s.low[2] + wz, s.low[2] + hz - wz),
	}
	table.insert(wells, s.box)
end
local function inside(b, x, z, m)
	return x > b[1] - m and x < b[3] + m and z > b[2] - m and z < b[4] + m
end
local function rift(x, z)
	local d = radius(x, z)
	return d > 152 and d < 178 and math.min(off(x, z, 0), off(x, z, 180)) < 34 and abs(abs(z) - 30) > 9
end
-- The old service tunnel: plaza, chamber with a bend, bridge across the rift, ramp to the street.
local function tunnel(x, z)
	if x < 0 then
		x, z = -x, -z
	end
	if x > 74 and x < 124 then
		return abs(z) < 10
	end
	if x >= 124 and x < 150 then
		return z > -10 and z < 26
	end
	return x >= 150 and x < 226 and z > 6 and z < 26
end
local function rampHole(x, z)
	if x < 0 then
		x, z = -x, -z
	end
	return x > 194 and x < 226 and z > 6 and z < 26
end
local function dug(x, z)
	return radius(x, z) < R_ARCADE or tunnel(x, z)
end
local function around(test, x, z, m)
	return test(x + m, z)
		or test(x - m, z)
		or test(x, z + m)
		or test(x, z - m)
		or test(x + m, z + m)
		or test(x - m, z - m)
		or test(x + m, z - m)
		or test(x - m, z + m)
end
local X0, Z0, NX, NZ = -438, -478, 438, 478
local GRATE = "grate"
local function court(x, z)
	return math.min(radius(x - 384, z), radius(x + 384, z))
end
local solidLow, solidHigh = {}, {}
for _, b in blocks do
	if b.bottom < UNDER then
		table.insert(solidLow, b.box)
	end
	if b.top > UP then
		table.insert(solidHigh, b.box)
	end
end
for _, t in towers do
	table.insert(solidLow, t.box)
end
local function hit(list, x, z, m)
	for _, b in list do
		if inside(b, x, z, m) then
			return true
		end
	end
	return false
end
-- What the upper floor is at a spot: promenade, paving, a grate over the dark, or nil for a hole.
local function floorKind(x: number, z: number): string?
	local d = radius(x, z)
	if d < R_RIM or court(x, z) < 11 or hit(wells, x, z, 0) then
		return nil
	end
	if d < R_STREET then
		return "promenade"
	end
	if rift(x, z) then
		return GRATE
	end
	if
		d > 190
		and x % 72 > 30
		and x % 72 < 38
		and z % 64 > 20
		and z % 64 < 44
		and not hit(solidLow, x, z, 4)
		and not hit(wells, x, z, 4)
		and abs(z) < 366
	then
		return GRATE
	end
	return "paving"
end
local busy = {}
local function mark(face, at)
	busy[face .. "/" .. at] = true
end
for _, w in runs do
	mark(w.face, w.at)
end
-- True within `m` of the ground in front of a portal spot that reaches into the heights y0 to y1. Every generator keeps
-- out of it; tools/city/spots.luau cuts away whatever still stands there.
local SHEET = 12.5
local function spotZone(x, z, m, y0, y1)
	for _, p in spots do
		if p.y >= y1 or p.y + SHEET + 2 <= y0 then
			continue
		end
		local n = WAY[p.face]
		local out, along = (x - p.x) * n[1] + (z - p.z) * n[2], abs((x - p.x) * n[2]) + abs((z - p.z) * n[1])
		if out > -2 and out < 14 + m and along < p.width / 2 + 4 + m then
			return true
		end
	end
	return false
end

local function lowerFree(x, z, m)
	if
		hit(solidLow, x, z, m)
		or hit(wells, x, z, m + 4)
		or around(rift, x, z, m)
		or around(rampHole, x, z, m + 2)
		or spotZone(x, z, m, 1, 20)
	then
		return false
	end
	return abs(x) < 434 - m and not (abs(x) < 72 and abs(z) > 366 - m)
end
local lamps = 0
-- The garden walls round the terraces break the view over the open promenade: curved beds and short radial walls, set
-- like a staggered gate, so that every way through stays open and none is a straight line.
export type GardenWall = { angle: number, from: number, to: number, r0: number, r1: number, high: number }
local gardens: { GardenWall } = {}
local function gardenFree(angle: number, r: number): boolean
	local x, z = r * math.cos(rad(angle)), r * math.sin(rad(angle))
	if
		hit(solidHigh, x, z, 8)
		or hit(wells, x, z, 9)
		or spotZone(x, z, 6, UP + 1, UP + 20)
		or around(rift, x, z, 3)
	then
		return false
	end
	for _, t in towers do
		if inside(t.box, x, z, 12) then
			return false
		end
	end
	return true
end
for _, axis in BRIDGES do
	for _, side in { -1, 1 } do
		for _, w in
			{
				{ 10, 24, 141, 147, 5.2 },
				{ 24, 26, 141, 159, 9 },
				{ 29, 41, 159, 165, 5.2 },
				{ 43, 45, 148, 171, 9 },
			}
		do
			-- Cut into steps of about a degree, and leave out what would stand in the way of something else.
			local n = math.ceil(w[2] - w[1])
			local first: number? = nil
			for i = 0, n do
				local o = w[1] + (i + 0.5) * (w[2] - w[1]) / n
				local free = i < n
				for r = w[3], w[4], 3 do
					free = free and gardenFree(axis + side * o, r)
				end
				if free then
					first = first or i
				elseif first then
					local a = axis + side * (w[1] + first * (w[2] - w[1]) / n)
					local b = axis + side * (w[1] + i * (w[2] - w[1]) / n)
					local wall = { angle = (a + b) / 2, from = math.min(a, b), to = math.max(a, b) }
					table.insert(gardens, {
						angle = wall.angle,
						from = wall.from,
						to = wall.to,
						r0 = w[3],
						r1 = w[4],
						high = w[5],
					})
					first = nil
				end
			end
		end
	end
end
local function inGarden(x, z, m)
	local d = radius(x, z)
	if d < 130 or d > 180 then
		return false
	end
	local extra = math.deg(m / d)
	for _, w in gardens do
		if d > w.r0 - m and d < w.r1 + m and off(x, z, w.angle) < (w.to - w.from) / 2 + extra then
			return true
		end
	end
	return false
end
local function upperFree(x, z, m)
	if inGarden(x, z, m) then
		return false
	end
	if
		hit(solidHigh, x, z, m)
		or hit(wells, x, z, m + 4)
		or spotZone(x, z, m, UP + 1, UP + 20)
		or court(x, z) < 34 + m
	then
		return false
	end
	for _, t in towers do
		if inside(t.box, x, z, m) then
			return false
		end
	end
	return abs(x) < 434 - m and not (abs(x) < 72 and abs(z) > 366 - m)
end

-- Where piers carry the upper city: x, z, half its size along x, half its size along z.
local grid = {}
for i = -10, 10 do
	for j = -9, 9 do
		local x, z = i * 42, j * 42 + (if i % 2 == 0 then 0 else 14) * (if i > 0 then 1 else -1)
		if radius(x, z) > 162 and lowerFree(x, z, 8) and court(x, z) > 20 then
			-- A pier is as long as there is room, across its neighbours: it cuts the view, never the way.
			local long = 3
			local alongX = (i + j) % 2 == 0
			for half = 12, 4, -2 do
				local px, pz = if alongX then half else 0, if alongX then 0 else half
				if lowerFree(x + px, z + pz, 7) and lowerFree(x - px, z - pz, 7) then
					long = half
					break
				end
			end
			table.insert(grid, { x, z, if alongX then long else 3, if alongX then 3 else long })
		end
	end
end

return {
	plan = plan,
	-- Heights of the walking surfaces, and the slab between the two cities.
	UP = UP,
	SLAB = SLAB,
	UNDER = UNDER,
	GALLERY = GALLERY,
	PLAZA = PLAZA,
	RING = RING,
	TERRACE = TERRACE,
	-- Radii of the round plaza.
	R_GLASS = R_GLASS,
	R_RING = R_RING,
	R_RIM = R_RIM,
	R_STREET = R_STREET,
	R_T0 = R_T0,
	R_T1 = R_T1,
	R_GALLERY = R_GALLERY,
	R_ARCADE = R_ARCADE,
	X0 = X0,
	Z0 = Z0,
	NX = NX,
	NZ = NZ,
	blocks = blocks,
	towers = towers,
	stairs = stairs,
	spots = spots,
	SHEET = SHEET,
	runs = runs,
	signs = signs,
	wells = wells,
	grid = grid,
	gardens = gardens,
	BRIDGES = BRIDGES,
	STAIRS8 = STAIRS8,
	DIAGONALS = DIAGONALS,
	WAY = WAY,
	FLIP = FLIP,
	FACE = FACE,
	GRATE = GRATE,
	busy = busy,
	solidLow = solidLow,
	solidHigh = solidHigh,
	radius = radius,
	off = off,
	near = near,
	inside = inside,
	around = around,
	hit = hit,
	rift = rift,
	tunnel = tunnel,
	rampHole = rampHole,
	dug = dug,
	court = court,
	floorKind = floorKind,
	spotZone = spotZone,
	lowerFree = lowerFree,
	upperFree = upperFree,
}
