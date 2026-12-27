--!strict
-- The round glass roof, closed: small breakable panes under a dark steel web of spokes, rings and diagonals, with a
-- smooth steel collar round the rim. Panes are not Glass material, which would hide the hologram seen from below.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local PITCH = 4
local HUB = 16 -- half the width of the solid steel frame round the column

return function(k: Kit.Kit)
	local cos, sin, rad, abs, max = math.cos, math.sin, math.rad, math.abs, math.max
	local RING, R_GLASS, radius = Layout.RING, Layout.R_GLASS, Layout.radius
	local STEEL = Palette.STEEL
	local part, box, cells, curve, V, CF = k.part, k.box, k.cells, k.curve, k.V, k.CF
	local metal = { material = "Metal", solid = false }

	local function pane(x: number, z: number): boolean
		local fx, fz = max(abs(x), abs(x + PITCH)), max(abs(z), abs(z + PITCH))
		return radius(fx, fz) < R_GLASS + 1.5 and not (x >= -HUB and x < HUB and z >= -HUB and z < HUB)
	end
	for i = -12, 11 do
		for j = -12, 11 do
			local x, z = i * PITCH, j * PITCH
			if pane(x, z) then
				local p = box(
					"GlassRoof",
					"pane",
					x,
					RING - 0.8,
					z,
					x + PITCH,
					RING - 0.2,
					z + PITCH,
					{ 150, 206, 214 },
					{
						material = "SmoothPlastic",
						clear = 0.78,
						shine = 0.12,
						shadow = false,
					}
				)
				p:SetAttribute("Breakable", true)
			end
		end
	end
	-- Solid steel: the hub round the column, and what is left between the panes and the rim.
	cells(2, -46, -46, 46, 46, function(x, z)
		if radius(x, z) > R_GLASS - 2 or (abs(x) < 12 and abs(z) < 12) then
			return nil
		end
		if abs(x) < HUB and abs(z) < HUB then
			return "hub"
		end
		return not pane(math.floor(x / PITCH) * PITCH, math.floor(z / PITCH) * PITCH) and "edge"
	end, function(_, x0, z0, x1, z1)
		box("GlassRoof", "steel", x0, RING - 1.4, z0, x1, RING - 0.4, z1, STEEL, { material = "Metal" })
	end)

	-- The web. Each bar runs through the panes, so that one set of parts is the frame from above and from below.
	local function bar(
		name: string,
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		wide: number,
		high: number
	)
		local a, b = V.new(x0, RING - 0.8, z0), V.new(x1, RING - 0.8, z1)
		part(
			"GlassRoof",
			name,
			{ wide, high, (b - a).Magnitude + wide * 0.6 },
			CF.lookAt((a + b) / 2, b),
			STEEL,
			metal
		)
	end
	local function at(r: number, a: number): (number, number)
		return r * cos(rad(a)), r * sin(rad(a))
	end
	local OUT, MID = 41, 29
	for i = 0, 15 do
		local a = i * 22.5
		-- Spokes start at the square hub.
		local from = HUB / max(abs(cos(rad(a))), abs(sin(rad(a))))
		local x0, z0 = at(from, a)
		local x1, z1 = at(OUT, a)
		bar("spoke", x0, z0, x1, z1, 0.55, 1.55)
		local ax, az = at(MID, a)
		local bx, bz = at(MID, a + 22.5)
		bar("web ring", ax, az, bx, bz, 0.5, 1.5)
		local ox, oz = at(OUT, a + 11.25)
		bar("diagonal", ax, az, ox, oz, 0.3, 1.45)
		bar("diagonal", bx, bz, ox, oz, 0.3, 1.4)
		-- Lamps under the joints, and a pale stud on top of them.
		local lx, lz = at(MID, a)
		part(
			"GlassRoof",
			"joint",
			{ 1.3, 1.8, 1.3 },
			CF.new(lx, RING - 0.85, lz) * CF.Angles(0, -rad(a), 0),
			STEEL,
			metal
		)
		local lamp = part(
			"Glow",
			"roof lamp",
			{ 0.7, 0.25, 0.7 },
			CF.new(lx, RING - 1.85, lz),
			Palette.WARM,
			Palette.GLOW
		)
		lamp:AddTag("CityHologram")
		lamp:SetAttribute("Glow", "lamp")
		lamp:SetAttribute("At", i / 16)
	end
	-- The collar: flat on top, a little step, with a thin light line along its inner edge.
	curve(
		"GlassRoof",
		"roof collar",
		OUT - 1.5,
		R_GLASS + 0.7,
		RING - 0.6,
		RING + 0.15,
		0,
		360,
		7.5,
		STEEL,
		{ material = "Metal" },
		nil
	)
	for i = 0, 47 do
		local a = i * 7.5 + 3.75
		local line = part(
			"Glow",
			"collar line",
			{ 0.35, 0.2, 4.4 },
			CF.new((OUT - 0.7) * cos(rad(a)), RING + 0.25, (OUT - 0.7) * sin(rad(a)))
				* CF.Angles(0, -rad(a), 0),
			{ 190, 148, 96 },
			Palette.GLOW
		)
		line:AddTag("CityHologram")
		line:SetAttribute("Glow", "line")
		line:SetAttribute("At", a / 360)
	end
end
