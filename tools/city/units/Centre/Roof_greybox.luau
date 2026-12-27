--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. The round glass roof, closed.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad, sqrt, abs = math.cos, math.sin, math.rad, math.sqrt, math.abs
	local RING, R_GLASS, radius = Layout.RING, Layout.R_GLASS, Layout.radius
	local STEEL = Palette.STEEL
	local part, box, cells, CF = k.part, k.box, k.cells, k.CF
	local PITCH = 8
	for i = -6, 5 do
		for j = -6, 5 do
			local x, z = i * PITCH, j * PITCH
			local fx, fz = math.max(abs(x), abs(x + PITCH)), math.max(abs(z), abs(z + PITCH))
			local middle = x >= -16 and x < 16 and z >= -16 and z < 16
			if radius(fx, fz) < R_GLASS + 1 and not middle then
				local p = box(
					"GlassRoof",
					"pane",
					x + 0.5,
					RING - 0.8,
					z + 0.5,
					x + 7.5,
					RING - 0.2,
					z + 7.5,
					{ 158, 206, 216 },
					{ material = "Glass", clear = 0.6, shadow = false }
				)
				p:SetAttribute("Breakable", true)
			end
		end
	end
	for i = -5, 5 do
		local a = i * PITCH
		local h = sqrt((R_GLASS + 0.4) ^ 2 - a * a)
		local spans = if abs(a) < 12 then { { -h, -12 }, { 12, h } } else { { -h, h } }
		for _, s in spans do
			box(
				"GlassRoof",
				"steel",
				a - 0.5,
				RING - 1.6,
				s[1],
				a + 0.5,
				RING - 0.35,
				s[2],
				STEEL,
				{ material = "Metal" }
			)
			box(
				"GlassRoof",
				"steel",
				s[1],
				RING - 1.7,
				a - 0.5,
				s[2],
				RING - 0.15,
				a + 0.5,
				STEEL,
				{ material = "Metal" }
			)
		end
	end
	-- Steel between the square panes and the round rim, and the frame around the column.
	cells(1, -46, -46, 92, 92, function(x, z)
		if radius(x, z) > R_GLASS + 1.5 then
			return nil
		end
		local i, j = math.floor(x / PITCH) * PITCH, math.floor(z / PITCH) * PITCH
		local fx, fz = math.max(abs(i), abs(i + PITCH)), math.max(abs(j), abs(j + PITCH))
		if radius(fx, fz) < R_GLASS + 1 then
			return i >= -16
				and i < 16
				and j >= -16
				and j < 16
				and not (abs(x) < 12 and abs(z) < 12)
				and "steel"
		end
		return "steel"
	end, function(kind, x0, z0, x1, z1)
		box("GlassRoof", kind, x0, RING - 1.4, z0, x1, RING - 0.4, z1, STEEL, { material = "Metal" })
	end)
	for i = 0, 7 do
		local a = rad(i * 45 + 22.5)
		part(
			"GlassRoof",
			"rib",
			{ 0.8, 0.5, 28 },
			CF.new(30 * cos(a), RING - 1.95, 30 * sin(a)) * CF.Angles(0, -a + rad(90), 0),
			STEEL,
			{ material = "Metal", solid = false }
		)
	end
end
