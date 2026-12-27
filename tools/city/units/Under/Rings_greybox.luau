--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Walls and edges of the gallery and the arcade.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local GALLERY, PLAZA, R_STREET, R_GALLERY, R_ARCADE, rift, STAIRS8, near =
		Layout.GALLERY,
		Layout.PLAZA,
		Layout.R_STREET,
		Layout.R_GALLERY,
		Layout.R_ARCADE,
		Layout.rift,
		Layout.STAIRS8,
		Layout.near
	local EDGE, GLOW = Palette.EDGE, Palette.GLOW
	local part, curve, CF = k.part, k.curve, k.CF
	curve(
		"Edges",
		"gallery edge",
		R_GALLERY - 1,
		R_GALLERY + 2.5,
		GALLERY - 2.4,
		GALLERY + 0.4,
		0,
		360,
		7.5,
		{ 84, 78, 76 },
		nil,
		nil
	)
	curve(
		"UnderWalls",
		"arcade wall",
		R_ARCADE - 1,
		R_ARCADE + 2.5,
		PLAZA,
		GALLERY - 2,
		0,
		360,
		7.5,
		{ 66, 60, 60 },
		nil,
		function(mid)
			return near(mid, { 0, 180 }, 11)
		end
	)
	curve(
		"UnderWalls",
		"street edge",
		R_STREET - 1.5,
		R_STREET + 2.5,
		GALLERY,
		0.4,
		0,
		360,
		5,
		{ 84, 78, 76 },
		nil,
		function(mid)
			return near(mid, STAIRS8, 4)
		end
	)
	curve(
		"Glow",
		"gallery light",
		R_GALLERY - 1.3,
		R_GALLERY - 0.8,
		GALLERY - 1.6,
		GALLERY - 1.2,
		0,
		360,
		7.5,
		{ 176, 100, 44 },
		GLOW,
		nil
	)

	for _, y in { 0 } do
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
end
