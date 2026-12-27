--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Raised planted terraces and the high walk between them.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, TERRACE, R_T0, R_T1, BRIDGES, radius, off =
		Layout.UP, Layout.TERRACE, Layout.R_T0, Layout.R_T1, Layout.BRIDGES, Layout.radius, Layout.off
	local STONE, EDGE = Palette.STONE, Palette.EDGE
	local part, box, cells, curve, CF = k.part, k.box, k.cells, k.curve, k.CF
	for _, a in BRIDGES do
		cells(2, -136, -136, 136, 136, function(x, z)
			local d, o = radius(x, z), off(x, z, a)
			return d > R_T0 + 1 and d < R_T1 - 1 and o < 27.4 and "terrace"
		end, function(_, x0, z0, x1, z1)
			box("Terraces", "terrace", x0, UP, z0, x1, TERRACE, z1, STONE, {})
		end)
		local sides = { { R_T0, R_T0 + 3 }, { R_T1 - 3, R_T1 } }
		for _, s in sides do
			curve(
				"Terraces",
				"terrace wall",
				s[1],
				s[2],
				UP,
				TERRACE + 0.6,
				a - 28,
				a + 28,
				7,
				EDGE,
				nil,
				nil
			)
		end
		for _, e in { -1, 1 } do
			-- Closed ends.
			local q = rad(a + e * 27.6)
			part(
				"Terraces",
				"terrace end",
				{ R_T1 - R_T0 - 1, TERRACE - UP - 0.1, 1.6 },
				CF.new(122 * cos(q), (UP + TERRACE) / 2 - 0.05, 122 * sin(q)) * CF.Angles(0, -q, 0),
				EDGE,
				{}
			)
		end
	end
	for _, a in { 180, 0 } do
		curve(
			"Terraces",
			"high walk",
			117,
			129,
			TERRACE - 2,
			TERRACE,
			a + 28,
			a + 62,
			2.8333333,
			STONE,
			nil,
			nil
		)
		curve(
			"Terraces",
			"high walk edge",
			116,
			117.4,
			TERRACE - 2.4,
			TERRACE + 1.2,
			a + 28,
			a + 62,
			2.8333333,
			EDGE,
			nil,
			nil
		)
		curve(
			"Terraces",
			"high walk edge",
			128.6,
			130,
			TERRACE - 2.4,
			TERRACE + 1.2,
			a + 28,
			a + 62,
			2.8333333,
			EDGE,
			nil,
			nil
		)
		for _, m in { 36, 45, 54 } do
			local q = rad(a + m)
			part(
				"Terraces",
				"high walk pier",
				{ 3, TERRACE - 2 - UP, 3 },
				CF.new(123 * cos(q), (UP + TERRACE - 2) / 2, 123 * sin(q)) * CF.Angles(0, -q, 0),
				EDGE,
				{}
			)
		end
	end
end
