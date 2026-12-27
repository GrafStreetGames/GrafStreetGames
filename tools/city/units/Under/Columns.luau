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
		for _, s in if near then { -1, 1 } else {} do
			local sx, sz = if alongX then s * hx else hx * s, if alongX then hz * s else s * hz
			box(
				"Columns",
				"angle",
				x + sx - 0.35,
				1.8,
				z + sz - 0.35,
				x + sx + 0.25,
				11,
				z + sz + 0.25,
				Shared.RUST,
				steel
			)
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
				if hash(x + s, z) < 0.7 then
					local half = math.min(long - 1.2, 5)
					local glass = Shared.BACKLIT[(index + (if s > 0 then 1 else 0)) % 3 + 1]
					on("backlit", at - half, at + half, 2.4, 6.8, 0, 0.2, glass, GLOW, "Glow")
					on("blind", at - half, at + half, 6.8, 9.4, 0, 0.2, Shared.dim(glass), GLOW, "Glow")
					on("mullion", at - 0.2, at + 0.2, 2.4, 9.4, 0.2, 0.45, Shared.TRIM)
					on("transom", at - half, at + half, 6.8, 7.2, 0.2, 0.4, Shared.TRIM)
					on("rail", at - half - 0.4, at + half + 0.4, 9.4, 10, 0, 0.55, Shared.TRIM)
					on("rail", at - half - 0.4, at + half + 0.4, 1.8, 2.4, 0, 0.55, Shared.TRIM)
				else
					on("shutter", at - 4, at + 4, 1.8, 8.4, 0, 0.25, Shared.SHUTTER, steel)
					for r = 0, 1 do
						on("slat", at - 4, at + 4, 3.6 + r * 2.4, 3.9 + r * 2.4, 0.25, 0.4, Shared.TRIM)
					end
				end
			end
		end
	end
end
