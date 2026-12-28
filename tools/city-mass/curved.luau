--!strict
-- SKETCH ONLY. The two curved versions of layout 2: "2a" rings round the plaza, "2b" one long S-shaped avenue.
-- Everything is given once and built twice, the second time turned by 180 degrees; `twin` is the other mass on top.
local Curves = require("./curves")

export type Straight = {
	c: { number }?,
	a: number,
	r0: number,
	l: number,
	w: number,
	turn: number?,
	capture: boolean?,
	floors: boolean?,
	up: any?,
	twin: any?,
	pad: boolean?,
}

local function up(style: string, tone: string, top: number)
	return { style = style, tone = tone, top = top }
end
local FLOORS = { 28, 42, 56 }
local EDGE = 650

-- Six curved buildings round the plaza, 120 to 196 from the middle. The streets between them leave at a slant, so
-- that nobody looks straight across the plaza from one street into the next.
local function plazaRing(turn: number, avenue: boolean?)
	local list: { Curves.Arc } = {}
	local tops = {
		{ up("band", "sand", 300), nil },
		{ up("step", "rust", 380), up("slab", "coal", 330) },
		{ up("slab", "slate", 250), up("frame", "teal", 420) },
	}
	for k = 0, 2 do
		local at = turn - k * 60
		table.insert(
			list,
			{
				r0 = 120,
				r1 = 196,
				a0 = at - 18,
				step = 9,
				n = 4,
				floors = FLOORS,
				top = 70,
				lobby = "in",
				pad = { 3, "out" },
				-- The avenue's own gap lies between k = 0 and k = 1 and stays wide.
				head0 = { w = if avenue and k == 0 then 26 else 48, wide = "out" },
				head1 = { w = 10, wide = "in" },
				up = tops[k + 1][1],
				twin = tops[k + 1][2],
			} :: any
		)
	end
	return list
end

local function mark(name, x, z)
	return { name = name, at = { x, 28, z }, radius = 24 }
end
local B = { name = "B", at = { 0, -24, 0 }, radius = 48 }

-- 2A ------------------------------------------------------------------------------------------------------------
local arcs, straights = plazaRing(0), {} :: { Straight }
do
	local depth = { 336, 314, 330 }
	local looks = {
		{ up("slab", "coal", 230), up("step", "pale", 190) },
		{ up("band", "pale", 330), up("slab", "teal", 300) },
		{ up("frame", "slate", 400), up("band", "rust", 280) },
	}
	local blocks = {
		{ up("step", "sand", 470), up("band", "slate", 160) },
		{ up("slab", "teal", 260), up("frame", "coal", 380) },
		{ up("step", "pale", 440), up("slab", "slate", 350) },
	}
	for k = 0, 2 do
		local b = -60 * (k + 1)
		table.insert(
			arcs,
			{
				r0 = 226,
				r1 = depth[k + 1],
				a0 = b + 7,
				step = 6,
				n = 4,
				floors = FLOORS,
				top = 70,
				lobby = "in",
				head0 = { w = 28, wide = "out" },
				pad = if k == 1 then { 2, "out" } else nil,
				up = looks[k + 1][1],
				twin = looks[k + 1][2],
			} :: any
		)
		table.insert(straights, {
			a = b + 47,
			r0 = 236,
			l = ({ 84, 92, 76 })[k + 1],
			w = 84,
			turn = ({ 0, 8, -6 })[k + 1],
			floors = true,
			up = blocks[k + 1][1],
			twin = blocks[k + 1][2],
		})
	end
	-- Third ring: C (and A) in a straight building, D (and E) in a curved one.
	table.insert(straights, {
		a = 0,
		r0 = 381,
		l = 98,
		w = 122,
		capture = true,
		up = up("step", "rust", 360),
		twin = up("step", "pale", 150),
	})
	table.insert(
		arcs,
		{
			r0 = 372,
			r1 = 482,
			a0 = -65.5,
			step = 4.2,
			n = 5,
			floors = FLOORS,
			top = 84,
			hole = { 392, 462 },
			lobby = "in",
			up = up("step", "pale", 520),
			twin = up("band", "sand", 400),
		} :: any
	)
	local function ring3(a0, step, n, r1, u, v, floors)
		table.insert(
			arcs,
			{
				r0 = 372,
				r1 = r1,
				a0 = a0,
				step = step,
				n = n,
				floors = floors and FLOORS or nil,
				top = 70,
				lobby = "in",
				up = u,
				twin = v,
			} :: any
		)
	end
	ring3(-39.5, 5, 5, 476, up("slab", "slate", 300), up("band", "rust", 210), true)
	ring3(-113, 5, 4, 470, up("band", "sand", 320), up("slab", "teal", 420), false)
	ring3(-138.5, 5, 4, 482, up("slab", "coal", 430), up("frame", "slate", 330), true)
	table.insert(straights, {
		a = -79.5,
		r0 = 378,
		l = 84,
		w = 84,
		turn = 8,
		up = up("frame", "teal", 240),
		twin = up("step", "rust", 300),
	})
	table.insert(straights, {
		a = -154.5,
		r0 = 380,
		l = 92,
		w = 110,
		turn = -5,
		up = up("step", "pale", 200),
		twin = up("slab", "coal", 380),
	})
	-- Fourth ring: closed, up to the edge. The base stands in its gap.
	local styles, tones =
		{ "band", "slab", "step", "frame", "slab" },
		{ "slate", "pale", "coal", "sand", "teal", "rust", "slate" }
	for i = 0, 11 do
		local out, top = 590 + (i * 37) % 50, 190 + (i * 97) % 230
		local u = up(styles[i % 5 + 1], tones[i % 7 + 1], top)
		local v = up(styles[(i + 2) % 5 + 1], tones[(i + 3) % 7 + 1], 170 + (i * 61) % 240)
		table.insert(
			arcs,
			{ r0 = 512, r1 = out, a0 = -78 + i * 13.27, step = 5, n = 2, up = u, twin = v } :: any
		)
	end
