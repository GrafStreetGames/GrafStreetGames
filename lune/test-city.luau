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

-- Shop rooms: walk in through the doorway, and with that doorway shut still walk out another way. Both walks stay
-- close to the room. Nothing that can be seen stands in a doorway or in a passage between rooms.
local seenParts: { { any } } = {} -- name, then the low and high corner
for _, part in parts do
	if part.item.Transparency < 1 and not part.item:FindFirstAncestor("Moving") then
		local p = part.cf.Position
		local rx, ry, rz = Space.reach(part)
		table.insert(seenParts, { part.name, p.X - rx, p.Y - ry, p.Z - rz, p.X + rx, p.Y + ry, p.Z + rz })
	end
end
local function visible(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): string?
	for _, q in seenParts do
		if q[5] > x0 and q[2] < x1 and q[6] > y0 and q[3] < y1 and q[7] > z0 and q[4] < z1 then
			return q[1]
		end
	end
	return nil
end
-- The floors within `far` of a spot, without the columns that `shut` names.
local function around(x: number, z: number, far: number, shut: ((number, number) -> boolean)?)
	local found: { [number]: { number } } = {}
	for dx = -far, far, Space.SIZE do
		for dz = -far, far, Space.SIZE do
			local key = Space.key(x + dx, z + dz)
			local px, pz = Space.place(key)
			if floors[key] and not (shut and shut(px, pz)) then
				found[key] = floors[key]
			end
		end
	end
	return found
end
local function arrives(area: { [number]: { number } }, from: any, to: any): boolean
	local walk = Space.walk(area, { { from.X, from.Y, from.Z } })
	for dx = -2, 2, 2 do
		for dz = -2, 2, 2 do
			local key = Space.key(to.X + dx, to.Z + dz)
			for index, cost in walk[key] or {} do
				if cost < math.huge and math.abs(area[key][index] - to.Y) < 1.5 then
					return true
				end
			end
		end
	end
	return false
end
local rooms: { [string]: number } = {}
local roomFaults = {}
for _, part in parts do
	local item = part.item
	if item:HasTag("ShopRoom") then
		local street, middle = item:GetAttribute("Street"), item:GetAttribute("Middle")
		local exit, level = item:GetAttribute("Exit"), item:GetAttribute("Level")
		rooms[level] = (rooms[level] or 0) + 1
		-- The marker stands 1.6 out from the glass line of the doorway.
		local out = item:GetAttribute("Out")
		local p = { X = part.cf.Position.X - out.X * 1.6, Z = part.cf.Position.Z - out.Z * 1.6 }
		local rx, _, rz = Space.reach(part)
		local function door(x: number, z: number): boolean
			return math.abs(x - p.X) <= rx + 1 and math.abs(z - p.Z) <= rz + 1
		end
		local fault: string? = nil
		if not arrives(around(middle.X, middle.Z, 24), street, middle) then
			fault = "no way in"
		elseif not exit or not arrives(around(middle.X, middle.Z, 44, door), middle, exit) then
			fault = "no second way out"
		else
			local n = item:GetAttribute("Out")
			local hx, hz = if n.X ~= 0 then 0.6 else rx - 0.2, if n.X ~= 0 then rz - 0.2 else 0.6
			local found = visible(p.X - hx, street.Y + 0.35, p.Z - hz, p.X + hx, street.Y + 8, p.Z + hz)
			fault = if found then `{found} in the doorway` else nil
		end
		if fault then
			table.insert(roomFaults, string.format("%s at %.0f %.0f: %s", level, middle.X, middle.Z, fault))
		end
	elseif part.name == "shop passage" then
		local p = part.cf.Position
		local rx, _, rz = Space.reach(part)
		-- Also just past both mouths: a shutter or a window across a back door would hide it.
		local gx = if math.abs(part.size[1] - 6) < 0.3 then -0.2 else 0.6
		local gz = if gx > 0 then -0.2 else 0.6
		local found = visible(p.X - rx - gx, p.Y + 0.6, p.Z - rz - gz, p.X + rx + gx, p.Y + 7, p.Z + rz + gz)
		if found then
			table.insert(roomFaults, string.format("passage at %.0f %.0f: %s in it", p.X, p.Z, found))
		end
	end
end
check(
	"shop rooms",
	(rooms.upper or 0) >= 100 and (rooms.under or 0) >= 20 and #roomFaults == 0,
	`{rooms.upper or 0} above, {rooms.under or 0} below; {if #roomFaults > 0
		then `{#roomFaults} faults: {table.concat(roomFaults, "; ", 1, math.min(#roomFaults, 12))}`
		else "all have a way in and a second way out"}`
)

-- Attribute names are plain words. Names built from positions were dropped by the engine at play start, with only a
-- line in the log.
local badNames, firstBad = 0, ""
for _, item in model:GetDescendants() do
	for name in item:GetAttributes() do
		if #name > 40 or not string.match(name, "^%a%w*$") then
			badNames += 1
			firstBad = if firstBad == "" then `{item.Name}.{name}` else firstBad
		end
	end
end
check(
	"attribute names",
	badNames == 0,
	if badNames == 0 then "all plain" else `{badNames} bad, first {firstBad}`
)

-- Neon (docs/ART_DIRECTION.md, "Neon"). The amount is free; thickness, colour and purpose are not. Every Neon part
-- has a class from tools/city/glow.luau, so that nothing glows without a job. Lines are thin, plates are dim.
local classes: { [string]: number } = {}
local neonFaults: { string } = {}
local THIN = { tube = 0.26, exit = 0.17, wallrun = 0.15, objective = 0.26 } :: { [string]: number }
local DIM = { print = 73, window = 130, fill = 121 } :: { [string]: number }
for _, item in model:GetDescendants() do
	if not item:IsA("BasePart") or item.Material ~= roblox.Enum.Material.Neon then
		continue
	end
	local class = item:GetAttribute("GlowClass") :: string?
	local fault: string? = nil
	if not class then
		fault = "no class"
	elseif class ~= "other team" then
		local s = { item.Size.X, item.Size.Y, item.Size.Z }
		table.sort(s)
		local hue, saturation = item.Color:ToHSV()
		local top = math.max(item.Color.R, item.Color.G, item.Color.B) * 255
		-- A tower's outline is seen from across the map and may be wider.
		local most = THIN[class]
		if most and class == "tube" and item.CFrame.Position.Y > 60 then
			-- A tower's name is read from across the map.
			most = 1
		end
		-- A band round a column is thin in height only.
		if class == "band" then
			most, s[2] = 0.26, s[1]
		end
		-- A tube that goes through a sign's board is as wide as its smallest size.
		if item:GetAttribute("Through") then
			s[2] = s[1]
		end
		if most and s[2] > most then
			fault = `thick {class} {s[2]}`
		elseif DIM[class] and top > DIM[class] then
			fault = `bright {class} {top}`
		elseif class ~= "fill" and saturation > 0.25 and hue * 360 >= 245 and hue * 360 <= 330 then
			fault = "violet or pink"
		elseif class == "tube" and saturation > 0.85 then
			fault = "pure tube colour"
		end
	end
	classes[class or "none"] = (classes[class or "none"] or 0) + 1
	if fault then
		table.insert(neonFaults, `{item.Name} ({fault})`)
	end
end
local counted: { string } = {}
for class, n in classes do
	table.insert(counted, `{class} {n}`)
end
table.sort(counted)
check(
	"neon",
	#neonFaults == 0,
	if #neonFaults == 0
		then table.concat(counted, ", ")
		else `{#neonFaults} faults: {table.concat(neonFaults, "; ", 1, math.min(#neonFaults, 12))}`
)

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
