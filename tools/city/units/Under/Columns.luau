--!strict
-- What holds up the upper city: brick piers and steel-bound columns with a base, a head, and braces to the ceiling.
-- Their size and place are those of the layout.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UNDER, GALLERY, PLAZA, RING, grid, radius =
		Layout.UNDER, Layout.GALLERY, Layout.PLAZA, Layout.RING, Layout.grid, Layout.radius
	local box, part, CF, V = k.box, k.part, k.CF, k.V
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash
	local steel = { material = "Metal", solid = false, shadow = false }

	-- A sleeve around a column.
	local function sleeve(name, x, z, hx, hz, y0, y1, out, rgb, material: string?)
		box("Columns", name, x - hx - out, y0, z - hz - out, x + hx + out, y1, z + hz + out, rgb, {
			material = material,
			solid = false,
			shadow = false,
		})
	end
	local function column(x, y0, z, half, top)
		box("Columns", "column", x - half, y0, z - half, x + half, top, z + half, Shared.CONCRETE)
		sleeve("base", x, z, half, half, y0 - 0.1, y0 + 2, 0.45, Shared.FOOT)
		sleeve("head", x, z, half, half, top - 2.4, top - 0.1, 0.55, Shared.STEEL, "Metal")
		sleeve("collar", x, z, half, half, y0 + 9, y0 + 9.7, 0.3, Shared.STEEL, "Metal")
	end
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
		column(x, GALLERY, z, 3, UNDER)
		x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
		column(x, PLAZA, z, 2, GALLERY - 2)
		column(x, GALLERY, z, 2, RING - 2)
		for _, y in { PLAZA + 9.95, GALLERY + 9.95 } do
			box(
				"Glow",
				"column line",
				x - 2.12,
				y,
				z - 2.12,
				x + 2.12,
				y + 0.22,
				z + 2.12,
				if i % 4 == 1 then Shared.RED else Shared.ORANGE,
				GLOW
			)
		end
	end

	for index, g in grid do
		local x, z, hx, hz = g[1], g[2], g[3], g[4]
		local alongX = hx >= hz
		local near = radius(x, z) < 290
		local low = Shared.DADO_TOP
		box(
			"Columns",
			"pier",
			x - hx,
			0,
			z - hz,
			x + hx,
			low,
			z + hz,
			Shared.DADO[1],
			{ material = "Concrete" }
		)
		box(
			"Columns",
			"pier",
			x - hx,
			low,
			z - hz,
			x + hx,
			UNDER,
			z + hz,
			Shared.BRICK,
			{ material = "Concrete" }
		)
		sleeve("base", x, z, hx, hz, -0.1, 1.8, 0.5, Shared.FOOT)
		if near then
			for _, y in { 14.2, 18 } do
				sleeve("course", x, z, hx, hz, y, y + 0.2, 0.12, Shared.TRIM)
			end
		end
		sleeve("head", x, z, hx, hz, UNDER - 2.6, UNDER - 0.2, 0.6, Shared.STEEL, "Metal")
		if near then
			sleeve("collar", x, z, hx, hz, 11, 11.8, 0.35, Shared.CONCRETE)
		end
		-- Braces from the head out to the ceiling, along the long side.
		for _, s in if near then { -1, 1 } else {} do
			local a = V.new(x + (if alongX then s * hx else 0), UNDER - 6, z + (if alongX then 0 else s * hz))
			local b = a + V.new(if alongX then s * 4.6 else 0, 6, if alongX then 0 else s * 4.6)
			part(
				"Columns",
				"brace",
				{ 0.8, 0.8, (b - a).Magnitude },
				CF.lookAt((a + b) / 2, b),
				Shared.STEEL,
				steel
			)
		end
		-- On the long faces: a backlit panel to stand a figure against, or a shutter.
		local long = if alongX then hx else hz
		if long >= 6 then
			for _, s in { -1, 1 } do
				local bay = {
					face = if alongX then (if s > 0 then "+z" else "-z") else (if s > 0 then "+x" else "-x"),
					plane = if alongX then z + s * hz else x + s * hx,
				}
				local at = if alongX then x else z
				local function on(name, a0, a1, y0, y1, d0, d1, rgb, options: Kit.Options?, where: string?)
					Shared.slab(
						k,
						where or "Columns",
						name,
						bay,
						a0,
						a1,
						y0,
						y1,
						d0,
						d1,
						rgb,
						options or DECOR
					)
				end
				local h = hash(x + s, z)
				if h < 0.3 then
					-- A serving hatch: a lit room behind a counter, under a shallow hood.
					local glass = Shared.BACKLIT[(index + (if s > 0 then 1 else 0)) % 3 + 1]
					on("backlit", at - 2.6, at + 2.6, 2.8, 6.4, 0, 0.12, glass, GLOW, "Glow")
					on("lamp strip", at - 2.2, at + 2.2, 6, 6.3, 0.12, 0.22, Shared.PALE, GLOW, "Glow")
					on("jamb", at - 3.1, at - 2.6, 1.8, 6.4, 0, 0.7, Shared.TRIM)
					on("jamb", at + 2.6, at + 3.1, 1.8, 6.4, 0, 0.7, Shared.TRIM)
					on("rail", at - 3.4, at + 3.4, 6.4, 7.2, 0, 1.1, Shared.TRIM)
					on("counter", at - 3.2, at + 3.2, 2.2, 2.8, 0, 0.9, Shared.FOOT)
					on("goods", at - 1.8, at - 0.4, 2.8, 4.2, 0.12, 0.6, Shared.CLOTH[index % 4 + 1])
				elseif h < 0.65 then
					on("shutter", at - 3.2, at + 3.2, 1.8, 7.6, 0, 0.25, Shared.SHUTTER, steel)
					for r = 0, 1 do
						on("slat", at - 3.2, at + 3.2, 3.2 + r * 1.5, 3.45 + r * 1.5, 0.25, 0.4, Shared.TRIM)
					end
					on("rail", at - 3.6, at + 3.6, 7.6, 8.4, 0, 0.7, Shared.TRIM)
				else
					-- Meter boxes and two posters.
					on("cabinet", at - 3.6, at - 1.4, 2.4, 6.6, 0, 0.8, Shared.PATCH[1], steel)
					on("cabinet", at - 1, at + 0.4, 3.4, 5.8, 0, 0.55, Shared.STEEL, steel)
					on("poster", at + 1.2, at + 3, 3, 6.8, 0, 0.08, Shared.CLOTH[index % 4 + 1])
				end
			end
		end
	end
end
