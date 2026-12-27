--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. What carries the terraces: closed blocks below the promenade.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UNDER, R_T0, R_T1, BRIDGES, radius, off =
		Layout.UNDER, Layout.R_T0, Layout.R_T1, Layout.BRIDGES, Layout.radius, Layout.off
	local part, box, cells, curve, CF = k.part, k.box, k.cells, k.curve, k.CF
	for _, a in BRIDGES do
		cells(2, -136, -136, 136, 136, function(x, z)
			local d, o = radius(x, z), off(x, z, a)
			return d > R_T0 + 1 and d < R_T1 - 1 and o < 15.4 and "core"
		end, function(_, x0, z0, x1, z1)
			box("UnderWalls", "core", x0, 0, z0, x1, UNDER, z1, { 58, 54, 58 })
		end)
		for _, s in { { R_T0, R_T0 + 3 }, { R_T1 - 3, R_T1 } } do
			curve(
				"UnderWalls",
				"core wall",
				s[1],
				s[2],
				0,
				UNDER,
				a - 16,
				a + 16,
				4,
				{ 66, 60, 62 },
				nil,
				nil
			)
		end
		for _, e in { -1, 1 } do
			local q = rad(a + e * 15.8)
			part(
				"UnderWalls",
				"core end",
				{ R_T1 - R_T0 - 1, UNDER - 0.1, 1.6 },
				CF.new(122 * cos(q), UNDER / 2, 122 * sin(q)) * CF.Angles(0, -q, 0),
				{ 66, 60, 62 },
				{}
			)
		end
	end
end
