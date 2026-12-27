--!strict
-- Checks the baked map without Studio: routes, gates, spawns, wall runs, sight lines, flickering faces, motion, colours.
-- Usage: lune run test-city [model]. Walking is an own search on a 2-stud grid, not Roblox pathfinding, and it neither
-- jumps nor drops. Light, frame rate and the look of the map need Studio.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Bleed = require("../tools/city/check/Bleed")
local Fish = require("../tools/city/check/Fish")
local Flicker = require("../tools/city/check/Flicker")
local Layout = require("../tools/city/layout")
local Life = require("../tools/city/check/Life")
local Space = require("../tools/city/check/Space")

local SPRINT = 36 -- docs/MOVEMENT_SPEC.md
local FAIR = 0.5 -- seconds that one team may be sooner at an objective
local EYE = 4.5
local LOOKS = 24 -- directions per point
local FARTHEST = 420
-- Mean studs one sees at eye height, and the share of looks beyond 160 studs. The ceilings lie just above what the garden
-- walls and piers reach (67 / 8.7%, 77 / 10.4%, 54 / 5.8%). Before them it was 73 / 10.9%, 100 / 18.2%, 57 / 6.4%.
local SIGHT = {
	["upper"] = { mean = 70, long = 0.1 },
	["round the terraces"] = { mean = 80, long = 0.12 },
	["under"] = { mean = 57, long = 0.065 },
}
local OBJECTIVES = {
	{ name = "A", x = -384, y = Layout.UP, z = 0, r = 28 },
	{ name = "B", x = 0, y = Layout.PLAZA, z = 0, r = 48 },
	{ name = "C", x = 384, y = Layout.UP, z = 0, r = 28 },
}

local path = process.args[1] or "assets/maps/City.rbxm"
local model = (roblox.deserializeModel(fs.readFile(path)) :: any)[1]
local parts = Space.read(model)
local columns = Space.columns(parts)
local floors = Space.floors(columns)

local failures = 0
local function check(name: string, ok: boolean, detail: string)
	print(`{if ok then "ok  " else "FAIL"} {name}: {detail}`)
	if not ok then
		failures += 1
	end
end

-- Spawns and routes.
local spawns: { [string]: { { number } } } = { north = {}, south = {} }
for _, part in parts do
	if part.item.ClassName == "SpawnLocation" then
		local p = part.cf.Position
		table.insert(spawns[if p.Z < 0 then "north" else "south"], { p.X, Layout.UP, p.Z })
	end
