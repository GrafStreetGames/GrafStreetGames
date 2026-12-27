--!strict
-- Hover vehicles as voxel models of our own design, their light trails, and the train.
local Kit = require("../kit")
local Palette = require("../palette")
local Types = require("../types")

type Kit = Kit.Kit
-- {x0, y0, z0, x1, y1, z1, colour}: cells, both ends included. x runs from tail to nose. z counts from the
-- outer side to the middle and is mirrored. Later layers paint over earlier ones; "" cuts cells away.
type Layer = { any }
type Design = {
	size: { number },
	layers: { Layer },
	trail: string,
	-- Height and distance from the middle of the two trail ribbons, in studs, and their length.
	trailY: number,
	trailZ: number,
	trailLong: number,
	nose: { number },
}

local CELL = 0.5
local TRAIL_STEPS = 16
local TRAIL_WIDE = 1.1
local TRAIL_BRIGHT = 1.4
local TRAIL_CLEAR = { 0.4, 0.97 } -- transparency at the vehicle and at the end

local Vehicles = {}

local DESIGNS: { [string]: Design } = {
	-- Low two-seater with side pods and a broken roof line.
	wedge = {
		size = { 28, 8, 12 },
		layers = {
			{ 3, 0, 2, 24, 0, 5, "trim" },
			{ 5, 0, 1, 21, 0, 1, "!teal" },
			{ 1, 1, 1, 25, 2, 5, "wallBlue" },
			{ 1, 3, 1, 20, 3, 5, "wallBlue" },
			{ 24, 2, 0, 27, 3, 5, "" },
			{ 24, 1, 2, 27, 1, 5, "steel" },
			{ 26, 1, 2, 27, 1, 3, "!white" },
			{ 3, 1, 0, 9, 3, 0, "trim" },
			{ 16, 1, 0, 22, 2, 0, "trim" },
			{ 10, 2, 1, 15, 2, 1, "trimLight" },
			{ 7, 4, 2, 18, 5, 5, "black" },
			{ 11, 4, 2, 11, 5, 2, "wallBlue" },
			{ 8, 6, 3, 14, 6, 5, "wallBlue" },
			{ 18, 5, 2, 18, 5, 5, "" },
			{ 2, 4, 1, 5, 4, 2, "trimLight" },
			{ 1, 5, 1, 3, 6, 1, "wallBlue" },
			{ 0, 2, 2, 0, 3, 4, "steel" },
			{ 0, 3, 1, 0, 3, 3, "!red" },
			{ 0, 1, 2, 0, 1, 3, "!cyanHot" },
			{ 4, 4, 4, 6, 4, 5, "steel" },
			{ 20, 3, 1, 22, 3, 5, "wallBlue" },
			{ 23, 2, 1, 24, 2, 5, "wallBlue" },
			{ 14, 3, 0, 15, 3, 0, "trimLight" },
			{ 17, 4, 1, 17, 4, 1, "wallBlue" },
			{ 6, 4, 2, 6, 5, 2, "wallBlue" },
			{ 10, 7, 4, 12, 7, 5, "steel" },
			{ 12, 7, 5, 12, 7, 5, "!orange" },
			{ 19, 4, 3, 21, 4, 4, "trimLight" },
			{ 20, 4, 3, 20, 4, 4, "trim" },
			{ 2, 1, 1, 2, 2, 1, "!cyanHot" },
			{ 25, 2, 5, 26, 2, 5, "trim" },
			{ 5, 3, 0, 8, 3, 0, "steel" },
			{ 6, 3, 0, 6, 3, 0, "black" },
			{ 8, 3, 0, 8, 3, 0, "black" },
		},
		trail = "blue",
		trailY = 0.8,
		trailZ = 1.6,
		trailLong = 46,
		nose = { 190, 226, 236 },
	},
	-- Short city cab: tall cabin, roof light, amber belt.
	cab = {
		size = { 22, 10, 12 },
		layers = {
			{ 2, 0, 1, 19, 0, 5, "trim" },
			{ 0, 1, 0, 21, 3, 5, "brass" },
			{ 0, 1, 0, 1, 3, 0, "" },
			{ 20, 1, 0, 21, 3, 0, "" },
			{ 20, 3, 0, 21, 3, 5, "" },
			{ 2, 1, 0, 6, 1, 0, "black" },
			{ 14, 1, 0, 18, 1, 0, "black" },
			{ 3, 4, 1, 16, 6, 5, "black" },
			{ 9, 4, 1, 9, 6, 1, "brass" },
			{ 3, 4, 1, 3, 6, 5, "wallBrown" },
			{ 16, 6, 1, 16, 6, 5, "" },
			{ 3, 7, 1, 14, 7, 5, "wallBrown" },
			{ 7, 8, 3, 10, 8, 5, "!amber" },
			{ 7, 9, 3, 10, 9, 5, "trim" },
			{ 4, 2, 0, 15, 2, 0, "!ember" },
			{ 21, 2, 1, 21, 2, 2, "!lampSoft" },
			{ 0, 2, 1, 0, 2, 2, "!red" },
			{ 0, 1, 3, 0, 1, 5, "steel" },
			{ 1, 4, 2, 2, 4, 5, "wallBrown" },
			{ 17, 4, 2, 18, 4, 5, "brass" },
			{ 18, 4, 3, 18, 4, 4, "trim" },
			{ 19, 1, 0, 19, 2, 0, "trim" },
			{ 12, 5, 1, 12, 6, 1, "brass" },
			{ 6, 5, 1, 7, 6, 1, "!ember" },
			{ 4, 8, 1, 5, 8, 2, "steel" },
			{ 12, 8, 2, 13, 8, 3, "steel" },
			{ 0, 3, 2, 0, 3, 5, "black" },
			{ 21, 1, 3, 21, 1, 5, "black" },
			{ 10, 3, 0, 11, 3, 0, "trimLight" },
			{ 1, 3, 1, 19, 3, 1, "brass" },
			{ 2, 7, 2, 2, 7, 4, "trim" },
		},
		trail = "red",
		trailY = 1,
		trailZ = 1.9,
		trailLong = 26,
		nose = { 255, 226, 170 },
	},
	-- Container lorry: ribbed load, raised cab, four thruster boxes.
	hauler = {
		size = { 40, 14, 14 },
		layers = {
			{ 1, 1, 2, 36, 2, 6, "trim" },
			{ 3, 0, 0, 9, 2, 2, "steel" },
			{ 22, 0, 0, 28, 2, 2, "steel" },
			{ 4, 0, 0, 8, 0, 1, "!teal" },
			{ 23, 0, 0, 27, 0, 1, "!teal" },
			{ 1, 3, 1, 26, 11, 6, "wallRust" },
			{ 5, 4, 1, 6, 10, 1, "trim" },
			{ 12, 4, 1, 13, 10, 1, "trim" },
			{ 20, 4, 1, 21, 10, 1, "trim" },
			{ 14, 7, 1, 19, 9, 1, "wallPale" },
			{ 1, 12, 2, 26, 12, 2, "steel" },
			{ 8, 12, 4, 12, 13, 6, "trimLight" },
			{ 27, 3, 4, 28, 9, 6, "steel" },
			{ 29, 2, 1, 37, 6, 6, "wallSlate" },
			{ 29, 7, 1, 35, 9, 6, "black" },
			{ 32, 7, 1, 32, 9, 1, "wallSlate" },
			{ 29, 10, 1, 33, 10, 6, "wallSlate" },
			{ 30, 11, 2, 31, 11, 3, "!orange" },
			{ 38, 2, 2, 38, 4, 6, "trim" },
			{ 38, 3, 2, 38, 3, 4, "!white" },
			{ 1, 3, 1, 26, 3, 1, "!orange" },
			{ 0, 4, 2, 0, 6, 3, "!red" },
			{ 0, 8, 3, 0, 8, 6, "trimLight" },
			{ 8, 4, 1, 11, 6, 1, "steelRed" },
			{ 15, 4, 1, 18, 5, 1, "steelRed" },
			{ 22, 5, 1, 25, 8, 1, "steelRed" },
			{ 2, 6, 1, 3, 9, 1, "wallBrown" },
			{ 15, 8, 1, 15, 8, 1, "trim" },
			{ 17, 7, 1, 17, 8, 1, "trim" },
			{ 3, 12, 5, 5, 12, 6, "steel" },
			{ 17, 12, 3, 22, 12, 5, "wood" },
			{ 18, 13, 4, 20, 13, 5, "wood" },
			{ 36, 6, 1, 37, 6, 6, "" },
			{ 36, 7, 1, 36, 7, 6, "wallSlate" },
			{ 30, 3, 0, 33, 4, 0, "trimLight" },
			{ 31, 3, 0, 31, 3, 0, "!amber" },
			{ 29, 11, 4, 29, 13, 4, "steel" },
			{ 10, 0, 3, 21, 0, 4, "steel" },
			{ 0, 1, 3, 0, 2, 4, "steel" },
			{ 0, 9, 3, 0, 10, 4, "wallBrown" },
			{ 35, 4, 1, 36, 4, 1, "!cyanHot" },
		},
		trail = "blue",
		trailY = 0.9,
		trailZ = 2.6,
		trailLong = 60,
		nose = { 200, 236, 214 },
	},
	-- Long passenger coach: a window band and a spine of cooling boxes.
	coach = {
		size = { 44, 11, 12 },
		layers = {
			{ 3, 0, 2, 40, 0, 5, "trim" },
			{ 1, 1, 0, 42, 3, 5, "wallSlate" },
			{ 1, 4, 0, 42, 6, 5, "black" },
			{ 4, 4, 0, 8, 5, 0, "!amber" },
			{ 10, 4, 0, 14, 5, 0, "!amber" },
			{ 22, 4, 0, 26, 5, 0, "!amber" },
			{ 28, 4, 0, 32, 5, 0, "!ember" },
			{ 34, 4, 0, 37, 5, 0, "!amber" },
			{ 1, 7, 0, 40, 7, 5, "wallSlate" },
			{ 3, 8, 2, 38, 8, 5, "trim" },
			{ 6, 9, 3, 10, 9, 5, "steel" },
			{ 18, 9, 3, 25, 9, 5, "steel" },
			{ 30, 9, 4, 33, 10, 5, "trimLight" },
			{ 41, 6, 0, 42, 7, 5, "" },
			{ 2, 2, 0, 41, 2, 0, "!mint" },
			{ 14, 1, 0, 18, 3, 0, "trim" },
			{ 43, 1, 1, 43, 3, 5, "trim" },
			{ 43, 2, 1, 43, 2, 2, "!white" },
			{ 0, 2, 1, 0, 5, 1, "!red" },
			{ 0, 1, 2, 0, 3, 5, "steel" },
			{ 16, 5, 0, 20, 5, 0, "wallSlate" },
			{ 23, 5, 0, 23, 5, 0, "black" },
			{ 30, 4, 0, 30, 4, 0, "black" },
			{ 6, 5, 0, 6, 5, 0, "black" },
			{ 12, 4, 0, 12, 4, 0, "black" },
			{ 38, 1, 0, 40, 1, 0, "trim" },
			{ 3, 1, 0, 6, 1, 0, "trim" },
			{ 20, 1, 0, 22, 1, 0, "trimLight" },
			{ 12, 9, 2, 16, 9, 3, "wallBlue" },
			{ 7, 10, 4, 9, 10, 5, "trim" },
			{ 20, 10, 4, 21, 10, 5, "trim" },
			{ 35, 9, 5, 35, 10, 5, "!red" },
			{ 42, 4, 1, 42, 5, 5, "black" },
			{ 15, 3, 0, 17, 3, 0, "!lampSoft" },
		},
		trail = "teal",
		trailY = 0.7,
		trailZ = 1.8,
		trailLong = 40,
		nose = { 220, 240, 236 },
	},
	-- Work boat: heavy bow, mast with a lamp, open stern.
	tug = {
		size = { 30, 15, 14 },
		layers = {
			{ 2, 0, 3, 25, 0, 6, "trim" },
			{ 0, 1, 1, 27, 3, 6, "steelRed" },
			{ 26, 1, 1, 27, 3, 2, "" },
			{ 28, 2, 3, 29, 3, 6, "steel" },
			{ 0, 4, 1, 27, 4, 1, "trimLight" },
			{ 1, 1, 0, 8, 3, 0, "steel" },
			{ 13, 1, 0, 20, 3, 0, "steel" },
			{ 2, 1, 0, 7, 1, 0, "!orangeHot" },
			{ 14, 1, 0, 19, 1, 0, "!orangeHot" },
			{ 13, 4, 2, 23, 8, 6, "wallGrey" },
			{ 16, 6, 2, 23, 7, 6, "!lampSoft" },
			{ 19, 6, 2, 19, 7, 2, "trim" },
			{ 12, 9, 2, 24, 9, 6, "steelRed" },
			{ 14, 10, 5, 17, 11, 6, "steel" },
			{ 15, 12, 6, 15, 14, 6, "steel" },
			{ 15, 14, 6, 15, 14, 6, "!red" },
			{ 3, 4, 3, 9, 6, 6, "wood" },
			{ 5, 4, 3, 5, 6, 6, "trim" },
			{ 0, 5, 1, 0, 5, 1, "!red" },
			{ 28, 3, 4, 29, 3, 4, "!white" },
			{ 24, 4, 2, 26, 4, 5, "wood" },
			{ 25, 5, 5, 25, 7, 6, "trimLight" },
			{ 10, 4, 2, 11, 5, 4, "steel" },
			{ 14, 5, 2, 15, 7, 2, "wallSlate" },
			{ 21, 6, 2, 21, 7, 2, "trim" },
			{ 13, 7, 3, 13, 7, 5, "!amber" },
			{ 19, 10, 3, 21, 10, 4, "trimLight" },
			{ 20, 11, 3, 20, 12, 3, "steel" },
			{ 9, 3, 1, 12, 3, 1, "wallRust" },
			{ 21, 2, 1, 25, 3, 1, "wallRust" },
			{ 10, 1, 1, 11, 1, 1, "trim" },
			{ 3, 7, 4, 4, 7, 6, "wallBrown" },
			{ 7, 6, 3, 8, 7, 4, "steelRed" },
		},
		trail = "orange",
		trailY = 0.8,
		trailZ = 2.9,
		trailLong = 24,
		nose = { 255, 220, 180 },
	},
}

