--!strict
-- Everything in the air: hover vehicles with light trails, the train, cables, beacons, haze, clouds, rain.
-- It stands still in the baked scene. In play src/client/Ambient moves it and finds things by folder name:
-- "Vehicle <n>" and "Spark <lane> <n>" (their place comes from Config/Ambient), "Train", "Beacons", "Steam",
-- "Rain", "Ripples".
local Ambient = require("../../../src/shared/Config/Ambient")
local Kit = require("../kit")
local Path = require("../../../src/client/Ambient/Path")
local Plan = require("../plan")
local Sky = require("./AirSky")
local Vehicles = require("./AirVehicles")

type Kit = Kit.Kit

local TRAIN_START = -112

local function pose(name: string, distance: number): (number, number, number, Vehicles.Heading)
	local lane = assert(Ambient.lanes[name], `no lane named {name}`)
	local x, z, dx, dz = Path.at(Path.new(lane.points, lane.corner), distance)
	assert(
		math.abs(dx) > 0.999 or math.abs(dz) > 0.999,
		`{name}: a baked vehicle must stand on a straight piece`
	)
	local heading: Vehicles.Heading = if dx > 0.5
		then "+x"
		elseif dx < -0.5 then "-x"
		elseif dz > 0 then "+z"
		else "-z"
	return x, lane.y, z, heading
end

-- Light a vehicle throws on the walls it passes: index in Ambient.flights -> colour.
local FLIGHT_LIGHTS = { [1] = "cyan", [3] = "blue", [5] = "orange", [10] = "blue" }

local function traffic(kit: Kit)
	for index, flight in Ambient.flights do
		kit:group(`Vehicle {index}`)
		local x, y, z, heading = pose(flight.lane, flight.at)
		Vehicles.place(kit, flight.design, x, y, z, heading)
		if FLIGHT_LIGHTS[index] then
			kit:light(x, y - 1.5, z, FLIGHT_LIGHTS[index], 34, 0.8)
		end
	end
	for _, group in Ambient.sparks do
		local lane = Ambient.lanes[group.lane]
		local path = Path.new(lane.points, lane.corner)
		for index, distance in Path.spread(path, group.count, group.seed) do
			kit:group(`Spark {group.lane} {index}`)
			local x, y, z, heading = pose(group.lane, distance)
			Vehicles.spark(kit, x, y, z, heading, Kit.random(group.seed * 10 + index))
		end
	end
end

local function rails(kit: Kit)
	local viaduct = Plan.viaduct
	kit:group("Train")
	Vehicles.train(kit, viaduct.x + viaduct.w / 2, viaduct.top + 0.6, TRAIN_START)
	local middle = TRAIN_START + Vehicles.trainLength() / 2
	kit:light(viaduct.x + viaduct.w + 1, viaduct.top + 3, middle - 34, "orange", 26, 0.6)
	kit:light(viaduct.x + viaduct.w + 1, viaduct.top + 3, middle + 34, "orange", 26, 0.6)
end

-- {axis, from, to, y at from, y at to, the other coordinate, sag, thick}. A cable runs along one axis.
-- Bundles hang close together and then leave a gap.
-- Both ends must sit in something solid of the other units.
local CABLES: { { any } } = {
	{ "x", -14, 2, 48.5, 52, -144, 2, 0.3 },
	{ "x", -14, 2, 44, 46, -143, 3, 0.2 },
	{ "x", 28, 66, 66, 72, -165, 5, 0.3 },
	{ "x", 28, 66, 58, 62, -168, 7, 0.2 },
	{ "x", -70, -38, 60, 48.5, -132, 3, 0.3 },
	{ "x", -70, -38, 54, 44, -128, 4, 0.2 },
	{ "x", 81.5, 114, 39.5, 52, 62, 3, 0.25 },
	{ "x", 81.5, 114, 39.5, 45, 66, 4, 0.2 },
	{ "x", 81.5, 126, 39.5, 36, -42, 5, 0.3 },
	{ "x", 81.5, 126, 39.5, 32, -44, 6, 0.2 },
	{ "z", -4, 56, 48.5, 58, 128, 6, 0.3 },
	{ "z", -3, 56, 47, 56, 131, 9, 0.2 },
	{ "z", -3, 56, 37, 40, 126, 5, 0.25 },
	{ "z", -162, -105, 72, 67, 73, 4, 0.3 },
	{ "z", -162, -105, 68, 67, 76, 6, 0.2 },
}

local CABLE_STEP = 0.5

-- A sagging cable in small steps, so that every block touches the next one.
local function cable(kit: Kit, c: { any })
	local axis, from, to, high1, high2, side, sag, thick = c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8]
	local function height(t: number): number
		return math.round((high1 + (high2 - high1) * t - sag * 4 * t * (1 - t)) / CABLE_STEP) * CABLE_STEP
	end
	local long = to - from
	local at = 0
	while at < long do
		local y = height(at / long)
		local stop = at + 0.5
		while stop < long and height(stop / long) == y do
			stop += 0.5
		end
		local size = math.min(stop, long) - at
		-- Reaches up or down to the next step where the cable is steep.
		local after = if stop < long then height(stop / long) else y
		local low = math.min(y, after)
		local tall = math.max(y, after) + thick - low
		if axis == "x" then
			kit:box(from + at, low, side, size, tall, thick, "trim", { detail = true, shadow = false })
		else
			kit:box(side, low, from + at, thick, tall, size, "trim", { detail = true, shadow = false })
		end
		at = stop
	end
end

local function cables(kit: Kit)
	kit:group("Cables")
	for _, item in CABLES do
		cable(kit, item)
	end
end

-- Red warning lights on masts, on the far towers.
local function beacons(kit: Kit)
	local random = Kit.random(91)
	for _, block in Plan.far do
		local x = block.x + block.w / 2
		local z = block.z + block.d / 2
		local high = 16 + math.floor(random() * 5) * 4
		kit:group("Masts")
		kit:box(x - 1, block.top, z - 1, 2, high * 0.6, 2, "steel", { detail = true })
		kit:box(x - 0.5, block.top + high * 0.6, z - 0.5, 1, high * 0.4, 1, "steel", { detail = true })
		kit:group("Beacons")
		kit:glow(x - 1, block.top + high, z - 1, 2, 1.5, 2, "red", { detail = true })
	end
end

local function build(kit: Kit): boolean
	Sky.clouds(kit)
	Sky.haze(kit)
	Sky.steam(kit)
	Sky.rain(kit)
	Sky.ripples(kit)
	traffic(kit)
	rails(kit)
	cables(kit)
	beacons(kit)
	return true
end

return build
