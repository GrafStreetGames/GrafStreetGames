-- Checks the places of src/shared/Config/SkyTraffic against the baked city: the lanes fly free, every vent stands on a
-- flat open roof and the rift lights never pass through a wall. Usage: lune run test-sky [model]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Config = require("../src/shared/Config/SkyTraffic")
local Path = require("../src/client/Ambient/Path")
local Space = require("../tools/city/check/Space")

local model = (roblox.deserializeModel(fs.readFile(process.args[1] or "assets/maps/City.rbxm")) :: any)[1]

local boxes = {}
for _, part in Space.read(model) do
	local x, y, z = Space.reach(part)
	local p = part.cf.Position
	table.insert(boxes, { p.X - x, p.Y - y, p.Z - z, p.X + x, p.Y + y, p.Z + z, `{part.group}/{part.name}` })
end

-- The first part that reaches into the box of these half sizes round a point.
local function hit(x: number, y: number, z: number, hx: number, hy: number, hz: number): string?
	for _, b in boxes do
		if
			x + hx > b[1]
			and x - hx < b[4]
			and y + hy > b[2]
			and y - hy < b[5]
			and z + hz > b[3]
			and z - hz < b[6]
		then
			return b[7]
		end
	end
	return nil
end

local failures = 0
local function check(name: string, ok: boolean, detail: string)
	print(`{if ok then "ok  " else "FAIL"} {name}: {detail}`)
	if not ok then
		failures += 1
	end
end

for index, lane in Config.lanes do
	local path = Path.new(lane.points, lane.corner)
	local found, odd = nil, 0
	for d = 0, path.length, 4 do
		local x, z = Path.at(path, d)
		found = found or hit(x, lane.y, z, 8, 6, 8)
		-- Half way round must be the same place turned by 180 degrees.
		local tx, tz = Path.at(path, d + path.length / 2)
		odd = math.max(odd, math.abs(x + tx), math.abs(z + tz))
	end
	check(`lane {index} is free`, found == nil, found or `{math.floor(path.length)} studs`)
	check(`lane {index} is the same for both halves`, odd < 0.5 and lane.craft % 2 == 0, `{lane.craft} craft`)
end

local north = 0
for index, vent in Config.vents do
	local x, y, z = vent[1], vent[2], vent[3]
	north += if z < 0 then 1 else 0
	local roof = hit(x, y - 0.3, z, 1.5, 0.2, 1.5)
	local above = hit(x, y + 2, z, 2, 1.8, 2)
	check(`vent {index}`, roof ~= nil and above == nil, above and `in {above}` or roof or "no roof below")
end
check("vents on both halves", north * 2 == #Config.vents, `{north} of {#Config.vents} in the north`)

for index, light in Config.rift.lights do
	local segment = Config.rift.segments[light[1]]
	local found = nil
	for _, turn in { 0, 180 } do
		for degrees = segment[1], segment[2], 0.5 do
			local a = math.rad(degrees + turn)
			found = found or hit(light[2] * math.cos(a), light[3], light[2] * math.sin(a), 2, 1, 2)
		end
	end
	check(`rift light {index}`, found == nil and light[3] > -86, found or "free")
end

local ship, shipHit = Config.airship, nil
for degrees = 0, 359, 1 do
	local a = math.rad(degrees)
	shipHit = shipHit or hit(ship.radius * math.cos(a), ship.y, ship.radius * math.sin(a), 60, 26, 60)
end
check("airship flies free", shipHit == nil, shipHit or "free")

if failures > 0 then
	process.exit(1)
end
