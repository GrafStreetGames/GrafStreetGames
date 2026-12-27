--!strict
-- The promenade floor: two stone tones in large fields, rings and fans that lead the eye to the middle, avenues with
-- drains, steel-framed grates lit from below, and rings around the two upper objectives.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

local UP, UNDER = Layout.UP, Layout.UNDER

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box, part, curve, CF = k.box, k.part, k.curve, k.CF
	local floorKind, rift, GRATE = Layout.floorKind, Layout.rift, Layout.GRATE

	-- Warm pale stone everywhere. Where people walk and fight it is laid in fields of long slabs, turned from field
	-- to field, in three close tones; farther out in broad bands.
	local TONES: { [string]: Lib.Rgb } = {
		walk = { 216, 205, 184 },
		a = { 198, 184, 161 },
		b = { 177, 162, 139 },
		c = { 213, 204, 185 },
		ring = { 176, 152, 124 },
		court = { 206, 184, 152 },
		promenade = { 210, 197, 174 },
	}
	local ORDER = { "a", "c", "a", "b" }
	local FIELD = 48
	local SHIFT = 4 -- so that no seam of the fields runs along the middle axes
	local function fine(x: number, z: number): boolean
		if Layout.radius(x, z) < 262 or Layout.court(x, z) < 70 then
			return true
		end
		-- The ways to A, C and the bases, and the two side streets.
		if math.abs(z) < 30 and math.abs(x) < 360 then
			return true
		end
		if math.abs(x) < 30 and math.abs(z) < 360 then
			return true
		end
		return math.abs(math.abs(x) - 250) < 16 and math.abs(z) < 340
	end
	local function turned(x: number, z: number): boolean
		return (math.floor((x - SHIFT) / FIELD) + math.floor((z - SHIFT) / FIELD)) % 2 == 0
	end
	local function key(x: number, z: number): string?
		local kind = floorKind(x, z)
		if kind ~= "paving" then
			return kind
		end
		local court = Layout.court(x, z)
		if court < 36 then
			return if court > 25 then "ring" else "court"
		end
		if Layout.hit(Layout.solidHigh, x, z, 9) then
			return "walk"
		end
		for _, t in Layout.towers do
			if Layout.inside(t.box, x, z, 9) then
				return "walk"
			end
		end
		if not fine(x, z) then
			return if math.floor((x - SHIFT) / 24) % 2 == 0 then "a" else "c"
		end
		local i, j = math.floor((x - SHIFT) / FIELD), math.floor((z - SHIFT) / FIELD)
		local across = if turned(x, z) then x - SHIFT - i * FIELD else z - SHIFT - j * FIELD
		return ORDER[(math.floor(across / 8) + i * 3 + j) % 4 + 1]
	end
	k.cells(2, Layout.X0, Layout.Z0, Layout.NX, Layout.NZ, key, function(kind, x0, z0, x1, z1)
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
				{ 150, 162, 172 },
				{ material = "Glass", clear = 0.4, shadow = false }
			)
			-- The small grates in the paving get a frame, bars and a warm strip below.
			if math.abs(x1 - x0 - 8) < 0.1 and z1 - z0 <= 26 then
				local d = { solid = false, shadow = false, material = "Metal" }
				box(
					"UpperFloor",
					"grate frame",
					x0 - 0.5,
					UP - 0.1,
					z0,
					x0 + 0.2,
					UP + 0.18,
					z1,
					Lib.STEEL,
					d
				)
				box(
					"UpperFloor",
					"grate frame",
					x1 - 0.2,
					UP - 0.1,
					z0,
					x1 + 0.5,
					UP + 0.18,
					z1,
					Lib.STEEL,
					d
				)
				for z = z0 + 5, z1 - 2, 9 do
					box(
						"UpperFloor",
						"grate bar",
						x0 + 0.2,
						UP - 0.05,
						z,
						x1 - 0.2,
						UP + 0.12,
						z + 0.5,
						Lib.STEEL,
						d
					)
				end
				box(
					"Glow",
					"grate light",
					x0 + 3.4,
					UP - 0.95,
					z0 + 0.6,
					x0 + 4.6,
					UP - 0.75,
					z1 - 0.6,
					Lib.WARM_LINE,
					Lib.GLOW
				)
			end
		else
			box("UpperFloor", kind, x0, UP - 1, z0, x1, UP, z1, TONES[kind], { material = "Limestone" })
		end
	end)

	local function solid(x: number, z: number): boolean
		local kind = floorKind(x, z)
		return kind ~= nil and kind ~= GRATE and not Layout.hit(Layout.solidHigh, x, z, 0)
	end
	-- A ring inlay, left out wherever there is no floor.
	local function ring(name: string, r: number, wide: number, top: number, rgb: Lib.Rgb, step: number)
		curve(
			"Inlays",
			name,
			r - wide / 2,
			r + wide / 2,
			UP - 0.1,
			UP + top,
			0,
			360,
			step,
			rgb,
			Lib.DECOR,
			function(mid)
				local a = rad(mid)
				for _, e in { -step / 2, 0, step / 2 } do
					local b = rad(mid + e)
					if not solid(r * cos(b), r * sin(b)) then
						return true
					end
				end
				return rift(r * cos(a), r * sin(a))
			end
		)
	end
	ring("ring", 88.5, 0.8, 0.22, Lib.PLINTH, 7.5)
	ring("ring", 95, 2.4, 0.2, Lib.PAVE_DARK, 7.5)
	ring("ring", 106.5, 1.2, 0.22, Lib.INLAY, 6)
	ring("ring", 136, 3, 0.2, Lib.PAVE_DARK, 7.5)
	ring("ring", 188, 4, 0.2, Lib.PAVE_DARK, 6)

	-- Spokes of the fan: thin dark stone rays between the rings.
	local function ray(a: number, r0: number, r1: number, wide: number, rgb: Lib.Rgb)
		local q = rad(a)
		for r = r0, r1, 3 do
			if not solid(r * cos(q), r * sin(q)) then
				return
			end
		end
		local mid = (r0 + r1) / 2
		part(
			"Inlays",
			"ray",
			{ r1 - r0, 0.24, wide },
			CF.new(mid * cos(q), UP + 0.02, mid * sin(q)) * CF.Angles(0, -q, 0),
			rgb,
			Lib.DECOR
		)
	end
	for i = 0, 23 do
		ray(i * 15 + 5, 89.5, 105.5, 0.7, Lib.PLINTH)
	end
	-- The outer plaza: long rays of a fan, alternately broad and fine, crossing two more rings.
	for i = 0, 47 do
		ray(
			i * 7.5 + 3.75,
			138.5,
			185.5,
			if i % 2 == 0 then 1.8 else 0.5,
			if i % 2 == 0 then Lib.PAVE_DARK else Lib.INLAY
		)
	end
	ring("ring", 153, 1.4, 0.21, Lib.INLAY, 7.5)
	ring("ring", 171, 5, 0.19, Lib.STONE_WARM, 7.5)

	-- A straight inlay along x or z, cut where the floor stops.
	local function line(
		name: string,
		alongX: boolean,
		at: number,
		from: number,
		to: number,
		wide: number,
		top: number,
		rgb: Lib.Rgb,
		deep: number?,
		look: Kit.Options?
	)
		local low = UP - (deep or 0.1 + top / 4)
		local start: number? = nil
		local s = from
		while s <= to + 0.01 do
			local ok = s < to and solid(if alongX then s + 2 else at, if alongX then at else s + 2)
			if ok then
				start = start or s
			elseif start then
				if s - start > 6 then
					if alongX then
						box(
							"Inlays",
							name,
							start,
							low,
							at - wide / 2,
							s,
							UP + top,
							at + wide / 2,
							rgb,
							look or Lib.DECOR
						)
					else
						box(
							"Inlays",
							name,
							at - wide / 2,
							low,
							start,
							at + wide / 2,
							UP + top,
							s,
							rgb,
							look or Lib.DECOR
						)
					end
				end
				start = nil
			end
			s += 4
		end
	end
	-- Avenues that run out from the plaza, with a tactile line in the middle and crossings.
	for _, s in { -1, 1 } do
		for _, side in { -14, 14 } do
			line(
				"avenue edge",
				false,
				side,
				math.min(s * 192, s * 366),
				math.max(s * 192, s * 366),
				1.26,
				0.16,
				Lib.INLAY
			)
			line(
				"avenue edge",
				true,
				side,
				math.min(s * 194, s * 370),
				math.max(s * 194, s * 370),
				1.26,
				0.16,
				Lib.INLAY
			)
		end
		line(
			"guide line",
			false,
			0,
			math.min(s * 196, s * 364),
			math.max(s * 196, s * 364),
			0.6,
			0.18,
			{ 214, 170, 92 }
		)
		line(
			"guide line",
			true,
			0,
			math.min(s * 196, s * 370),
			math.max(s * 196, s * 370),
			0.6,
			0.18,
			{ 214, 170, 92 }
		)
		for i = -5, 5 do
			box(
				"Inlays",
				"crossing",
				i * 2.4 - 0.6,
				UP - 0.1,
				math.min(s * 222, s * 232),
				i * 2.4 + 0.6,
				UP + 0.14,
				math.max(s * 222, s * 232),
				Lib.EDGE,
				Lib.DECOR
			)
		end
		-- Bands across the long walks to the bases.
		for _, z in { 262, 312, 356 } do
			line("band", true, s * z, -62, 62, 2.4, 0.06, Lib.PAVE_DARK)
		end
		-- The forecourt of a base points at the middle.
		for n = 0, 2 do
			for _, q in { -1, 1 } do
				part(
					"Inlays",
					"chevron",
					{ 14, 0.24, 1.6 },
					CF.new(q * 54 - 5.6, UP + 0.04, s * (340 + n * 8)) * CF.Angles(0, -s * 0.6, 0),
					Lib.INLAY,
					Lib.DECOR
				)
				part(
					"Inlays",
					"chevron",
					{ 14, 0.24, 1.6 },
					CF.new(q * 54 + 5.6, UP + 0.055, s * (340 + n * 8)) * CF.Angles(0, s * 0.6, 0),
					Lib.INLAY,
					Lib.DECOR
				)
			end
		end
	end

	-- Thin joints of a slightly darker stone across the slabs of each field: 6 by 16.
	local JOINT: Lib.Rgb = { 138, 124, 104 }
	for i = math.floor(Layout.X0 / FIELD), math.floor(-Layout.X0 / FIELD) do
		for j = math.floor(Layout.Z0 / FIELD), math.floor(-Layout.Z0 / FIELD) do
			local x0, z0 = i * FIELD + SHIFT, j * FIELD + SHIFT
			if not fine(x0 + FIELD / 2, z0 + FIELD / 2) then
				continue
			end
			local alongX = turned(x0 + 1, z0 + 1)
			for n = 0, 2 do
				local at = (if alongX then z0 else x0) + n * 16 + 0.21
				local from = if alongX then x0 else z0
				line("joint", alongX, at, from + 0.13, from + FIELD + 0.13, 0.3, 0.045, JOINT, 0.31)
			end
		end
	end
	-- A darker course of granite along the buildings, and a bronze strip that closes it.
	for _, b in Layout.blocks do
		if b.top <= UP then
			continue
		end
		for _, f in Lib.faces(k, b.box) do
			local x, z = f.point((f.from + f.to) / 2, 1.5)
			if math.abs(f.at) > 436 or f.to - f.from < 12 or not solid(x, z) then
				continue
			end
			f.box(
				"Inlays",
				"edge course",
				f.from + 0.31,
				f.to - 0.31,
				UP - 0.17,
				UP + 0.1,
				0.05,
				2.6,
				{ 170, 154, 130 },
				{ material = "Limestone", solid = false, shadow = false }
			)
			f.box(
				"Inlays",
				"edge strip",
				f.from + 0.54,
				f.to - 0.54,
				UP - 0.22,
				UP + 0.245,
				2.6,
				3.07,
				Lib.INLAY,
				{ material = "Metal", solid = false, shadow = false }
			)
		end
	end
	-- The courts of A and C: a painted compass inside the rings, and long planted strips on the way in.
	for _, s in { -1, 1 } do
		local x = s * 384
		local function disc(name: string, r: number, wide: number, top: number, rgb: Lib.Rgb)
			for i = 0, 23 do
				local q = rad(i * 15 + 7.5)
				local px, pz = x + r * cos(q), r * sin(q)
				if solid(px, pz) then
					part(
						"Inlays",
						name,
						{ wide, 0.3, 2 * (r + wide / 2) * math.tan(rad(7.5)) },
						CF.new(px, UP - 0.15 + top + i % 2 * 0.012, pz) * CF.Angles(0, -q, 0),
						rgb,
						Lib.DECOR
					)
				end
			end
		end
		disc("court band", 28.4, 4.4, 0.035, { 178, 104, 76 })
		disc("court band", 17.5, 2, 0.06, { 74, 134, 130 })
		for i = 0, 7 do
			local q = rad(i * 45)
			local long = if i % 2 == 0 then 13 else 8
			local r = 12 + long / 2
			if solid(x + r * cos(q), r * sin(q)) then
				part(
					"Inlays",
					"compass point",
					{ long, 0.3, if i % 2 == 0 then 3.2 else 1.8 },
					CF.new(x + r * cos(q), UP - 0.06 + i * 0.004, r * sin(q)) * CF.Angles(0, -q, 0),
					if i % 2 == 0 then { 190, 140, 70 } else { 142, 124, 100 },
					Lib.DECOR
				)
			end
		end
		for _, z in { -46, -24, 24, 46 } do
			local from, to = math.min(s * 338, s * 362), math.max(s * 338, s * 362)
			line(
				"planted strip",
				true,
				z,
				from,
				to,
				3.6,
				0.07,
				Lib.LEAF3,
				0.14,
				{ material = "Grass", solid = false, shadow = false }
			)
			line("planted kerb", true, z - 2.05, from, to, 0.5, 0.12, Lib.INLAY, 0.11)
			line("planted kerb", true, z + 2.05, from, to, 0.5, 0.12, Lib.INLAY, 0.11)
		end
	end
	-- The ways to A and C: two warm bands and arrows that point to the court.
	for _, s in { -1, 1 } do
		for _, side in { -7.5, 7.5 } do
			line(
				"way band",
				true,
				side,
				math.min(s * 196, s * 348),
				math.max(s * 196, s * 348),
				2.2,
				0.21,
				{ 214, 170, 92 }
			)
		end
		for n = 0, 6 do
			local x = s * (204 + n * 22)
			if solid(x, 0) then
				for _, q in { -1, 1 } do
					part(
						"Inlays",
						"way arrow",
						{ 7, 0.24, 1.4 },
						CF.new(x, UP + 0.13 + (q + 1) * 0.012, q * 2.4) * CF.Angles(0, s * q * 0.75, 0),
						{ 228, 188, 108 },
						Lib.DECOR
					)
				end
			end
		end
	end

	-- A planted edge marks where the pavement ends: grass set flush into the floor, with a drain beside it.
	for _, b in Layout.blocks do
		if b.top <= UP then
			continue
		end
		for _, f in Lib.faces(k, b.box) do
			if math.abs(f.at) > 330 or f.to - f.from < 24 then
				continue
			end
			local x, z = f.point((f.from + f.to) / 2, 9.4)
			local ax, az = f.point(f.from + 3, 9.4)
			local cx, cz = f.point(f.to - 3, 9.4)
			if solid(x, z) and solid(ax, az) and solid(cx, cz) then
				f.box(
					"Inlays",
					"drain",
					f.from + 2.57,
					f.to - 2.57,
					UP - 0.1,
					UP + 0.08,
					9.9,
					10.4,
					Lib.PLINTH,
					Lib.DECOR
				)
				f.box(
					"Inlays",
					"planted edge",
					f.from + 3.4,
					f.to - 3.4,
					UP - 0.12,
					UP + 0.13,
					8.4,
					9.6,
					Lib.LEAF3,
					{ material = "Grass", solid = false, shadow = false }
				)
			end
		end
	end

	-- Ribs across the glass of the rift.
	for i = 0, 119 do
		local a = i * 3 + 1.5
		local q = rad(a)
		if rift(155 * cos(q), 155 * sin(q)) and rift(175 * cos(q), 175 * sin(q)) then
			part(
				"Edges",
				"rift rib",
				{ 24.6, 0.3, 0.6 },
				CF.new(165 * cos(q), UP + 0.01, 165 * sin(q)) * CF.Angles(0, -q, 0),
				Lib.STEEL,
				{ material = "Metal", solid = false, shadow = false }
			)
		end
	end

	-- The rim of the great opening and the edges of the rift.
	curve("Edges", "rim", Layout.R_RIM - 1, Layout.R_RIM + 3, UNDER - 0.4, UP + 0.6, 0, 360, 5, Lib.EDGE)
	curve(
		"Glow",
		"rim light",
		Layout.R_RIM - 1.3,
		Layout.R_RIM - 0.8,
		UP - 0.9,
		UP - 0.5,
		0,
		360,
		5,
		Lib.WARM_LINE,
		Lib.GLOW
	)
	for _, d in { 150, 177 } do
		curve("Edges", "rift edge", d, d + 3, UP - 1.4, UP + 0.5, 0, 360, 3, Lib.EDGE, nil, function(mid)
			return not rift(165 * cos(rad(mid)), 165 * sin(rad(mid)))
		end)
	end
	for _, a in { 34, 146, 214, 326 } do
		part(
			"Edges",
			"rift edge",
			{ 30, 2, 3 },
			CF.new(165 * cos(rad(a)), UP - 0.38, 165 * sin(rad(a))) * CF.Angles(0, -rad(a), 0),
			Lib.EDGE,
			{}
		)
	end

	-- Objectives A and C: rings in the floor that close in on the opening.
	for _, s in { -1, 1 } do
		local x = s * 384
		for n, spec in { { 23, 0.7, { 214, 170, 92 } }, { 32.5, 2.2, Lib.PAVE_DARK } } do
			local r, wide = spec[1] :: number, spec[2] :: number
			for i = 0, 23 do
				local q = rad(i * 15 + 7.5)
				local px, pz = x + r * cos(q), r * sin(q)
				if solid(px, pz) then
					part(
						"Inlays",
						"objective ring",
						{ wide, 0.3, 2 * r * math.tan(rad(7.5)) + 0.1 },
						CF.new(px, UP + 0.06 + n * 0.01 + i % 2 * 0.012, pz) * CF.Angles(0, -q, 0),
						spec[3] :: Lib.Rgb,
						Lib.DECOR
					)
				end
			end
		end
		for i = 0, 7 do
			local q = rad(i * 45 + 22.5)
			if solid(x + 27 * cos(q), 27 * sin(q)) then
				part(
					"Inlays",
					"objective ray",
					{ 8, 0.28, 1 },
					CF.new(x + 27 * cos(q), UP + 0.02, 27 * sin(q)) * CF.Angles(0, -q, 0),
					{ 214, 170, 92 },
					Lib.DECOR
				)
			end
		end
	end
end
