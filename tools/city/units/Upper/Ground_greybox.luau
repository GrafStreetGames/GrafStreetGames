--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Promenade floor and the edges of its openings.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local floorKind, GRATE, UP, UNDER, R_RIM, rift, X0, Z0, NX, NZ, BRIDGES, near =
		Layout.floorKind,
		Layout.GRATE,
		Layout.UP,
		Layout.UNDER,
		Layout.R_RIM,
		Layout.rift,
		Layout.X0,
		Layout.Z0,
		Layout.NX,
		Layout.NZ,
		Layout.BRIDGES,
		Layout.near
	local STONE, STONE2, EDGE, GLOW, DECOR =
		Palette.STONE, Palette.STONE2, Palette.EDGE, Palette.GLOW, Palette.DECOR
	local part, box, cells, curve, CF = k.part, k.box, k.cells, k.curve, k.CF
	cells(2, X0, Z0, NX, NZ, floorKind, function(kind, x0, z0, x1, z1)
		if kind == GRATE then
			box(
				"UpperFloor",
				kind,
				x0,
				UP - 1,
				z0,
				x1,
				UP,
				z1,
				{ 150, 146, 138 },
				{ material = "Glass", clear = 0.4, shadow = false }
			)
		else
			box("UpperFloor", kind, x0, UP - 1, z0, x1, UP, z1, STONE)
		end
	end)
	curve("Edges", "rim", R_RIM - 1, R_RIM + 3, UNDER - 0.4, UP + 0.6, 0, 360, 5, EDGE, nil, nil)
	curve("UpperFloor", "inlay", 154, 157, UP - 0.5, UP + 0.2, 0, 360, 3, STONE2, DECOR, function(mid)
		local x, z = 155 * cos(rad(mid)), 155 * sin(rad(mid))
		return rift(x, z) or near(mid, BRIDGES, 4)
	end)
	for _, y in { UP } do
		for _, d in { 150, 177 } do
			curve(
				"Edges",
				"rift edge",
				d,
				d + 3,
				y - 1.4,
				y + 0.5,
				0,
				360,
				3,
				if y == 0 then { 84, 78, 76 } else EDGE,
				nil,
				function(mid)
					return not rift(165 * cos(rad(mid)), 165 * sin(rad(mid)))
				end
			)
		end
		for _, a in { 34, 146, 214, 326 } do
			part(
				"Edges",
				"rift edge",
				{ 30, 2, 3 },
				CF.new(165 * cos(rad(a)), y - 0.38, 165 * sin(rad(a))) * CF.Angles(0, -rad(a), 0),
				if y == 0 then { 84, 78, 76 } else EDGE,
				{}
			)
		end
	end
	curve(
		"Glow",
		"rim light",
		R_RIM - 1.3,
		R_RIM - 0.8,
		UP - 0.9,
		UP - 0.5,
		0,
		360,
		5,
		{ 176, 150, 104 },
		GLOW,
		nil
	)
end
