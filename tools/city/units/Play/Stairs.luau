--!strict
-- Every way between the levels. Routes are binding: change the look, never the place, width or slope.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, GALLERY, PLAZA, stairs, BRIDGES, STAIRS8, DIAGONALS =
		Layout.UP,
		Layout.GALLERY,
		Layout.PLAZA,
		Layout.stairs,
		Layout.BRIDGES,
		Layout.STAIRS8,
		Layout.DIAGONALS
	-- Treads as dark as the paving (Upper/Tone); parapets and stair sides stay pale.
	local STONE2, EDGE = { 160, 155, 144 }, Palette.EDGE
	local part, box, stair, V, CF = k.part, k.box, k.stair, k.V, k.CF
	for _, s in stairs do
		stair(s.name, s.low, s.way, 0, UP, 56, s.wide, STONE2, EDGE, false)
		-- Parapet around the stairwell above, open where the stairs arrive.
		local b, w = s.box, 1.5
		local wx, wz = s.way[1], s.way[2]
		local where, h = "Edges", UP + 3.2
		if wx == 0 then
			box(where, "well parapet", b[1] - w, UP, b[2], b[1], h, b[4], EDGE)
			box(where, "well parapet", b[3], UP, b[2], b[3] + w, h, b[4], EDGE)
			local z = if wz < 0 then b[4] else b[2] - w
			box(where, "well parapet", b[1] - w, UP, z, b[3] + w, h, z + w, EDGE)
		else
			box(where, "well parapet", b[1], UP, b[2] - w, b[3], h, b[2], EDGE)
			box(where, "well parapet", b[1], UP, b[4], b[3], h, b[4] + w, EDGE)
			local x = if wx < 0 then b[3] else b[1] - w
			box(where, "well parapet", x, UP, b[2] - w, x + w, h, b[4] + w, EDGE)
		end
	end
	for _, deg in STAIRS8 do
		local a = rad(deg)
		stair(
			"gallery stairs",
			{ 92 * cos(a), 92 * sin(a) },
			{ cos(a), sin(a) },
			GALLERY,
			8,
			17,
			12,
			{ 92, 84, 80 },
			{ 76, 70, 70 },
			false
		)
	end
	for _, deg in DIAGONALS do
		local a = rad(deg)
		stair(
			"plaza stairs",
			{ 28 * cos(a), 28 * sin(a) },
			{ cos(a), sin(a) },
			PLAZA,
			16,
			25,
			14,
			{ 92, 84, 80 },
			{ 76, 70, 70 },
			false
		)
	end
	-- Two long flights through the open gap: gallery straight up to the promenade.
	for _, deg in { 135, 315 } do
		local a = rad(deg)
		local tx, tz = -sin(a), cos(a)
		stair(
			"gap stairs",
			{ 71 * cos(a) - 36 * tx, 71 * sin(a) - 36 * tz },
			{ tx, tz },
			GALLERY,
			36,
			72,
			10,
			STONE2,
			EDGE,
			true
		)
		part(
			"Stairs",
			"gap landing",
			{ 18, 1.5, 9 },
			CF.lookAt(
				V.new(75 * cos(a) + 40 * tx, UP - 0.7, 75 * sin(a) + 40 * tz),
				V.new(75 * cos(a) + 50 * tx, UP - 0.7, 75 * sin(a) + 50 * tz)
			),
			EDGE,
			{}
		)
	end
	for _, deg in BRIDGES do
		local a = rad(deg)
		stair(
			"ring bridge",
			{ 84 * cos(a), 84 * sin(a) },
			{ -cos(a), -sin(a) },
			UP,
			8,
			23,
			14,
			STONE2,
			EDGE,
			true
		)
		stair(
			"terrace stairs",
			{ 154 * cos(a), 154 * sin(a) },
			{ -cos(a), -sin(a) },
			UP,
			12,
			24,
			14,
			STONE2,
			EDGE,
			false
		)
	end
end
