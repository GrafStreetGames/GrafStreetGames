--!strict
-- Objectives: B on the plaza floor, A and C on the courts above, open to the street below.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, PLAZA = Layout.UP, Layout.PLAZA
	local EDGE, GLOW = Palette.EDGE, Palette.GLOW
	local part, label, C, CF = k.part, k.label, k.C, k.CF
	local MARK = { 226, 170, 40 }
	for name, o in { A = { -384, UP, 28 }, B = { 0, PLAZA, 48 }, C = { 384, UP, 28 } } do
		for i = 0, 47 do
			local a = rad(i * 7.5)
			-- B lies in a groove of the plaza floor (units/Centre/Plaza): narrow, so it does not hide legs.
			local sunk = name == "B"
			local ring = part(
				"Objectives",
				name,
				if sunk then { 0.4, 0.14, o[3] * 0.1 } else { 0.8, 0.4, o[3] * 0.1 },
				CF.new(o[1] + o[3] * cos(a), o[2] + 0.2, o[3] * sin(a)) * CF.Angles(0, -a, 0),
				if sunk then { 150, 112, 30 } else MARK,
				GLOW
			)
			-- The one warm place under the city: the ring of B lights the floor and whoever stands on it.
			if sunk and i % 8 == 4 then
				k.light(ring, Palette.WARM, 24, 1.6)
			end
		end
		-- Four warm lamps flush in the floor inside the ring of B: pools of light on the floor and the column.
		if name == "B" then
			for _, turn in { 40, 140, 220, 320 } do
				local a = rad(turn)
				local lens = part(
					"Objectives",
					"lamp head",
					{ 1.6, 0.12, 1.6 },
					CF.new(o[3] * 0.62 * cos(a), o[2] + 0.11, o[3] * 0.62 * sin(a)) * CF.Angles(0, -a, 0),
					{ 170, 130, 84 },
					GLOW
				)
				k.light(lens, { 255, 172, 96 }, 18, 1.8)
			end
		end
		label(name, o[1], if name == "B" then 84 else UP + 40, 0, 18, { 255, 206, 70 }, 1400)
	end
	for _, s in { -1, 1 } do
		for i = 0, 23 do
			local a = rad(i * 15)
			part(
				"Edges",
				"court opening",
				{ 2.5, 4.2 + (i % 2) * 0.05, 3.5 },
				CF.new(s * 384 + 11.6 * cos(a), UP - 1.2 + (i % 2) * 0.025, 11.6 * sin(a))
					* CF.Angles(0, -a, 0),
				EDGE,
				{}
			)
		end
	end
end
