--!strict
-- The city beyond the map in three depths, paler and bluer the farther away: outlines with setbacks and crowns, window
-- bands, bridges between towers, traffic in the sky and birds. All lower than the four towers on the plaza.
local Kit = require("../../kit")
local Lib = require("./Lib")

type Rgb = Lib.Rgb

local BASE = -124

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box, CF = k.box, k.CF
	local plain = { solid = false, shadow = false }
	local outline = { solid = false, shadow = false, far = true }
	local TONES: { Rgb } =
		{ { 196, 192, 184 }, { 104, 122, 140 }, { 182, 150, 126 }, { 74, 84, 100 }, { 150, 166, 174 } }

	box(
		"Beyond",
		"lower city",
		-1300,
		BASE - 4,
		-1300,
		1300,
		BASE,
		1300,
		{ 92, 104, 122 },
		{ material = "SmoothPlastic", solid = false, shadow = false, far = true }
	)

	-- A point on a rounded square around the map, `out` studs from the middle.
	local function around(a: number, out: number): (number, number)
		local x, z = cos(rad(a)), sin(rad(a))
		local square = math.max(math.abs(x), math.abs(z))
		local d = out / (0.55 + 0.45 * square)
		return d * x, d * z * 1.05
	end

	-- The skyline stands in clusters, with a gap to the west for the low sun and the same gap turned half round.
	local GAP = 17 -- degrees each side of due west and due east
	local function gap(a: number): boolean
		return math.abs((a + 90) % 180 - 90) < GAP
	end
	-- How much taller than drawn: 1.3 to 1.6, by cluster.
	local function cluster(a: number): number
		return 1.3 + 0.3 * math.abs(sin(rad((a % 180) * 3)))
	end

	local function tower(
		x: number,
		z: number,
		w: number,
		top: number,
		haze: number,
		detail: number,
		seed: number,
		value: number?
	)
		-- The near row is dark against the pale rows behind it.
		local function toned(rgb: Rgb): Rgb
			local c, v = Lib.mix(rgb, Lib.HAZE, haze), value or 1
			return { c[1] * v, c[2] * v, c[3] * v }
		end
		local wall = toned(TONES[seed % #TONES + 1])
		local glass = toned({ 52, 76, 96 })
		local pale = toned({ 226, 222, 212 })
		local h = w / 2
		local step = top - (top - 30) * (0.12 + Lib.noise(seed) * 0.16)
		box("Beyond", "body", x - h, BASE, z - h, x + h, step, z + h, wall, outline)
		if detail < 1 then
			if seed % 3 == 0 then
				box("Beyond", "mast", x - 1.2, top, z - 1.2, x + 1.2, top + 38, z + 1.2, wall, plain)
			end
			box(
				"Beyond",
				"cap",
				x - h * 0.55,
				step,
				z - h * 0.55,
				x + h * 0.55,
				top,
				z + h * 0.55,
				wall,
				outline
			)
			return
		end
		local u = h * (0.55 + seed % 3 * 0.1)
		box("Beyond", "upper", x - u, step, z - u, x + u, top, z + u, wall, outline)
		-- Window fields: bands on every face at once.
		local gap = 22 + seed % 3 * 7
		local y = 14 + seed % 5 * 3
		local bands = 0
		while y < step - 12 and bands < detail * 2 - 1 + seed % 2 * detail do
			bands += 1
			box(
				"Beyond",
				"windows",
				x - h - 0.6,
				y,
				z - h - 0.6,
				x + h + 0.6,
				y + gap * 0.45,
				z + h + 0.6,
				glass,
				plain
			)
			y += gap
		end
		box("Beyond", "ledge", x - h - 2, step, z - h - 2, x + h + 2, step + 2.4, z + h + 2, pale, plain)
		if detail < 2 then
			return
		end
		box("Beyond", "ledge", x - u - 1.6, top, z - u - 1.6, x + u + 1.6, top + 2, z + u + 1.6, pale, plain)
		if seed % 3 == 0 then
			-- A warm strip of lit floors up one corner.
			box(
				"Beyond",
				"lit strip",
				x - h - 1.2,
				20.2,
				z - h - 1.2,
				x - h + 3,
				step - 8,
				z - h + 3,
				Lib.mix({ 244, 206, 140 }, Lib.HAZE, haze),
				plain
			)
		elseif seed % 3 == 1 then
			box("Beyond", "fin", x - 1.5, step, z - h - 1, x + 1.5, top + 14, z - u, pale, plain)
		else
			box(
				"Beyond",
				"crown",
				x - u * 0.5,
				top + 2,
				z - u * 0.5,
				x + u * 0.5,
				top + 11,
				z + u * 0.5,
				glass,
				plain
			)
		end
		if seed % 4 == 1 then
			box(
				"Beyond",
				"aerial",
				x - 0.8,
				top + 2,
				z - 0.8,
				x + 0.8,
				top + 34,
				z + 0.8,
				Lib.mix(Lib.STEEL, Lib.HAZE, haze),
				plain
			)
		end
	end

	-- Near row.
	for i = 0, 27 do
		local a = i * 360 / 28 + (i % 3) * 2.5
		local x, z = around(a, 610 + (i % 4) * 26)
		if not gap(a) then
			tower(x, z, 46 + (i * 17) % 40, 90 + (i * 53) % 130, 0.16, 2, i, 0.6)
		end
	end
	-- Middle row.
	for i = 0, 29 do
		local a = i * 12 + 6 + (i % 4) * 2
		local x, z = around(a, 790 + (i % 3) * 45)
		if not gap(a) then
			local top = math.min((130 + (i * 71) % 170) * cluster(a), 340)
			tower(x, z, 60 + (i * 23) % 46, top, 0.45, 1, i + 3)
		end
	end
	-- Far row: silhouettes.
	for i = 0, 29 do
		local a = i * 12 + 1.5
		local x, z = around(a, 1010 + (i % 3) * 70)
		if not gap(a) then
			local top = math.min((150 + (i * 97) % 210) * cluster(a), 400)
			tower(x, z, 80 + (i * 31) % 60, top, 0.72, 0, i + 1)
		end
	end
	-- Low blocks between the map and the first row, so that no bare ground shows.
	for i = 0, 27 do
		local x, z = around(i * 360 / 28 + 6, 532)
		local seed = i + 11
		local c = Lib.mix(TONES[seed % #TONES + 1], Lib.HAZE, 0.1)
		local wall = { c[1] * 0.6, c[2] * 0.6, c[3] * 0.6 }
		box("Beyond", "low block", x - 26, BASE, z - 26, x + 26, 16 + (seed * 29) % 46, z + 26, wall, plain)
	end

	-- Sky traffic on two lanes round the whole city, far above the fighting.
	for i = 0, 9 do
		local r = if i % 2 == 0 then 455 else 500
		local y = if i % 2 == 0 then 168 else 206
		local q = rad(i * 36 + i % 2 * 13)
		local group = k.mover(
			"sky car",
			CF.new(0, y, 0),
			{ { "spin", Seconds = (if i % 2 == 0 then 1 else -1) * (2 * math.pi * r / 34) } },
			{ range = 1400 }
		)
		local at = CF.new(r * cos(q), y, r * sin(q)) * CF.Angles(0, -q, 0)
		local function p(name, size, offset, rgb, o)
			k.part(group, name, size, at * offset, rgb, o)
		end
		p(
			"hull",
			{ 5, 2.6, 13 },
			CF.new(0, 0, 0),
			({ { 226, 222, 212 }, { 214, 130, 70 }, { 70, 110, 130 } })[i % 3 + 1],
			{ material = "Metal", solid = false, shadow = false }
		)
		p(
			"cabin",
			{ 3.6, 1.6, 5 },
			CF.new(0, 2, 0),
			{ 46, 58, 74 },
			{ material = "Glass", solid = false, shadow = false }
		)
		p("glow", { 3, 0.4, 9 }, CF.new(0, -1.55, 0), { 120, 180, 190 }, Lib.GLOW)
	end

	-- A few birds, circling high.
	for i = 0, 7 do
		local cx, cz = if i < 4 then -180 else 210, if i < 4 then 150 else -170
		local y = 150 + i * 4.5
		local r = 34 + i % 4 * 7
		local q = rad(i * 85)
		local group = k.mover(
			"bird",
			CF.new(cx, y, cz),
			{ { "spin", Seconds = 22 + i % 3 * 4 } },
			{ range = 600 }
		)
		local at = CF.new(cx + r * cos(q), y, cz + r * sin(q)) * CF.Angles(0, -q, 0)
		for _, s in { -1, 1 } do
			k.part(
				group,
				"wing",
				{ 1.5, 0.2, 0.6 },
				at * CF.new(s * 0.7, 0, 0) * CF.Angles(0, 0, s * 0.35),
				{ 244, 242, 236 },
				{ material = "SmoothPlastic", solid = false, shadow = false }
			)
		end
	end
end