export type Heading = "+x" | "-x" | "+z" | "-z"
type Place = (
	number,
	number,
	number,
	number,
	number,
	number
) -> (number, number, number, number, number, number)

-- Turns a box given along the vehicle (forward, up, side from the middle) into a box in the world.
local function placer(x: number, y: number, z: number, heading: Heading): Place
	return function(a, b, c, sa, sb, sc)
		if heading == "+x" then
			return x + a, y + b, z + c, sa, sb, sc
		elseif heading == "-x" then
			return x - a - sa, y + b, z - c - sc, sa, sb, sc
		elseif heading == "+z" then
			return x - c - sc, y + b, z + a, sc, sb, sa
		end
		return x + c, y + b, z - a - sa, sc, sb, sa
	end
end

-- For each panel face: which way u runs, as {x, z}.
local RIGHT: { [string]: { number } } =
	{ ["+z"] = { 1, 0 }, ["-z"] = { -1, 0 }, ["+x"] = { 0, -1 }, ["-x"] = { 0, 1 }, ["+y"] = { 1, 0 } }

local HEADLIGHT = { reach = 22, drop = 4, wide = 9, alpha = 0.86 }

-- One ribbon of light: a fading strip on both sides and on top. It widens and thins out behind the vehicle.
local function trail(kit: Kit, place: Place, heading: Heading, start: number, design: Design, side: number)
	local long = design.trailLong
	local alongX = heading == "+x" or heading == "-x"
	-- The way the trail points, away from the vehicle.
	local ax = if heading == "+x" then -1 elseif heading == "-x" then 1 else 0
	local az = if heading == "+z" then -1 elseif heading == "-z" then 1 else 0
	local colour = Palette.gui[if design.trail == "teal" then "cyan" else design.trail]
	for _, face in if alongX then { "+z", "-z", "+y" } else { "+x", "-x", "+y" } do
		local x, y, z, sx, sy, sz = place(
			start - long,
			design.trailY - TRAIL_WIDE / 2,
			side * design.trailZ - TRAIL_WIDE / 2,
			long,
			TRAIL_WIDE,
			TRAIL_WIDE
		)
		local right = RIGHT[face]
		local upright = face == "+y" and not alongX
		local away = if upright then az < 0 else right[1] * ax + right[2] * az > 0
		local step = long / TRAIL_STEPS
		local panes = {}
		for index = 0, TRAIL_STEPS - 1 do
			local t = index / (TRAIL_STEPS - 1)
			local wide = TRAIL_WIDE * (0.3 + 0.7 * t)
			local along = if away then index * step else long - (index + 1) * step
			local across = (TRAIL_WIDE - wide) / 2
			table.insert(panes, {
				u = if upright then across else along,
				v = if upright then along else across,
				w = if upright then wide else step,
				h = if upright then step else wide,
				colour = colour,
				alpha = TRAIL_CLEAR[1] + (TRAIL_CLEAR[2] - TRAIL_CLEAR[1]) * t ^ 0.55,
			})
		end
		local middle = TRAIL_WIDE / 2
		kit:panel(
			face :: any,
			if face == "+x" or face == "-x" then x + middle else x,
			if face == "+y" then y + middle else y,
			if face == "+z" or face == "-z" then z + middle else z,
			if alongX then sx elseif face == "+y" then sx else sz,
			if face == "+y" then sz else sy,
			panes,
			{ bright = TRAIL_BRIGHT, pixels = 16 }
		)
	end