end
local RINGS = {
	title = "2A  RINGS",
	dummies = { { 309, 28, -164, 1 }, { 326, 28, -122, 2 }, { 318, 28, -146, 1 } },
	edge = EDGE,
	bases = { { 0, 28, -590 }, { 0, 28, 590 } },
	marks = { mark("A", -430, 0), B, mark("C", 430, 0), mark("D", 244.9, -349.8), mark("E", -244.9, 349.8) },
	arcs = arcs,
	straights = straights,
	rounds = {},
	streets = {
		{ r0 = 197, r1 = 225, a0 = -180, a1 = 0 },
		{ r0 = 341, r1 = 369, a0 = -180, a1 = 0 },
		{ r0 = 485, r1 = 510, a0 = -180, a1 = 0 },
	},
	decks = {
		-- A ramp that swings up along the ring street to the floors at 42, then a level walk.
		{ r0 = 210, r1 = 222, a0 = -84, step = 6, n = 6, y0 = 28, y1 = 42 },
		{ r0 = 210, r1 = 222, a0 = -48, step = 6, n = 5, y0 = 42, y1 = 42 },
		-- Two roads above each other in the ring streets.
		{ r0 = 199, r1 = 223, a0 = -160, step = 8, n = 17, y0 = 64, y1 = 64 },
		{ r0 = 343, r1 = 367, a0 = -150, step = 6, n = 20, y0 = 92, y1 = 92 },
	},
	bridges = {
		{ a = -27, r0 = 194, r1 = 211 },
		{ a = -140, r0 = 194, r1 = 229 },
		{ a = -22, r0 = 220, r1 = 229 },
		{ a = -55, r0 = 330, r1 = 374, y = 56 },
	},
}

