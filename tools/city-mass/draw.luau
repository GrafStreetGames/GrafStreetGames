--!strict
-- SKETCH ONLY. What the block models of tools/city-mass draw with: boxes, five simple kinds of facade, and hollow
-- fighting halls. Few big parts with large steps; nothing here is finished art.
local roblox = require("@lune/roblox")

export type Rgb = { number }
export type Rect = { number } -- x0, z0, x1, z1
export type Options = { solid: boolean?, clear: number?, glow: boolean?, fill: number?, wedge: boolean? } -- fill: lit by a lamp in its room, for the offline picture
export type Tone = { wall: Rgb, deep: Rgb, trim: Rgb }
export type Mass = { rect: Rect, y0: number, y1: number, style: string, tone: string, legs: boolean? }
export type Hall = {
	rect: Rect,
	floors: { number }, -- heights of the floors, the lowest first
	top: number, -- underside of the roof
	atrium: Rect?, -- open from the lowest floor to the roof
	bridges: { number }?, -- heights of the bridges across the atrium
	doors: { number }?, -- middles (along each side) of the ways in on the lowest floor
	tone: string?,
	open: boolean?, -- no roof
	pad: number?, -- with d.flush: which long side (1 low z, 2 high z) carries a portal pad
	lobby: boolean?, -- the atrium runs through to the front (the low z side): an entrance hall as high as the building
	ramps: boolean?, -- two stairs inside the atrium, up to the first gallery
}

local Draw = {}

-- What gives way: rust-red walls break, dark steel is reinforced, glass is weak. The frame of a hall never falls.
local WEAK: Rgb, STEEL: Rgb = { 150, 88, 66 }, { 54, 60, 72 }

local V, CF, C = roblox.Vector3, roblox.CFrame, roblox.Color3
Draw.TONES = {
	slate = { wall = { 58, 62, 72 }, deep = { 26, 30, 38 }, trim = { 84, 88, 98 } },
	coal = { wall = { 44, 46, 54 }, deep = { 20, 22, 28 }, trim = { 66, 68, 78 } },
	sand = { wall = { 204, 168, 112 }, deep = { 46, 44, 46 }, trim = { 226, 200, 150 } },
	pale = { wall = { 178, 174, 164 }, deep = { 50, 56, 66 }, trim = { 206, 202, 192 } },
	rust = { wall = { 138, 82, 58 }, deep = { 38, 34, 38 }, trim = { 168, 108, 78 } },
	teal = { wall = { 82, 104, 112 }, deep = { 30, 42, 52 }, trim = { 116, 138, 144 } },
} :: { [string]: Tone }
local LIT: Rgb, PORTAL: Rgb, FLOOR: Rgb = { 150, 116, 78 }, { 235, 92, 186 }, { 150, 146, 138 }

