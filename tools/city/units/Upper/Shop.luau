--!strict
-- One shop front in a recess 1.6 deep: a lit room with a darker lower half, real goods on shelves, glazing in a dark
-- frame, a door standing ajar, an awning, a lit name board and, on every other shop, a hanging sign above 12.
-- The strokes on the signs are our own abstract marks.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

type Rgb = Lib.Rgb

local UP = Layout.UP

local ROOMS: { Rgb } = { { 248, 214, 160 }, { 176, 222, 214 }, { 244, 196, 170 }, { 226, 232, 214 } }
local BASES: { Rgb } = { { 104, 70, 52 }, { 46, 84, 86 }, { 112, 62, 60 }, { 74, 78, 62 } }
local GOODS: { Rgb } = {
	{ 224, 104, 72 },
	{ 240, 232, 208 },
	{ 58, 142, 132 },
	{ 228, 178, 60 },
	{ 140, 172, 96 },
	{ 190, 96, 108 },
}
local AWNINGS: { Rgb } =
	{ { 188, 86, 74 }, { 240, 232, 210 }, { 62, 128, 112 }, { 214, 166, 60 }, { 122, 146, 92 } }
local MARKS: { Rgb } = { { 90, 226, 214 }, { 255, 190, 84 }, { 255, 116, 96 }, { 170, 232, 120 } }
local FRAME: Rgb = { 46, 50, 60 }

local PAINT = { material = "SmoothPlastic", solid = false, shadow = false }
local WOOD = { material = "WoodPlanks", solid = false, shadow = false }