end

-- (x, y, z) is the middle of the underside.
function Vehicles.place(kit: Kit, name: string, x: number, y: number, z: number, heading: Heading)
	local design = assert(DESIGNS[name], `no vehicle named {name}`)
	local long, high, wide = design.size[1], design.size[2], design.size[3]
	local cells: { [number]: string } = {}
	for _, layer in design.layers do
		for i = layer[1], layer[4] do
			for j = layer[2], layer[5] do
				for k = layer[3], layer[6] do
					cells[i + long * (j + high * k)] = layer[7]
					cells[i + long * (j + high * (wide - 1 - k))] = layer[7]
				end
			end
		end
	end
	local alongX = heading == "+x" or heading == "-x"
	local nx, nz = if alongX then long else wide, if alongX then wide else long
	kit:voxels(x - nx * CELL / 2, y, z - nz * CELL / 2, CELL, { nx, high, nz }, function(i, j, k)
		local a = if heading == "+x"
			then i
			elseif heading == "-x" then nx - 1 - i
			elseif heading == "+z" then k
			else nz - 1 - k
		local c = if alongX then k else i
		local colour = cells[a + long * (j + high * c)]
		return if colour == "" then nil else colour
	end, { detail = true })
	local place = placer(x, y, z, heading)
	trail(kit, place, heading, -long * CELL / 2, design, 1)
	trail(kit, place, heading, -long * CELL / 2, design, -1)
	-- A headlight cone ahead of the nose.
	local nose = long * CELL / 2
	local x1, y1, z1 = place(nose + 0.3, 0.9, -0.05, 0.1, 0.1, 0.1)
	local x2, y2, z2 = place(nose + HEADLIGHT.reach, -HEADLIGHT.drop, -0.05, 0.1, 0.1, 0.1)
	kit:beam({ x1, y1, z1 }, { x2, y2, z2 }, 1.6, HEADLIGHT.wide, design.nose, HEADLIGHT.alpha)