function Draw.new(model: any)
	-- `frame`: where the piece being drawn stands. Everything is drawn in its own straight space and turned as a whole.
	local d = {
		count = 0,
		rooms = 0,
		flush = false,
		fill = {} :: { [any]: number },
		frame = CF.new(0, 0, 0) :: any,
	}

	local function part(name: string, size: any, at: any, rgb: Rgb, o: Options?)
		local p = roblox.Instance.new(if o and o.wedge then "WedgePart" else "Part") :: any
		p.Name, p.Size, p.CFrame, p.Anchored = name, size, d.frame * at, true
		p.Color = C.fromRGB(rgb[1], rgb[2], rgb[3])
		local opt = o or {} :: Options
		p.CanCollide = opt.solid ~= false
		p.Transparency = opt.clear or 0
		p.Material =
			roblox.Enum.Material[if opt.glow then "Neon" elseif opt.clear then "Glass" else "SmoothPlastic"]
		p.Parent = model
		d.fill[p] = opt.fill
		d.count += 1
	end
	d.part = part

	local function box(name, x0, y0, z0, x1, y1, z1, rgb: Rgb, o: Options?)
		if x1 - x0 < 0.05 or y1 - y0 < 0.05 or z1 - z0 < 0.05 then
			return
		end
		part(
			name,
			V.new(x1 - x0, y1 - y0, z1 - z0),
			CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			rgb,
			o
		)
	end
	d.box = box

	-- Upright pieces at even steps along the four sides of a rectangle.
	local function around(name, r: Rect, y0, y1, step, wide, depth, rgb)
		for _, axis in { 1, 2 } do
			local a0, a1 = r[axis], r[axis + 2]
			local n = math.max(1, math.floor((a1 - a0 - wide) / step + 0.5))
			for i = 0, n do
				local a = a0 + (a1 - a0 - wide) * i / n
				for side = 1, 2 do
					local face = if axis == 1
						then (if side == 1 then r[2] else r[4])
						else (if side == 1 then r[1] else r[3])
					local f0, f1 =
						if side == 1 then face else face - depth, if side == 1 then face + depth else face
					if axis == 1 then
						box(name, a, y0, f0, a + wide, y1, f1, rgb)
					elseif i > 0 and i < n then
						box(name, f0, y0, a, f1, y1, a + wide, rgb)
					end
				end
			end
		end
	end

	-- A closed floor near the plaza: a real space 3.5 deep behind clear glass, with a lamp under its ceiling. `f` is
	-- the wall it stands before, `out` the way out of that wall.
	local function room(
		axis: number,
		a: number,
		wide: number,
		y: number,
		f: number,
		out: number,
		seed: number
	)
		local function put(name, u0, u1, y0, y1, d0, d1, rgb: Rgb, o: Options?)
			local n0, n1 = math.min(f + out * d0, f + out * d1), math.max(f + out * d0, f + out * d1)
			if axis == 1 then
				box(name, u0, y0, n0, u1, y1, n1, rgb, o)
			else
				box(name, n0, y0, u0, n1, y1, u1, rgb, o)
			end
		end
		local back: Rgb = ({ { 176, 150, 122 }, { 150, 156, 160 }, { 166, 128, 100 } })[seed % 3 + 1]
		local lit: Options = { solid = false, fill = 0.6 + (seed % 4) * 0.12 }
		put("room back", a, a + wide, y, y + 9, 0, 0.4, back, lit)
		put("room floor", a, a + wide, y - 0.6, y, 0, 3.6, { 120, 112, 104 }, lit)
		put("room ceiling", a, a + wide, y + 9, y + 9.6, 0, 3.6, { 170, 164, 154 }, lit)
		local at = a + wide * (0.2 + seed % 3 * 0.2)
		put("room shape", at, at + wide * 0.25, y, y + 3 + seed % 4, 0.4, 2, { 96, 84, 76 }, lit)
		put(
			"room lamp",
			a + wide * 0.35,
			a + wide * 0.65,
			y + 8.6,
			y + 9,
			1.4,
			2.2,
			{ 255, 226, 180 },
			{ solid = false, glow = true }
		)
		put("room glass", a, a + wide, y, y + 9, 3.4, 3.6, { 150, 176, 186 }, { clear = 0.88 })
		d.rooms += 1
	end

	-- Dim small panes on all four sides of the recessed wall: far away only. Near the plaza real shallow rooms.
	local function windows(r: Rect, y0, y1, seed: number, share: number, long: boolean?)
		local rows = math.floor((y1 - y0 - 8) / 14)
		for row = 0, rows - 1 do
			for side = 0, 3 do
				local q = math.sin(seed * 12.9 + row * 78.2 + side * 37.7) * 43758.5
				q -= math.floor(q)
				if q > share then
					continue
				end
				local axis = side % 2 + 1
				if long and axis == 2 then
					continue
				end
				local long = r[axis + 2] - r[axis]
				local wide = math.min(long * 0.3, 5 + q / share * 9)
				local a = r[axis] + 5 + (long - wide - 10) * ((q * 7.3) % 1)
				local y = y0 + 6 + row * 14
				local mid = (d.frame * CF.new((r[1] + r[3]) / 2, 0, (r[2] + r[4]) / 2)).Position
				local mx, mz = mid.X, mid.Z
				if math.sqrt(mx * mx + mz * mz) < 270 and y < 260 then
					if q < share * 0.42 and long > 18 then
						local first = side < 2
						local f = if axis == 1
							then (if first then r[2] else r[4])
							else (if first then r[1] else r[3])
						local u = math.min(a, r[axis + 2] - 19)
						room(axis, u, 14, y - 2, f, if first then -1 else 1, seed + row * 3 + side)
					end
					continue
				end
				local rgb = { LIT[1] * (0.6 + q * 0.5), LIT[2] * (0.58 + q * 0.5), LIT[3] * (0.55 + q * 0.5) }
				if axis == 1 then
					local z = if side < 2 then r[2] - 0.2 else r[4]
					box("window", a, y, z, a + wide, y + 3, z + 0.2, rgb, { solid = false, glow = true })
				else
					local x = if side < 2 then r[1] - 0.2 else r[3]
					box("window", x, y, a, x + 0.2, y + 3, a + wide, rgb, { solid = false, glow = true })
				end
			end
		end
	end

	d.windows = windows
	local function shrink(r: Rect, by: number): Rect
		return { r[1] + by, r[2] + by, r[3] - by, r[4] - by }
	end

	-- One mass. slab: dark with deep upright grooves. band: thick floors, deep dark strips between them. step: pale
	-- giant that steps back three times. frame: a coarse frame with a recessed body. far: a bare block.
	function d.mass(m: Mass, seed: number)
		local t = Draw.TONES[m.tone]
		local r, y0, y1 = m.rect, m.y0, m.y1
		if m.legs then
			-- The street runs on underneath: four thick legs and a dark underside.
			for _, x in { r[1] + 4, r[3] - 12 } do
				for _, z in { r[2] + 4, r[4] - 12 } do
					box("leg", x, 28, z, x + 8, y0, z + 8, t.trim)
				end
			end
		end
		if m.style == "far" then
			box("block", r[1], y0, r[2], r[3], y1, r[4], t.wall, { solid = false })
			windows(r, math.max(y0, 40), y1, seed, 0.12)
		elseif m.style == "slab" then
			local core = shrink(r, 6)
			box("core", core[1], y0 + 4, core[2], core[3], y1 - 6, core[4], t.deep)
			around("fin", r, y0 + 8, y1, 22, 13, 9, t.wall)
			box("foot", r[1] - 1, y0, r[2] - 1, r[3] + 1, y0 + 12, r[4] + 1, t.trim)
			local crown = shrink(r, 14)
			box("crown", crown[1], y1 - 6, crown[2], crown[3], y1 + 16, crown[4], t.wall)
			windows(core, y0 + 12, y1 - 14, seed, 0.75)
		elseif m.style == "band" then
			local core = shrink(r, 5)
			box("core", core[1], y0 + 2, core[2], core[3], y1, core[4], t.deep)
			local y = y0
			while y < y1 - 6 do
				box("band", r[1], y, r[2], r[3], y + 8, r[4], t.wall)
				y += 14
			end
			-- One dark upright cut on the two long sides, and a solid corner pier.
			local x, z = (r[1] * 2 + r[3]) / 3, (r[2] + r[4] * 2) / 3
			box("cut", x, y0 + 20, r[2] - 2, x + 16, y1 + 12, r[4] + 2, t.deep)
			box("cut", r[1] - 2, y0 + 20, z - 16, r[3] + 2, y1 + 12, z, t.deep)
			windows(core, y0 + 4, y1, seed, 0.9)
		elseif m.style == "step" then
			local from, steps = y0, { 0.5, 0.8, 1 }
			for i, s in steps do
				local to = y0 + (y1 - y0) * s
				local s1 = shrink(r, (i - 1) * 9)
				local core = shrink(s1, 6)
				box("core", core[1], from, core[2], core[3], to - 4, core[4], t.deep)
				around("pier", s1, from, to - 10, 34, 20, 8, t.wall)
				box("ledge", s1[1], to - 14, s1[2], s1[3], to, s1[4], t.trim)
				if i == 1 then
					box("belt", s1[1], from, s1[2], s1[3], from + 14, s1[4], t.wall)
					local mid = from + (to - from) * 0.55
					box("belt", s1[1], mid, s1[2], s1[3], mid + 12, s1[4], t.wall)
				end
				windows(core, from + 10, to - 14, seed + i, 0.8)
				from = to
			end
		else
			local core = shrink(r, 7)
			box("core", core[1], y0 + 2, core[2], core[3], y1 - 2, core[4], t.deep)
			around("post", r, y0, y1, 40, 9, 8, t.wall)
			local y = y0
			while y < y1 - 4 do
				box("beam", r[1] + 1, y, r[2] + 1, r[3] - 1, y + 8, r[4] - 1, t.trim)
				y += 42
			end
			box("roof", r[1] + 1, y1 - 8, r[2] + 1, r[3] - 1, y1 - 0.5, r[4] - 1, t.trim)
			windows(core, y0 + 8, y1 - 8, seed, 0.9)
		end
	end

	-- A bridge or a road deck between two points along one axis, with solid sides 3.5 high.
	function d.deck(x0, z0, x1, z1, y, rgb: Rgb?, thick: number?)
		local c = rgb or { 92, 96, 104 }
		box("deck", x0, y - (thick or 4), z0, x1, y, z1, c)
		if x1 - x0 > z1 - z0 then
			box("parapet", x0, y, z0, x1, y + 3.5, z0 + 1.2, { 150, 148, 142 })
			box("parapet", x0, y, z1 - 1.2, x1, y + 3.5, z1, { 150, 148, 142 })
		else
			box("parapet", x0, y, z0, x0 + 1.2, y + 3.5, z1, { 150, 148, 142 })
			box("parapet", x1 - 1.2, y, z0, x1, y + 3.5, z1, { 150, 148, 142 })
		end
	end

	-- A slope between two heights. `way`: which way it climbs, "+x", "-x", "+z" or "-z".
	function d.ramp(x0, z0, x1, z1, y0, y1, way: string)
		local alongX = way:sub(2) == "x"
		local run = if alongX then x1 - x0 else z1 - z0
		local rise, long = y1 - y0, math.sqrt(run * run + (y1 - y0) ^ 2)
		local tilt = math.atan2(rise, run) * (if way:sub(1, 1) == "+" then 1 else -1)
		local mid = CF.new((x0 + x1) / 2, (y0 + y1) / 2 - 0.8, (z0 + z1) / 2)
		if alongX then
			part("stair", V.new(long, 1.6, z1 - z0), mid * CF.Angles(0, 0, tilt), { 196, 188, 172 })
		else
			part("stair", V.new(x1 - x0, 1.6, long), mid * CF.Angles(-tilt, 0, 0), { 196, 188, 172 })
		end
	end

	-- A place for a portal on a wall: a pale panel, 14 wide and 12.5 high, in a dark frame.
	function d.portalPlace(x, y, z, face: string)
		local alongX = face:sub(2) == "z"
		local s = if face:sub(1, 1) == "+" then 1 else -1
		local function put(name, half, y0, y1, d0, d1, rgb)
			local a, b = math.min(s * d0, s * d1), math.max(s * d0, s * d1)
			if alongX then
				box(name, x - half, y0, z + a, x + half, y1, z + b, rgb)
			else
				box(name, x + a, y0, z - half, x + b, y1, z + half, rgb)
			end
		end
		put("portal frame", 9, y, y + 15, 0, 1, { 40, 42, 48 })
		put("portal place", 7, y + 0.5, y + 13, 1, 1.4, PORTAL)
	end

	-- A player for scale, 5 studs tall.
	function d.player(x, y, z, team: number)
		local rgb = if team == 1 then { 86, 168, 255 } else { 255, 138, 72 }
		box(
			"dummy",
			x - 0.9,
			y,
			z - 0.6,
			x + 0.9,
			y + 2.2,
			z + 0.6,
			{ rgb[1] * 0.5, rgb[2] * 0.5, rgb[3] * 0.5 },
			{ solid = false }
		)
		box("dummy", x - 1.1, y + 2.2, z - 0.7, x + 1.1, y + 4, z + 0.7, rgb, { solid = false })
		box(
			"dummy",
			x - 0.55,
			y + 4,
			z - 0.55,
			x + 0.55,
			y + 5.1,
			z + 0.55,
			{ 230, 214, 196 },
			{ solid = false }
		)
	end

	-- The painted ring of a point.
	function d.point(x, y, z, radius: number)
		for i = 0, 23 do
			local a = i * math.pi / 12
			part(
				"point ring",
				V.new(radius * 0.2, 0.2, 1.6),
				CF.new(x, y + 0.12, z) * CF.Angles(0, -a, 0) * CF.new(0, 0, radius),
				{ 240, 236, 220 },
				{ solid = false }
			)
		end
	end

	-- A hollow building to fight in: floors with an open atrium, a frame facade with open bays, two stairs, a lift
	-- shaft in each of two opposite corners, bridges over the atrium and portal places on closed walls.
	function d.hall(h: Hall)
		local t = Draw.TONES[h.tone or "pale"]
		local r, a = h.rect, h.atrium
		local low = h.floors[1]
		local e: Rect = { r[1] + 0.8, r[2] + 0.8, r[3] - 0.8, r[4] - 0.8 }
		for i, y in h.floors do
			local rgb = if i == 1 then { 132, 130, 126 } else FLOOR
			if i == 1 or not a then
				box("floor", e[1], y - 2, e[2], e[3], y, e[4], rgb)
			else
				if h.lobby then
					box("floor", e[1], y - 2, e[2], a[1], y, a[2], rgb)
					box("floor", a[3], y - 2, e[2], e[3], y, a[2], rgb)
				else
					box("floor", e[1], y - 2, e[2], e[3], y, a[2], rgb)
				end
				box("floor", e[1], y - 2, a[4], e[3], y, e[4], rgb)
				box("floor", e[1], y - 2, a[2], a[1], y, a[4], rgb)
				box("floor", a[3], y - 2, a[2], e[3], y, a[4], rgb)
				-- A solid parapet round the hole, with two gaps to jump through.
				for _, z in if h.lobby then { a[4] } else { a[2] - 1, a[4] } do
					box("parapet", a[1], y, z, (a[1] + a[3]) / 2 - 10, y + 3.4, z + 1, t.trim)
					box("parapet", (a[1] + a[3]) / 2 + 10, y, z, a[3], y + 3.4, z + 1, t.trim)
				end
				for side, x in { a[1] - 1, a[3] } do
					local mid = (a[2] + a[4]) / 2
					if h.ramps then
						mid = if side == 1 then a[2] + 14 else a[4] - 14
					end
					box("parapet", x, y, a[2], x + 1, y + 3.4, mid - 10, t.trim)
					box("parapet", x, y, mid + 10, x + 1, y + 3.4, a[4], t.trim)
				end
			end
		end
		if not h.open then
			box("hall roof", r[1], h.top, r[2], r[3], h.top + 3, r[4], t.wall)
		end
		-- Columns at the atrium's corners and along its long sides, from floor to roof.
		if a then
			local alongX = a[3] - a[1] > a[4] - a[2]
			for i = 0, 3 do
				for side = 0, 1 do
					local x = if alongX
						then a[1] - 6 + (a[3] - a[1] + 6) * i / 3
						else (if side == 0 then a[1] - 6 else a[3])
					local z = if alongX
						then (if side == 0 then a[2] - 6 else a[4])
						else a[2] - 6 + (a[4] - a[2] + 6) * i / 3
					box("column", x, low, z, x + 6, h.top, z + 6, t.wall)
				end
			end
			for i, y in h.bridges or {} do
				if alongX then
					local x = a[1] + (a[3] - a[1]) * (if i % 2 == 1 then 0.32 else 0.68)
					d.deck(x - 6, a[2], x + 6, a[4], y, FLOOR, 2)
				else
					local z = a[2] + (a[4] - a[2]) * (if i % 2 == 1 then 0.32 else 0.68)
					d.deck(a[1], z - 6, a[3], z + 6, y, FLOOR, 2)
				end
			end
		end
		-- The facade: piers every 24 or so, a deep beam at every floor; every third bay is a closed wall.
		local levels = table.clone(h.floors)
		table.insert(levels, h.top)
		for axis = 1, 2 do
			local a0, a1 = r[axis], r[axis + 2]
			local n = math.max(2, math.floor((a1 - a0) / 26 + 0.5))
			local wide = (a1 - a0) / n
			for side = 1, 2 do
				local face = if side == 1 then r[3 - axis] else r[5 - axis]
				local f0, f1 = if side == 1 then face else face - 3, if side == 1 then face + 3 else face
				local function put(name, u0, u1, y0, y1, d0, d1, rgb, o)
					if axis == 1 then
						box(name, u0, y0, d0, u1, y1, d1, rgb, o)
					else
						box(name, d0, y0, u0, d1, y1, u1, rgb, o)
					end
				end
				for i = 0, n do
					local u = math.clamp(a0 + i * wide, a0 + 2.5, a1 - 2.5)
					put(
						"pier",
						u - 2.5,
						u + 2.5,
						low,
						h.top,
						if side == 1 then f0 - (if d.flush then 0 else 2) else f0,
						if side == 1 then f1 else f1 + (if d.flush then 0 else 2),
						t.wall
					)
				end
				for f = 2, #levels do
					local y = levels[f]
					local y0 = levels[f - 1]
					for i = 0, n - 1 do
						local u0, u1 = a0 + i * wide + 2.5, a0 + (i + 1) * wide - 2.5
						local tall = h.lobby
							and a
							and axis == 1
							and side == 1
							and u0 > a[1] - 9
							and u1 < a[3] + 9
						if tall and f < #levels then
							continue
						end
						if
							not (d.flush and h.pad and f == 2 and axis == 1 and side == h.pad and i == n // 2)
						then
							put("beam", u0 - 2.5, u1 + 2.5, y - 5, y, f0, f1, t.trim)
						end
						if tall then
							local g = { clear = 0.8 }
							put(
								"breakable glass",
								u0,
								u1,
								low + 14,
								y - 5,
								if d.flush then (if side == 1 then f0 else f1 - 0.4) else f0 + 1.3,
								if d.flush then (if side == 1 then f0 + 0.4 else f1) else f1 - 1.3,
								{ 150, 180, 190 },
								g
							)
							continue
						end
						-- A pad in the middle bay of one long side, flush, floor to floor.
						if d.flush and h.pad and f == 2 and axis == 1 and side == h.pad and i == n // 2 then
							put("portal pad", u0, u1, y0, y, f0, f1, PORTAL)
							continue
						end
						local kind = (i + f + side) % 3
						if f == 2 then
							kind = if i == 0 or i == n - 1 then 0 else 1
						end
						if kind == 0 then
							put(
								"breakable wall",
								u0,
								u1,
								y0,
								y - 5,
								f0 + (if d.flush then 0 else 1),
								f1 - (if d.flush then 0 else 1),
								WEAK
							)
						elseif f > 2 then
							put(
								"sill",
								u0,
								u1,
								y0,
								y0 + 3,
								f0 + (if d.flush then 0 else 0.5),
								f1 - (if d.flush then 0 else 0.5),
								t.trim
							)
							if kind == 2 then
								put(
									"breakable glass",
									u0,
									u1,
									y0 + 3,
									y - 5,
									if d.flush then (if side == 1 then f0 else f1 - 0.4) else f0 + 1.3,
									if d.flush then (if side == 1 then f0 + 0.4 else f1) else f1 - 1.3,
									{ 150, 180, 190 },
									{ clear = 0.7 }
								)
							end
						end
					end
				end
			end
		end
		-- Stairs in two opposite corners and a lift shaft in the other two.
		if h.ramps and a then
			local y0, y1 = h.floors[1], h.floors[2]
			local run = (y1 - y0) * 2
			d.ramp(a[1], a[2] + 6, a[1] + run, a[2] + 22, y0, y1, "-x")
			d.ramp(a[3] - run, a[4] - 22, a[3], a[4] - 6, y0, y1, "+x")
			box("stair core", a[1], y0, a[2] + 6, a[1] + run * 0.45, y0 + 6.5, a[2] + 22, STEEL)
			box("stair core", a[3] - run * 0.45, y0, a[4] - 22, a[3], y0 + 6.5, a[4] - 6, STEEL)
		end
		for f = if h.ramps then 2 else 1, #h.floors - 1 do
			local y0, y1 = h.floors[f], h.floors[f + 1]
			local run = (y1 - y0) * 2
			local gap = if a then a[2] - r[2] else 0
			if gap > 16 or not a then
				d.ramp(
					r[1] + 28,
					r[2] + 4,
					r[1] + 28 + run,
					r[2] + 13,
					y0,
					y1,
					if f % 2 == 1 then "+x" else "-x"
				)
				d.ramp(
					r[3] - 28 - run,
					r[4] - 13,
					r[3] - 28,
					r[4] - 4,
					y0,
					y1,
					if f % 2 == 1 then "-x" else "+x"
				)
			end
		end
		-- The sketch's lifts are left out of the play test: the lift code works along world x and z only.
		for _, at in if d.flush then {} else { { r[3] - 20, r[2] + 6 }, { r[1] + 6, r[4] - 20 } } do
			for _, x in { 0, 12.5 } do
				for _, z in { 0, 12.5 } do
					box(
						"lift post",
						at[1] + x,
						low,
						at[2] + z,
						at[1] + x + 1.5,
						h.top,
						at[2] + z + 1.5,
						{ 44, 46, 54 }
					)
				end
			end
			box(
				"lift car",
				at[1] + 1.5,
				low + 14,
				at[2] + 1.5,
				at[1] + 12.5,
				low + 15,
				at[2] + 12.5,
				{ 220, 176, 96 }
			)
		end
	end
	return d
end

return Draw