return function(k: Kit.Kit, f: Lib.Face, a0: number, a1: number, ground: number, seed: number)
	local V, CF = k.V, k.CF
	local j = (seed % 11) * 0.013 + (if f.way[1] ~= 0 then 0.05 else 0)
	local head = UP + ground - 3.1
	local wide = a1 - a0
	local doorLeft = seed % 2 == 0
	local door0 = if doorLeft then a0 + 0.3 else a1 - 4.7
	local door1 = door0 + 4.4
	local w0 = if doorLeft then door1 + 0.3 else a0 + 0.3
	local w1 = if doorLeft then a1 - 0.3 else door0 - 0.3
	local room, base = ROOMS[seed % #ROOMS + 1], BASES[(seed + seed // 3) % #BASES + 1]

	local function box(name: string, p0, p1, y0, y1, d0, d1, rgb, o: Kit.Options?): any
		return f.box("UpperShops", name, p0, p1, y0, y1, d0, d1, rgb, o or Lib.DECOR)
	end

	-- The room: a dark lower half, so that a pale figure stands out, and a lit upper wall. Kept in from the ends, and
	-- its height a little different per face, so that the backs of two shops at a corner never share a plane.
	box("shop base", a0 + 0.65, a1 - 0.65, UP - 0.05, UP + 5.2 + j, -1.6, -1.45, base, PAINT)
	box("shop wall", a0 + 0.65, a1 - 0.65, UP + 5.2 + j, head + 0.4, -1.6, -1.47, room, PAINT)

	-- Goods on one shelf and a counter below it, behind slim glazing bars over a stall riser.
	if w1 - w0 > 4 then
		local span = w1 - w0
		box("shelf", w0 + 0.3, w1 - 0.3, UP + 6.4 + j, UP + 6.7 + j, -1.45, -0.75, Lib.TIMBER, WOOD)
		for n = 0, 2 do
			local roll = Lib.noise(seed + n * 7, 1)
			local from = w0 + 0.6 + (n + roll * 0.25) * (span - 1.2) / 3
			box(
				"goods",
				from,
				from + 0.9 + roll * (span / 3 - 2),
				UP + 6.7 + j,
				UP + 7.5 + roll * 1.7,
				-1.4 + n * 0.031 + j / 4,
				-0.85 - n * 0.031 - j / 3,
				GOODS[(seed + n * 2) % #GOODS + 1],
				PAINT
			)
		end
		local c0 = w0 + 0.7 + Lib.noise(seed, 3) * span * 0.3
		box("counter", c0, c0 + span * 0.5, UP, UP + 3.2 + j, -1.45, -0.7, Lib.TIMBER, WOOD)
		box("riser", w0, w1, UP - 0.08, UP + 1.3 + j, -0.55, -0.1, FRAME, PAINT)
		local panes = math.max(2, math.floor(span / 7 + 0.5))
		for n = 1, panes - 1 do
			local a = w0 + n * span / panes - 0.17
			box("mullion", a, a + 0.34, UP + 1.3, head, -0.45, -0.18, FRAME, PAINT)
		end
		box(
			"jamb",
			if doorLeft then w0 - 0.3 else w1,
			if doorLeft then w0 else w1 + 0.3,
			UP,
			head,
			-0.55,
			0.06,
			FRAME,
			PAINT
		)
	end

	-- The door: a dark way in and its glass leaf swung a little inwards.
	box("door", door0 + 0.4, door1 - 0.4, UP, UP + 7.8, -1.45, -1.35, { 34, 32, 40 }, PAINT)
	do
		local hinge = if doorLeft then door0 + 0.4 else door1 - 0.4
		local leaf = door1 - door0 - 1.2
		local swing = math.rad(20)
		local x0, z0 = f.point(hinge, -0.3)
		local x1, z1 = f.point(
			hinge + (if doorLeft then 1 else -1) * leaf * math.cos(swing),
			-0.3 - leaf * math.sin(swing)
		)
		local mid = V.new((x0 + x1) / 2, UP + 4, (z0 + z1) / 2)
		if Lib.clear(mid.X - 2, UP, mid.Z - 2, mid.X + 2, UP + 8, mid.Z + 2) then
			local at = CF.lookAt(mid, V.new(x1, UP + 4, z1))
			k.part("UpperShops", "door leaf", { 0.3, 7.8, leaf }, at, { 196, 226, 232 }, {
				material = "Glass",
				clear = 0.45,
				solid = false,
				shadow = false,
			})
		end
	end
	box("head", a0 - 0.17, a1 + 0.17, head, UP + ground - 2.2, -0.55, 0.14 + j / 6, FRAME, PAINT)

	-- The name board over the window, with two strokes of its own.
	local mark = MARKS[(seed // 2) % #MARKS + 1]
	local mid = (w0 + w1) / 2
	if box("sign", mid - 3.6, mid + 3.6, UP + ground - 1.9, UP + ground + 0.1, 0.35, 0.83, FRAME, PAINT) then
		local from = mid - 2.9
		for i = 0, 1 do
			local w = 1.6 + Lib.noise(seed, i) * 1.8
			local low = UP + ground - 1.5 + i * 0.3
			box("stroke", from, from + w, low, low + 0.75, 0.83, 0.98, mark, Lib.GLOW)
			from += w + 0.5
		end
	end

	-- A hanging sign, turned across the pavement.
	if seed % 2 == 1 then
		local at = if doorLeft then a0 + 0.63 else a1 - 1.13
		if box("blade", at, at + 0.5, UP + 12.4 + j, UP + 16.3 + j, 0.75, 2.9, FRAME, PAINT) then
			box("blade arm", at + 0.1, at + 0.4, UP + 15.4 + j, UP + 15.77 + j, 0, 0.75, FRAME, PAINT)
			box("blade mark", at - 0.1, at + 0.6, UP + 13.3, UP + 15.3, 1.2, 2.45, mark, Lib.GLOW)
		end
	end

	-- An awning, lifting a little in the wind where one walks close by.
	if seed % 3 ~= 2 then
		local colour = AWNINGS[seed % #AWNINGS + 1]
		local ax, az = f.point((a0 + a1) / 2, 0.2)
		local yaw = math.atan2(f.way[1], f.way[2])
		local long = wide - 0.6
		if
			Lib.clear(
				ax - long / 2 - 2.8,
				UP + 8,
				az - long / 2 - 2.8,
				ax + long / 2 + 2.8,
				UP + 11,
				az + long / 2 + 2.8
			)
		then
			local still = math.abs(ax) > 250 or math.abs(az) > 340
			local group = if still
				then "UpperShops"
				else k.mover(
					"awning",
					CF.new(ax, UP + 10.6, az) * CF.Angles(0, yaw + math.pi / 2, 0),
					{ { "sway", Degrees = 2.2, Seconds = 4.5 + seed % 5 * 0.4 } },
					{ range = 170, phase = seed * 0.9 }
				)
			local at = CF.new(V.new(ax, UP + 10.2, az), V.new(ax + f.way[1], UP + 9.5, az + f.way[2]))
			local cloth = { material = "Fabric", solid = false }
			k.part(group, "awning", { long, 0.3, 2.8 }, at * CF.new(0, 0, -1.3), colour, cloth)
			k.part(
				group,
				"valance",
				{ long, 0.8, 0.2 },
				at * CF.new(0, -0.45, -2.75),
				Lib.mix(colour, FRAME, 0.25),
				cloth
			)
		end
	end
end
