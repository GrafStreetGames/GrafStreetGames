--!strict
-- Work lights of the under layer: at most one good lamp where one is needed, with dark between the pools. Each is a
-- hooded fitting on a wall or pier, a bright lens, a real light and a faint cone in the wet air.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local R_T0, R_T1, GALLERY, PLAZA, grid, radius =
		Layout.R_T0, Layout.R_T1, Layout.GALLERY, Layout.PLAZA, Layout.grid, Layout.radius
	local part, box, CF, V = k.part, k.box, k.CF, k.V
	local GLOW, DECOR, hash = Shared.GLOW, Shared.DECOR, Shared.hash

	local placed: { any } = {}
	local function free(x: number, y: number, z: number, apart: number): boolean
		for _, p in placed do
			if (p - V.new(x, y, z)).Magnitude < apart then
				return false
			end
		end
		return true
	end

	local puddles = 0
	-- Wet stone where the light lands: the highlight needs something smooth.
	local function puddle(at: any)
		puddles += 1
		for n = 0, 1 do
			local hw, hl = 3.6 - n * 1.3, 2.4 + n * 1.5
			local x, z = at.X + (hash(puddles, n) - 0.5) * 2, at.Z + (hash(n, puddles) - 0.5) * 2
			local top = at.Y + 0.028 + n * 0.006 + (puddles % 7) * 0.001
			box("UnderFloor", "pool", x - hw, at.Y - 0.2, z - hl, x + hw, top, z + hl, Shared.WET, {
				material = "SmoothPlastic",
				clear = 0.5,
				solid = false,
				shadow = false,
			})
		end
	end

	-- `cf` is on the wall at lamp height, its -Z looking away from the wall.
	local function lamp(
		cf: any,
		rgb: Shared.Rgb,
		glow: Shared.Rgb,
		range: number,
		bright: number,
		drop: number
	)
		table.insert(placed, cf.Position)
		part("Lamps", "bracket", { 0.5, 0.5, 1.4 }, cf * CF.new(0, 0.5, -0.7), Shared.STEEL, DECOR)
		part("Lamps", "hood", { 2.6, 0.5, 1.6 }, cf * CF.new(0, 0.15, -1.7), Shared.TRIM, DECOR)
		local lens = part("Glow", "lens", { 2, 0.3, 1.1 }, cf * CF.new(0, -0.25, -1.7), glow, GLOW)
		k.light(lens, rgb, math.min(60, range * 1.15), bright * 1.4)
		if drop > 0 then
			local top = (cf * CF.new(0, -0.4, -1.7)).Position
			local foot = (cf * CF.new(0, -drop, -2.6)).Position
			Shared.shaft(k, lens, top, foot, 1.4, 8, rgb, 0.86)
		end
	end
	local WARM = { Shared.WARM, Shared.AMBER }
	local FIRE = { Shared.FIRE, Shared.ORANGE }
	local COLD = { Shared.COLD, { 170, 190, 220 } }
	local TEAL = { Shared.TEAL, Shared.CYAN }
	local RED = { Shared.REDLIGHT, Shared.RED }

	-- The old walls: at the posts between bays, the middle of the map first.
	local bays = table.clone((Shared.walls()))
	table.sort(bays, function(a, b)
		return radius(a.x, a.z) < radius(b.x, b.z)
	end)
	local walls = 0
	for _, bay in bays do
		if walls >= 28 then
			break
		end
		local n = Layout.WAY[bay.face]
		local x = if n[1] ~= 0 then bay.plane else bay.at - bay.wide / 2 + 0.45
		local z = if n[1] ~= 0 then bay.at - bay.wide / 2 + 0.45 else bay.plane
		local y = 10
		if bay.flush or not free(x, y, z, 40) then
			continue
		end
		walls += 1
		local h = hash(bay.x, bay.z)
		local c = if h < 0.55
			then WARM
			elseif h < 0.72 then FIRE
			elseif h < 0.86 then TEAL
			elseif h < 0.93 then RED
			else COLD
		lamp(
			CF.lookAlong(V.new(x + n[1] * 0.8, y, z + n[2] * 0.8), V.new(n[1], 0, n[2])),
			c[1],
			c[2],
			34,
			2,
			9
		)
	end

	-- Piers: one lamp on one face, turned to the middle of the map.
	local sorted = table.clone(grid)
	table.sort(sorted, function(a, b)
		return radius(a[1], a[2]) < radius(b[1], b[2])
	end)
	local piers = 0
	for i, g in sorted do
		local x, z, hx, hz = g[1], g[2], g[3], g[4]
		if piers >= 18 then
			break
		end
		if i % 2 == 0 and radius(x, z) > 215 then
			continue
		end
		local face = if hx >= hz
			then V.new(0, 0, if z > 0 then -1 else 1)
			else V.new(if x > 0 then -1 else 1, 0, 0)
		local at = V.new(x + face.X * (hx + 0.35), 10, z + face.Z * (hz + 0.35))
		if not free(at.X, at.Y, at.Z, 30) then
			continue
		end
		piers += 1
		local h = hash(x, z)
		local c = if h < 0.6 then WARM elseif h < 0.75 then FIRE elseif h < 0.9 then COLD else RED
		lamp(CF.lookAlong(at, face), c[1], c[2], 36, 2.1, 9)
		if
			not Layout.hit(Layout.solidLow, at.X + face.X * 6, at.Z + face.Z * 6, 4)
			and radius(x, z) > Layout.R_STREET + 10
		then
			puddle(V.new(at.X + face.X * 6, 0, at.Z + face.Z * 6))
		end
	end

	-- Gallery and plaza: the ring columns, lamps facing into the open round.
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		if i % 2 == 0 then
			local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
			local out = V.new(-cos(a), 0, -sin(a))
			lamp(CF.lookAlong(V.new(x, GALLERY + 10, z) + out * 3.6, out), WARM[1], WARM[2], 32, 1.9, 9)
			puddle(V.new(x, GALLERY, z) + out * 9)
		else
			local x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
			local out = V.new(-cos(a), 0, -sin(a))
			local c = if i % 4 == 1 then RED else FIRE
			lamp(CF.lookAlong(V.new(x, PLAZA + 9, z) + out * 2.6, out), c[1], c[2], 34, 1.8, 8)
			puddle(V.new(x, PLAZA, z) + out * 8)
		end
	end
	-- The cores under the terraces.
	for i = 0, 7 do
		local a = rad(math.floor(i / 2) * 90 + ({ -8, 8 })[i % 2 + 1])
		local out = i % 2 == 0
		local way = if out then 1 else -1
		local d = if out then R_T1 + 0.2 else R_T0 - 0.2
		local n = V.new(way * cos(a), 0, way * sin(a))
		local c = if i % 3 == 0 then TEAL else WARM
		lamp(CF.lookAlong(V.new(d * cos(a), 10.4, d * sin(a)), n), c[1], c[2], 36, 2, 9)
	end

	-- The service tunnel.
	for _, s in { -1, 1 } do
		for _, t in { { 92, 0, RED }, { 114, 0, COLD }, { 165, 16, WARM } } do
			local x, z, c = s * t[1], s * t[2], t[3]
			local lens = box("Glow", "tunnel lamp", x - 2, -10.4, z - 0.6, x + 2, -10, z + 0.6, c[2], GLOW)
			k.light(lens, c[1], 36, 1.8)
			box("Lamps", "tunnel housing", x - 2.4, -10.3, z - 1, x + 2.4, -9.92, z + 1, Shared.TRIM, DECOR)
		end
	end

	-- Where no wall or pier can hold a lamp, one hangs from the ceiling: each in the darkest place that is left.
	local spots = {}
	for x = -330, 330, 12 do
		for z = -336, 336, 12 do
			local d, kind = radius(x, z), Layout.floorKind(x, z)
			if
				d > Layout.R_STREET + 8
				and d < 330
				and kind ~= nil
				and kind ~= Layout.GRATE
				and Layout.lowerFree(x, z, 3)
				and not (
					d < Layout.R_T1 + 3 and Layout.near(math.deg(math.atan2(z, x)) % 360, Layout.BRIDGES, 19)
				)
			then
				table.insert(spots, V.new(x, 0, z))
			end
		end
	end
	for hung = 1, 18 do
		local best, score = nil, -math.huge
		for _, p in spots do
			local nearest = 90
			for _, q in placed do
				if q.Y > -4 then
					nearest = math.min(nearest, math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2))
				end
			end
			local value = nearest - p.Magnitude * 0.09
			if value > score then
				best, score = p, value
			end
		end
		if not best then
			break
		end
		local x, z = best.X, best.Z
		table.insert(placed, V.new(x, 14, z))
		local rgb = if hung % 5 == 0 then TEAL elseif hung % 3 == 0 then FIRE else WARM
		box("Lamps", "stem", x - 0.2, 14.9, z - 0.2, x + 0.2, Layout.UNDER, z + 0.2, Shared.TRIM, DECOR)
		box("Lamps", "shade", x - 2, 14.2, z - 2, x + 2, 14.9, z + 2, Shared.STEEL, DECOR)
		local lens = box("Glow", "lens", x - 1.3, 13.8, z - 1.3, x + 1.3, 14.2, z + 1.3, rgb[2], GLOW)
		k.light(lens, rgb[1], 50, 2.6)
		Shared.shaft(k, lens, V.new(x, 13.8, z), V.new(x, 0, z), 2.6, 14, rgb[1], 0.88)
		puddle(best)
	end

	-- A few failing tubes: painted light only.
	local tubes = 0
	for index, bay in bays do
		if tubes >= 12 then
			break
		end
		if bay.flush or index % 7 ~= 3 or bay.wide < 9 then
			continue
		end
		tubes += 1
		local n = Layout.WAY[bay.face]
		local at = V.new(bay.x + n[1] * 1.5, 9.8, bay.z + n[2] * 1.5)
		local tube = k.mover(
			`tube {tubes}`,
			CF.new(at),
			{ { "flicker", Quiet = 4 + tubes % 5 } },
			{ phase = tubes * 1.7, range = 240 }
		)
		local half = 3
		if n[1] ~= 0 then
			box(
				tube,
				"tube",
				at.X - 0.2,
				at.Y,
				at.Z - half,
				at.X + 0.2,
				at.Y + 0.35,
				at.Z + half,
				{ 180, 214, 230 },
				GLOW
			)
			box(
				"Lamps",
				"tube back",
				bay.plane,
				at.Y + 0.35,
				at.Z - half - 0.3,
				at.X + n[1] * 0.4,
				at.Y + 0.7,
				at.Z + half + 0.3,
				Shared.TRIM,
				DECOR
			)
		else
			box(
				tube,
				"tube",
				at.X - half,
				at.Y,
				at.Z - 0.2,
				at.X + half,
				at.Y + 0.35,
				at.Z + 0.2,
				{ 180, 214, 230 },
				GLOW
			)
			box(
				"Lamps",
				"tube back",
				at.X - half - 0.3,
				at.Y + 0.35,
				bay.plane,
				at.X + half + 0.3,
				at.Y + 0.7,
				at.Z + n[2] * 0.4,
				Shared.TRIM,
				DECOR
			)
		end
	end
end