-- 2B ------------------------------------------------------------------------------------------------------------
-- The avenue is part of a circle of 300 round `F` in one half of the city and of its turned twin in the other half;
-- both touch in the middle of the plaza. All other streets keep the same distance to it, so each is an S as well.
local HEAD, REACH = -20, 300
local F = { REACH * math.cos(math.rad(HEAD - 90)), REACH * math.sin(math.rad(HEAD - 90)) }
local arcs2, straights2 = plazaRing(-50 + 60, true), {} :: { Straight }
do
	table.insert(straights2, {
		c = F,
		a = 28.2,
		r0 = 548,
		l = 98,
		w = 122,
		capture = true,
		up = up("step", "rust", 360),
		twin = up("step", "pale", 150),
	})
	local dA = -12
	table.insert(
		arcs2,
		{
			c = F,
			r0 = 321,
			r1 = 422,
			a0 = dA - 11,
			step = 4.4,
			n = 5,
			floors = FLOORS,
			top = 84,
			hole = { 338, 408 },
			lobby = "in",
			up = up("step", "pale", 520),
			twin = up("band", "sand", 400),
		} :: any
	)
	local bands = {
		{ 78, 150, 10 },
		{ 178, 280, 7 },
		{ 321, 422, 5 },
		{ 450, 524, 4 },
		{ 548, 646, 3.5 },
		{ 672, 752, 3 },
		{ 776, 850, 3 },
		{ 874, 936, 3 },
	}
	local styles = { "band", "slab", "step", "frame", "slab" }
	local tones = { "sand", "coal", "pale", "slate", "teal", "rust", "slate" }
	local fx, fz = math.cos(math.rad(HEAD)), math.sin(math.rad(HEAD))
	local count = 0
	for k, band in bands do
		local r0, r1 = band[1], band[2]
		local function free(a: number): boolean
			for _, r in { r0, (r0 + r1) / 2, r1 } do
				local x, z = F[1] + r * math.cos(math.rad(a)), F[2] + r * math.sin(math.rad(a))
				local far = math.sqrt(x * x + z * z)
				if far < 222 or far > EDGE or x * fx + z * fz < 13 then
					return false
				end
				if math.min((x - F[1]) ^ 2 + (z - F[2]) ^ 2, (x + F[1]) ^ 2 + (z + F[2]) ^ 2) < 74 ^ 2 then
					return false -- the street round the round towers
				end
				if math.abs(x) < 100 and z < -524 then
					return false
				end
			end
			local clear = math.deg(26 / r0)
			if k == 3 and a > dA - 11 - clear and a < dA + 11 + clear then
				return false
			end
			return not (k == 5 and a > 28.2 - 6.8 - clear and a < 28.2 + 6.8 + clear)
		end
		local step, a = band[3], -112
		while a < 72 do
			local most = math.floor(math.deg((96 + (count * 41) % 50) / ((r0 + r1) / 2)) / step + 0.5)
			local n = 0
			while
				n < most
				and free(a + n * step)
				and free(a + (n + 0.5) * step)
				and free(a + (n + 1) * step)
			do
				n += 1
			end
			if n < 2 or n * step * math.pi / 180 * r1 < 44 then
				a += 0.5
				continue
			end
			count += 1
			local mid = a + n * step / 2
			local x, z =
				F[1] + (r0 + r1) / 2 * math.cos(math.rad(mid)), F[2] + (r0 + r1) / 2 * math.sin(math.rad(mid))
			local fight = math.sqrt(x * x + z * z) < 410
			local u = up(styles[count % 5 + 1], tones[count % 7 + 1], 190 + (count * 97) % 260)
			local v = up(styles[(count + 2) % 5 + 1], tones[(count + 3) % 7 + 1], 170 + (count * 61) % 250)
			local long = n * step
			if count % 3 == 0 and r0 > 300 then
				-- A straight building in the row; its corners stay inside the band.
				local w = 2 * r0 * math.sin(math.rad(long / 2)) - 4
				table.insert(
					straights2,
					{ c = F, a = mid, r0 = r0 + 1, l = r1 - r0 - 6, w = w, floors = fight, up = u, twin = v }
				)
			else
				table.insert(
					arcs2,
					{
						c = F,
						r0 = r0,
						r1 = r1 - (count * 23) % 18,
						a0 = a,
						step = step,
						n = n,
						floors = if fight and n > 2 then FLOORS else nil,
						top = 70,
						lobby = if r1 < 300 then "out" else "in",
						up = u,
						twin = v,
						pad = if fight
								and count % 4 == 1
								and n > 2
							then { 2, if r1 < 300 then "in" else "out" }
							else nil,
					} :: any
				)
			end
			a += long + math.deg((24 + (count * 13) % 12) / r0)
		end
	end
end
local SWEEP = {
	title = "2B  SWEEP",
	dummies = { { 185, 28, -333, 1 }, { 205, 28, -303, 2 }, { 191, 28, -318, 1 } },
	edge = EDGE,
	bases = { { 0, 28, -590 }, { 0, 28, 590 } },
	marks = {
		mark("A", -423.5, 0),
		B,
		mark("C", 423.5, 0),
		mark("D", F[1] + 372 * math.cos(math.rad(-12)), F[2] + 372 * math.sin(math.rad(-12))),
		mark("E", -F[1] - 372 * math.cos(math.rad(-12)), -F[2] - 372 * math.sin(math.rad(-12))),
	},
	arcs = arcs2,
	straights = straights2,
	rounds = { { c = F, r = 50, top = 470, twin = 540, tone = "pale", twinTone = "teal" } },
	streets = {
		{ c = F, r0 = 282, r1 = 319, a0 = -108, a1 = 70, paint = true },
		{ c = F, r0 = 152, r1 = 176, a0 = -108, a1 = 70 },
		{ c = F, r0 = 424, r1 = 448, a0 = -108, a1 = 70 },
		{ c = F, r0 = 526, r1 = 546, a0 = -108, a1 = 70 },
		{ c = F, r0 = 648, r1 = 670, a0 = -108, a1 = 70 },
		{ c = F, r0 = 53, r1 = 76, a0 = -108, a1 = 70 },
		{ r0 = 197, r1 = 220, a0 = -180, a1 = 0 },
	},
	decks = {
		-- A ramp round the foot of the round tower, and a road above the avenue.
		{ c = F, r0 = 56, r1 = 68, a0 = -60, step = 10, n = 11, y0 = 28, y1 = 42 },
		{ c = F, r0 = 288, r1 = 312, a0 = -40, step = 6, n = 14, y0 = 92, y1 = 92 },
		{ c = F, r0 = 424, r1 = 448, a0 = -20, step = 5, n = 14, y0 = 64, y1 = 64 },
	},
	bridges = { { a = 45, r0 = 194, r1 = 224 }, { c = F, a = 30, r0 = 278, r1 = 323, y = 56 } },
}

return { ["2a"] = RINGS, ["2b"] = SWEEP } :: { [string]: any }
