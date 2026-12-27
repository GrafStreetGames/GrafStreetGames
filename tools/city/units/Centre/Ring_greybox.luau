--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. The inner ring around the glass roof.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local RING, R_GLASS, R_RING, BRIDGES, DIAGONALS, radius, near =
		Layout.RING,
		Layout.R_GLASS,
		Layout.R_RING,
		Layout.BRIDGES,
		Layout.DIAGONALS,
		Layout.radius,
		Layout.near
	local STONE, EDGE, GREEN = Palette.STONE, Palette.EDGE, Palette.GREEN
	local box, cells, curve = k.box, k.cells, k.curve
	cells(2, -64, -64, 64, 64, function(x, z)
		local d = radius(x, z)
		return d > R_GLASS and d < R_RING and "inner ring"
	end, function(kind, x0, z0, x1, z1)
		box("UpperFloor", kind, x0, RING - 2, z0, x1, RING, z1, STONE, {})
	end)
	curve(
		"Edges",
		"ring outside",
		R_RING - 3,
		R_RING + 1,
		RING - 2.4,
		RING + 0.6,
		0,
		360,
		7.5,
		EDGE,
		nil,
		nil
	)
	curve(
		"Edges",
		"ring planter",
		R_GLASS + 0.5,
		R_GLASS + 4,
		RING - 2.4,
		RING + 1.8,
		0,
		360,
		7.5,
		EDGE,
		nil,
		function(mid)
			return near(mid, BRIDGES, 12) or near(mid, DIAGONALS, 8)
		end
	)
	curve(
		"Green",
		"ring hedge",
		R_GLASS + 1.2,
		R_GLASS + 3.3,
		RING + 1.8,
		RING + 3,
		0,
		360,
		7.5,
		GREEN,
		{ material = "Grass", solid = false },
		function(mid)
			return near(mid, BRIDGES, 12) or near(mid, DIAGONALS, 8)
		end
	)
end
