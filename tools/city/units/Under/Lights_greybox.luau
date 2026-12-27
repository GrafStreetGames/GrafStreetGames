--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Work lights of the under layer.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad, abs = math.cos, math.sin, math.rad, math.abs
	local UNDER, R_T0, R_T1, blocks, solidLow, hit, gateZone, grid, WAY =
		Layout.UNDER,
		Layout.R_T0,
		Layout.R_T1,
		Layout.blocks,
		Layout.solidLow,
		Layout.hit,
		Layout.gateZone,
		Layout.grid,
		Layout.WAY
	local WARM, RED, WORK, GLOW = Palette.WARM, Palette.RED, Palette.WORK, Palette.GLOW
	local part, box, light, lampLight, CF = k.part, k.box, k.light, k.lampLight, k.CF
	local function workLight(x, y, z, half, rgb, deep: number?)
		local w, d = half + 0.3, (deep or half) + 0.3
		lampLight(
			box(
				"Glow",
				"work light",
				x - w,
				y,
				z - d,
				x + w,
				y + 0.6,
				z + d,
				{ rgb[1] * 0.75, rgb[2] * 0.7, rgb[3] * 0.65 },
				GLOW
			),
			rgb,
			2.3
		)
	end
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
		if i % 2 == 0 then
			workLight(x, 3, z, 3, WARM)
		end
		x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
		if i % 2 == 1 then
			workLight(x, -13, z, 2, if i % 4 == 1 then RED else WARM)
		end
	end
	for i, g in grid do
		workLight(g[1], 9, g[2], g[3], if i % 5 == 0 then RED elseif i % 7 == 0 then WORK else WARM, g[4])
	end
	for _, s in { -1, 1 } do
		light(
			box("Glow", "tunnel lamp", s * 98, -10.6, -2, s * 102, -10, 2, { 180, 60, 36 }, GLOW),
			RED,
			40,
			2
		)
		light(
			box("Glow", "tunnel lamp", s * 135, -10.6, s * 6, s * 139, -10, s * 10, { 190, 120, 60 }, GLOW),
			WARM,
			40,
			2
		)
		light(
			box("Glow", "tunnel lamp", s * 182, -10.6, s * 14, s * 186, -10, s * 18, { 190, 120, 60 }, GLOW),
			WARM,
			40,
			2
		)
	end

	local lit = {}
	for _, g in grid do
		table.insert(lit, g)
	end
	for _, b in blocks do
		if b.bottom < UNDER then
			for face, n in WAY do
				local q = b.box
				local from, to = if n[1] ~= 0 then q[2] else q[1], if n[1] ~= 0 then q[4] else q[3]
				for at = from + 12, to - 12, 24 do
					local x = if n[1] > 0 then q[3] elseif n[1] < 0 then q[1] else at
					local z = if n[2] > 0 then q[4] elseif n[2] < 0 then q[2] else at
					local dark = not hit(solidLow, x + n[1] * 5, z + n[2] * 5, 0)
						and not gateZone(x + n[1], z + n[2], 0)
						and abs(x) < 430
						and abs(z) < 420
						and not (abs(x) < 72 and abs(z) > 366)
					for _, l in lit do
						if (l[1] - x) ^ 2 + (l[2] - z) ^ 2 < 32 ^ 2 then
							dark = false
						end
					end
					if dark then
						table.insert(lit, { x, z })
						local rgb = if #lit % 4 == 0 then WORK else WARM
						local lx, lz, hx, hz =
							x + n[1] * 0.8, z + n[2] * 0.8, 0.8 + abs(n[2]) * 1.7, 0.8 + abs(n[1]) * 1.7
						local lamp = box(
							"Glow",
							"wall lamp",
							lx - hx,
							8.4,
							lz - hz,
							lx + hx,
							9.2,
							lz + hz,
							{ rgb[1] * 0.75, rgb[2] * 0.7, rgb[3] * 0.65 },
							GLOW
						)
						lampLight(lamp, rgb, 2.3)
					end
				end
			end
		end
	end

	for i = 0, 15 do
		local a = rad(math.floor(i / 4) * 90 + ({ -11, -4, 4, 11 })[i % 4 + 1])
		local out = i % 2 == 0
		local d = if out then R_T1 + 1 else R_T0 - 1
		local lamp = part(
			"Glow",
			"core lamp",
			{ 2, 0.8, 5 },
			CF.new(d * cos(a), 9, d * sin(a)) * CF.Angles(0, -a, 0),
			{ 190, 124, 68 },
			GLOW
		)
		lampLight(lamp, WARM, 2.2)
	end
end
