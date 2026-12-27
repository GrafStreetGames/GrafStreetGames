--!strict
-- The promenade floor, one designed pattern: rings and radial bands round the plaza that run to the middle, a grid of
-- darker bands over the streets with 5.5 stud slabs between them, a dark border along every facade, metal drains,
-- thin light lines, grates lit from below and rings around the two upper objectives. Nothing starts or ends in open
-- floor: every line runs from a band, ring or wall to another.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

local UP, UNDER = Layout.UP, Layout.UNDER

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box, part, curve, CF = k.box, k.part, k.curve, k.CF
	local floorKind, rift, GRATE = Layout.floorKind, Layout.rift, Layout.GRATE

	-- Muted warm stone in three close tones, and a darker granite for bands and borders.
	local TONES: { [string]: Lib.Rgb } = {
		a = { 160, 150, 135 },
		b = { 144, 135, 122 },
		c = { 173, 163, 146 },
		edge = { 126, 119, 111 },
		seam = { 122, 115, 105 },
		ring = { 146, 122, 100 },
		court = { 164, 146, 122 },
		promenade = { 164, 154, 138 },
	}
	-- Where the streets' grid of bands lies: 2 studs in every 24, the same in both halves of the map.
	local PITCH, BAND, FIRST = 24, 2, 22
	local function seam(v: number): boolean
		return (math.abs(v) - FIRST) % PITCH < BAND
	end
	local function walled(x: number, z: number, m: number): boolean
		if Layout.hit(Layout.solidHigh, x, z, m) then
			return true
		end
		for _, t in Layout.towers do
			if Layout.inside(t.box, x, z, m) then
				return true
			end
		end
		return false
	end
	local function key(x: number, z: number): string?
		local kind = floorKind(x, z)
		if kind == "promenade" then
			return if Layout.radius(x, z) < 90 then "edge" else kind
		elseif kind ~= "paving" then
			return kind
		end
		local court = Layout.court(x, z)
		if court < 36 then
			return if court > 25 then "ring" else "court"
		end
		if walled(x, z, 6) then
			return "edge"
		end
		local d = Layout.radius(x, z)
		if d < 136 then
			return "a"
		elseif d < 171 then
			return "c"
		elseif d < 190 then
			return "b"
		end
		-- The avenues to the bases and to the two courts have one smooth lane.
		if (math.abs(x) < 14 and math.abs(z) < 366) or (math.abs(z) < 14 and math.abs(x) < 352) then
			return "b"
		end
		if seam(x) or seam(z) then
			return "seam"
		end
		return if ((math.abs(x) - FIRST) // PITCH + (math.abs(z) - FIRST) // PITCH) % 2 == 0 then "a" else "c"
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
			box("UpperFloor", kind, x0, UP - 1, z0, x1, UP, z1, TONES[kind], { material = "Concrete" })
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
	ring("ring", 95, 2.4, 0.2, { 112, 104, 96 }, 7.5)
	ring("ring", 106.5, 1.2, 0.22, Lib.INLAY, 6)
	ring("ring", 136, 3, 0.2, { 112, 104, 96 }, 7.5)
	ring("ring", 188, 4, 0.2, { 112, 104, 96 }, 6)

	local JOINT: Lib.Rgb = { 118, 110, 99 }
	local LINE: Lib.Rgb = { 150, 114, 70 } -- Neon set in the floor: dimmer than the lines on walls
	local DRAIN: Lib.Rgb = { 70, 72, 76 }
	-- A straight strip along a radius, in the stretches that have floor under them.
	local function ray(
		name: string,
		a: number,
		r0: number,
		r1: number,
		wide: number,
		top: number,
		rgb: Lib.Rgb
	)
		local q = rad(a)
		local function emit(from: number, to: number)
			if to - from > 4 then
				local mid = (from + to) / 2
				part(
					"Inlays",
					name,
					{ to - from, 0.24, wide },
					CF.new(mid * cos(q), UP - 0.12 + top, mid * sin(q)) * CF.Angles(0, -q, 0),
					rgb,
					Lib.DECOR
				)
			end
		end
		local start: number? = nil
		local r = r0
		while true do
			local x, z = r * cos(q), r * sin(q)
			local ok = solid(x, z) and not rift(x, z)
			if ok then
				start = start or r
			elseif start then
				emit(start, r - 1.5)
				start = nil
			end
			if r >= r1 then
				break
			end
			r = math.min(r + 1.5, r1)
		end
		if start then
			emit(start, r1)
		end
	end
	-- Radial bands that run to the middle, from the rim to the outer ring.
	for i = 0, 7 do
		local a = i * 45 + 22.5
		ray("radial band", a, 89, 190, 3.2, 0.147, Lib.PLINTH)
		ray("radial drain", a, 89, 190, 0.6, 0.17, DRAIN)
	end
	-- Slab joints round the plaza: they end on the rings.
	for i = 0, 71 do
		ray("joint", i * 5 + 0.7, 96, 106, 0.25, 0.05, JOINT)
		ray("joint", i * 5 + 3.2, 108, 135, 0.25, 0.05, JOINT)
	end
	for i = 0, 89 do
		ray("joint", i * 4 + 1.3, 137, 170, 0.25, 0.05, JOINT)
		ray("joint", i * 4 + 3.3, 173, 187, 0.25, 0.05, JOINT)
	end
	ring("joint ring", 122, 0.3, 0.07, JOINT, 5)
	ring("joint ring", 180, 0.3, 0.07, JOINT, 4)
	ring("drain", 110.5, 0.8, 0.18, DRAIN, 6)
	ring("drain", 191.5, 0.8, 0.18, DRAIN, 5)
	-- Thin lines of light set into the floor.
	for _, spec in { { 97.5, 7.5 }, { 139, 5 } } do
		curve(
			"Inlays",
			"light line",
			spec[1] - 0.18,
			spec[1] + 0.18,
			UP - 0.1,
			UP + 0.19,
			0,
			360,
			spec[2],
			LINE,
			Lib.GLOW,
			function(mid)
				local x, z = spec[1] * cos(rad(mid)), spec[1] * sin(rad(mid))
				return not solid(x, z) or rift(x, z)
			end
		)
	end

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
		while true do
			local mid = math.min(s + 2, to - 0.1)
			local ok = s < to - 0.01 and solid(if alongX then mid else at, if alongX then at else mid)
			if ok then
				start = start or s
			elseif start then
				if s - start > 4 then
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
			if s >= to - 0.01 then
				break
			end
			s = math.min(s + 4, to)
		end
	end
	-- Avenues that run out from the plaza: a border and a light line each side, closed by a dark band at the far end.
	for _, s in { -1, 1 } do
		for _, side in { -14, 14 } do
			local function run(alongX: boolean, far: number)
				local from, to = math.min(s * 191, s * far), math.max(s * 191, s * far)
				line("avenue edge", alongX, side, from, to, 1.3, 0.18, Lib.INLAY)
				line(
					"light line",
					alongX,
					side - math.sign(side) * 1.1,
					from,
					to,
					0.25,
					0.21,
					LINE,
					nil,
					Lib.GLOW
				)
			end
			run(false, 366)
			run(true, 352)
		end
		box(
			"Inlays",
			"end band",
			-18,
			UP - 0.1,
			math.min(s * 364, s * 368),
			18,
			UP + 0.235,
			math.max(s * 364, s * 368),
			Lib.PLINTH,
			Lib.DECOR
		)
		-- Cross joints of the lanes, from one border to the other.
		for n = 0, 28 do
			local v = 197.57 + n * 5.5
			line("joint", true, s * v, -13.37, 13.37, 0.25, 0.05, JOINT)
			if v < 348 then
				line("joint", false, s * v, -13.37, 13.37, 0.25, 0.065, JOINT)
			end
		end
	end
	-- Slab joints inside the squares of the grid, near where people fight: from band to band.
	local function fine(x: number, z: number): boolean
		return Layout.radius(x, z) < 262
			or Layout.court(x, z) < 90
			or math.abs(x) < 52
			or math.abs(z) < 52
			or math.abs(math.abs(x) - 250) < 24
	end
	for i = -18, 17 do
		for j = -20, 19 do
			local x0 = if i >= 0
				then FIRST + BAND + i * PITCH
				else -(FIRST + BAND + (-i - 1) * PITCH) - (PITCH - BAND)
			local z0 = if j >= 0
				then FIRST + BAND + j * PITCH
				else -(FIRST + BAND + (-j - 1) * PITCH) - (PITCH - BAND)
			local x1, z1 = x0 + PITCH - BAND, z0 + PITCH - BAND
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if not fine(mx, mz) or math.abs(mx) > 430 or math.abs(mz) > 470 then
				continue
			end
			local ok = true
			for _, p in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 }, { mx, mz } } do
				ok = ok and Layout.radius(p[1], p[2]) > 192 and Layout.court(p[1], p[2]) > 37
			end
			if not ok then
				continue
			end
			for n = 1, 3 do
				for m = 0, 1 do
					local alongX = m == 0
					local at = (if alongX then z0 else x0) + n * 5.5
					local from, to = if alongX then x0 else z0, if alongX then x1 else z1
					local px, pz = if alongX then mx else at, if alongX then at else mz
					if not walled(px, pz, 6) then
						line("joint", alongX, at, from + 0.04, to - 0.04, 0.25, 0.05 + m * 0.015, JOINT)
					end
				end
			end
		end
	end
	-- A metal drain where the dark border of each facade meets the paving.
	for _, b in Layout.blocks do
		if b.top <= UP then
			continue
		end
		for _, f in Lib.faces(k, b.box) do
			local x, z = f.point((f.from + f.to) / 2, 6.4)
			local ax, az = f.point(f.from + 3, 6.4)
			local cx, cz = f.point(f.to - 3, 6.4)
			if
				math.abs(f.at) < 436
				and f.to - f.from >= 16
				and solid(x, z)
				and solid(ax, az)
				and solid(cx, cz)
			then
				f.box(
					"Inlays",
					"drain",
					f.from + 0.2,
					f.to - 0.2,
					UP - 0.13,
					UP + 0.145,
					5.88,
					6.73,
					DRAIN,
					{ material = "Metal", solid = false, shadow = false }
				)
			end
		end
	end
	-- The courts of A and C: a painted compass inside the rings, in each court's own colours.
	for _, s in { -1, 1 } do
		local x = s * 384
		local outer: Lib.Rgb = if s < 0 then { 96, 126, 90 } else { 150, 92, 68 }
		local inner: Lib.Rgb = if s < 0 then { 164, 128, 74 } else { 62, 116, 122 }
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
		disc("court band", 28.4, 4.4, 0.035, outer)
		disc("court band", 20, 2, 0.06, inner)
		for i = 0, 7 do
			local q = rad(i * 45)
			local long = if i % 2 == 0 then 13 else 8
			local r = 17 + long / 2
			if solid(x + r * cos(q), r * sin(q)) then
				part(
					"Inlays",
					"compass point",
					{ long, 0.3, if i % 2 == 0 then 3.2 else 1.8 },
					CF.new(x + r * cos(q), UP - 0.06 + i * 0.004, r * sin(q)) * CF.Angles(0, -q, 0),
					if i % 2 == 0 then inner else Lib.INLAY,
					Lib.DECOR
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
		for n, spec in { { 23, 0.7, { 214, 170, 92 } }, { 32.5, 2.2, { 112, 104, 96 } } } do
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