end

-- A far vehicle: a body, two lights and one trail that is easy to see from 300 studs.
function Vehicles.spark(kit: Kit, x: number, y: number, z: number, heading: Heading, random: () -> number)
	local place = placer(x, y, z, heading)
	local long = 5 + math.floor(random() * 5)
	local x1, y1, z1, a1, b1, c1 = place(-long / 2, 0, -1.25, long, 2, 2.5)
	kit:box(x1, y1, z1, a1, b1, c1, if random() < 0.5 then "wallSlate" else "wallBrown", { detail = true })
	local x2, y2, z2, a2, b2, c2 = place(long / 2, 0.5, -1, 0.5, 0.75, 2)
	kit:glow(x2, y2, z2, a2, b2, c2, "white", { detail = true })
	local x3, y3, z3, a3, b3, c3 = place(-long / 2 - 0.5, 0.5, -1, 0.5, 0.75, 2)
	local tail = if random() < 0.6 then "red" else "orange"
	kit:glow(x3, y3, z3, a3, b3, c3, tail, { detail = true })
	local stretch = 10 + math.floor(random() * 14)
	for index = 0, 1 do
		local x4, y4, z4, a4, b4, c4 =
			place(-long / 2 - 0.5 - (index + 1) * stretch / 2, 0.6, -0.3, stretch / 2, 0.6, 0.6)
		kit:glow(x4, y4, z4, a4, b4, c4, tail, { detail = true, transparency = 0.6 + index * 0.25 })
	end