end
local walks = {}
for side, list in spawns do
	local standing = 0
	for _, spot in list do
		standing += if floors[Space.key(spot[1], spot[3])] then 1 else 0
	end
	check(`spawns {side}`, #list >= 4 and standing == #list, `{#list} spawns, {standing} with room to stand`)
	walks[side] = Space.walk(floors, list)
end

local function reach(walk: Space.Walk, x: number, y: number, z: number, r: number): number
	local least = math.huge
	for dx = -r, r, 2 do
		for dz = -r, r, 2 do
			if dx * dx + dz * dz > r * r then
				continue
			end
			local key = Space.key(x + dx, z + dz)
			for index, cost in walk[key] or {} do
				if math.abs(floors[key][index] - y) < 1.5 then
					least = math.min(least, cost)
				end
			end
		end
	end
	return least
end
for _, o in OBJECTIVES do
	local north = reach(walks.north, o.x, o.y, o.z, o.r) / SPRINT
	local south = reach(walks.south, o.x, o.y, o.z, o.r) / SPRINT
	check(
		`route to {o.name}`,
		north < 60 and math.abs(north - south) <= FAIR,
		string.format("north %.1f s, south %.1f s at %d studs/s", north, south, SPRINT)
	)
end

-- What stands in a box in front of a face.
local function blocker(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): string?
	local cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
	local hx, hy, hz = math.abs(x1 - x0) / 2, math.abs(y1 - y0) / 2, math.abs(z1 - z0) / 2
	for _, part in parts do
		if not part.solid then
			continue
		end
		local p, s = part.cf.Position, part.size
		local rx, ry, rz = Space.reach(part)
		local dx, dy, dz = cx - p.X, cy - p.Y, cz - p.Z
		if math.abs(dx) >= rx + hx or math.abs(dy) >= ry + hy or math.abs(dz) >= rz + hz then
			continue
		end
		-- Turned parts: also apart if one of their own sides lies between.
		local apart = false
		for index, axis in { part.cf.RightVector, part.cf.UpVector, part.cf.LookVector } do
			local away = math.abs(dx * axis.X + dy * axis.Y + dz * axis.Z)
			local own = s[index] / 2 + hx * math.abs(axis.X) + hy * math.abs(axis.Y) + hz * math.abs(axis.Z)
			apart = apart or away >= own
		end
		if not apart then
			return part.name
		end
	end
	return nil
end
local function front(
	face: string,
	x: number,
	z: number,
	along: number,
	y0: number,
	y1: number,
	near: number,
	far: number
): string?
	local n = Layout.WAY[face]
	local function at(d: number, a: number): (number, number)
		return x + n[1] * d + math.abs(n[2]) * a, z + n[2] * d + math.abs(n[1]) * a
	end
	local x0, z0 = at(near, -along)
	local x1, z1 = at(far, along)
	return blocker(math.min(x0, x1), y0, math.min(z0, z1), math.max(x0, x1), y1, math.max(z0, z1))
end

-- Gates: panel there, 14 x 12 studs clear for 12 studs in front, floor in front, reachable by both teams.
local panels = 0
for _, item in model:GetDescendants() do
	if item:HasTag("PortalSurface") and not item:GetAttribute("Moving") then
		panels += 1
	end
end
local gateFaults = {}
for _, g in Layout.gates do
	for level, y in { upper = g.upper, lower = g.lower } do
		local stuck = front(g.face, g.x, g.z, 7, y + 0.6, y + 12, 1.8, 14)
		local n = Layout.WAY[g.face]
		local foot = { g.x + n[1] * 8, y, g.z + n[2] * 8 }
		for side, walk in walks do
			if reach(walk, foot[1], y, foot[3], 3) == math.huge then
				stuck = stuck or `no way from {side}`
			end
		end
		if stuck then
			table.insert(gateFaults, `{g.number} {level}: {stuck}`)
		end
	end
end
check(
	"portal gates",
	panels == #Layout.gates * 2 and #gateFaults == 0,
	`{panels} panels in {#Layout.gates} pairs; {if #gateFaults > 0
		then table.concat(gateFaults, "; ")
		else "all clear and reachable"}`
)

-- Wall runs: nothing solid within 4 studs of the wall, from knee to twice a player's height.
local runFaults = {}
for index, w in Layout.runs do
	local n = Layout.WAY[w.face]
	local middle, half = (w.from + w.to) / 2, math.abs(w.to - w.from) / 2
	local x, z = if n[1] ~= 0 then w.at else middle, if n[1] ~= 0 then middle else w.at
	for level, y in { under = 0, upper = Layout.UP } do
		local stuck = front(w.face, x, z, half, y + 3, y + 13, 0.4, 4)
		if stuck then
			table.insert(runFaults, `W{index} {level}: {stuck}`)
		end
	end
end
check(
	"wall runs",
	#runFaults == 0,
	`{#Layout.runs} walls on both levels; {if #runFaults > 0
		then table.concat(runFaults, "; ")
		else "all clear"}`
)

-- Spawns are not in sight of an objective or of the other base.
local seen = 0
for _, list in spawns do
	for _, spot in list do
		for _, o in OBJECTIVES do
			for turn = 0, 330, 30 do
				local tx = o.x + o.r * math.cos(math.rad(turn))
				local tz = o.z + o.r * math.sin(math.rad(turn))
				local dx, dz = spot[1] - tx, spot[3] - tz
				local far = math.sqrt(dx * dx + dz * dz)
				local rise = (spot[2] - o.y) / far
				if Space.look(columns, tx, o.y + EYE, tz, dx / far, dz / far, far - 2, rise) >= far - 2 then
					seen += 1
				end
			end
		end
	end
end
check("spawns hidden", seen == 0, `{seen} lines of sight from an objective to a spawn`)

-- Sight lines from everywhere one can walk to.
local sums: { [string]: { points: number, looks: number, far: number, long: number } } = {}
local function add(name: string, x: number, y: number, z: number)
	local sum = sums[name] or { points = 0, looks = 0, far = 0, long = 0 }
	sums[name] = sum
	sum.points += 1
	for turn = 0, LOOKS - 1 do
		local a = turn / LOOKS * 2 * math.pi
		local far = Space.look(columns, x, y + EYE, z, math.cos(a), math.sin(a), FARTHEST)
		sum.looks += 1
		sum.far += far
		sum.long += if far > 160 then 1 else 0
	end
end
for key in walks.north do
	local i, j = key % Layout.NX, key // Layout.NX
	if i % 7 ~= 0 or j % 7 ~= 0 then
		continue
	end
	local x, z = Space.place(key)
	for index, y in floors[key] do
		if walks.north[key][index] == math.huge then
			continue
		end
		if y > Layout.UNDER then
			add("upper", x, y, z)
			local r = Layout.radius(x, z)
			if r > Layout.R_T1 and r < 190 and y < Layout.UP + 1 then
				add("round the terraces", x, y, z)
			end
		else
			add("under", x, y, z)
		end
	end
end
for name, limit in SIGHT do
	local sum = sums[name]
	local mean, long = sum.far / sum.looks, sum.long / sum.looks
	check(
		`sight lines, {name}`,
		mean <= limit.mean and long <= limit.long,
		string.format(
			"mean %.0f studs (most %d), %.1f%% beyond 160 (most %d%%), %d points",
			mean,
			limit.mean,
			long * 100,
			limit.long * 100,
			sum.points
		)
	)
end

for _, result in Bleed(model) do
	check(result.name, result.ok, result.detail)
end
for _, result in Fish(parts) do
	check(result.name, result.ok, result.detail)
end
for _, result in Flicker(parts) do
	check(result.name, result.ok, result.detail)
end
for _, result in Life(model, parts) do
	check(result.name, result.ok, result.detail)
end

print(if failures == 0 then `\n{path}: all checks passed.` else `\n{path}: {failures} checks FAILED.`)
if failures > 0 then
	process.exit(1)
end