end

local TRAIN = { cars = 4, long = 32, gap = 1.5, wide = 8, high = 8 }

-- The train runs along z with its middle at x. y is the underside, z1 its north end.
function Vehicles.train(kit: Kit, x: number, y: number, z1: number)
	local fine: Types.BoxOptions = { detail = true }
	local west, east = x - TRAIN.wide / 2, x + TRAIN.wide / 2
	for car = 0, TRAIN.cars - 1 do
		local z = z1 + car * (TRAIN.long + TRAIN.gap)
		local long = TRAIN.long
		kit:box(west + 1, y, z + 1, 6, 1, long - 2, "trim", fine)
		kit:box(west, y + 1, z, 8, 2, long, "wallSlate", fine)
		kit:box(west + 0.5, y + 3, z, 7, 3, long, "black", fine)
		kit:box(west, y + 6, z, 8, 1, long, "wallSlate", fine)
		kit:box(west + 1, y + 7, z + 1, 6, 0.5, long - 2, "trim", fine)
		if car > 0 then
			kit:box(west + 1.5, y + 1.5, z - TRAIN.gap, 5, 5, TRAIN.gap, "black", fine)
		end
		-- Roof boxes, not the same on every car.
		local random = Kit.random(300 + car)
		local at = z + 2 + random() * 3
		while at < z + long - 7 do
			local size = 2 + math.floor(random() * 4)
			kit:box(x - 2, y + 7.5, at, 4, 0.5 + math.floor(random() * 2) * 0.5, size, "steel", fine)
			at += size + 1 + random() * 6
		end
		for _, side in { west, east } do
			local out = if side == west then -0.25 else 0
			-- One thin red line under the roof, one pale line at the floor, broken by the doors.
			kit:glow(side + out, y + 6.75, z + 0.5, 0.25, 0.15, long - 1, "red", fine)
			kit:glow(side + out, y + 1, z + 0.5, 0.25, 0.15, 9, "ember", fine)
			kit:glow(side + out, y + 1, z + 13.5, 0.25, 0.15, long - 14, "ember", fine)
			for _, door in { z + 9.5, z + 22 } do
				kit:box(
					side + (if side == west then -0.3 else 0),
					y + 1.25,
					door,
					0.3,
					4.75,
					4,
					"steelRed",
					fine
				)
			end
			for index = 0, 5 do
				if random() < 0.7 then
					kit:glow(side + out, y + 2, z + 1.5 + index * 5.2, 0.25, 0.25, 1, "white", fine)
				end
			end
		end
		for index, face in { "+x", "-x" } do
			kit:windows({
				face = face :: any,
				x = if face == "+x" then east - 0.5 else west + 0.5,
				y = y + 3.2,
				z = z + 0.5,
				w = long - 1,
				h = 2.4,
				cellW = 2.5,
				cellH = 2.4,
				paneW = 1.8,
				paneH = 1.5,
				lit = 0.7,
				run = 0.4,
				colours = { Palette.gui.orange, Palette.gui.amber, Palette.gui.coral },
				seed = 700 + car * 10 + index,
			})
		end
	end
	local ends = {
		{ z1 - 1.5, "white" },
		{ z1 + TRAIN.cars * TRAIN.long + (TRAIN.cars - 1) * TRAIN.gap, "red" },
	} :: { { any } }
	for _, face in ends do
		kit:box(west + 1, y + 1, face[1], 6, 4, 1.5, "wallSlate", fine)
		kit:box(west + 1.5, y + 5, face[1] + 0.5, 5, 1, 1, "black", fine)
		local z = if face[2] == "white" then face[1] - 0.25 else face[1] + 1.5
		for _, off in { 1.5, 5.5 } do
			kit:glow(west + off, y + 2, z, 1, 0.75, 0.25, face[2], fine)
		end
	end
end

function Vehicles.trainLength(): number
	return TRAIN.cars * TRAIN.long + (TRAIN.cars - 1) * TRAIN.gap
end

return Vehicles
