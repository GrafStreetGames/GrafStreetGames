--!strict
-- The plan of the curved city (map "sweep"), north half; the other half is the same turned by 180 degrees.
-- Angles in degrees, 0 = east, 90 = south. `F` is the centre of the avenue's circle; no `c` = the middle of the map.
-- arc: pieces between radii r0 and r1, first piece from a0, each turned `step`, `n` of them; piece i lies between
-- a0 + (i-1)*step and a0 + i*step. straight: middle of its near side at angle a and distance r0, w wide, l deep.
-- own = the building team (a plaza, b avenue, c points). See docs/MAP_SWEEP.md.
local r = require("@lune/roblox")

-- west = highest top of the copy in the west (z within 170, x below -60), so that the low sun reaches the plaza.
local F = { -102.606, -281.908 }
local FLOORS = { 28, 42, 56 }
local arcs = {
	{
		id = "R1",
		own = "a",
		r0 = 165,
		r1 = 241,
		a0 = -26,
		step = 8.7,
		n = 5,
		floors = FLOORS,
		top = 70,
		lobby = "in",
		head0 = { w = 30, wide = "out" },
		head1 = { w = 10, wide = "in" },
		up = { style = "band", tone = "sand", top = 300 },
		twin = { style = "band", tone = "sand", top = 300 },
	}, -- 202, -15
	{
		id = "R2",
		own = "a",
		r0 = 165,
		r1 = 241,
		a0 = 30.3,
		step = 8.7,
		n = 5,
		floors = FLOORS,
		top = 70,
		lobby = "in",
		head0 = { w = 26, wide = "out" },
		head1 = { w = 10, wide = "in", gap = 16 },
		up = { style = "step", tone = "rust", top = 380 },
		twin = { style = "slab", tone = "coal", top = 330 },
	}, -- 125, 160
	{
		id = "R3",
		own = "a",
		r0 = 165,
		r1 = 241,
		a0 = 86.5,
		step = 8.7,
		n = 5,
		floors = FLOORS,
		top = 70,
		lobby = "out",
		head0 = { w = 26, wide = "out" },
		-- `gap`: how far a block on this head's face reaches out at the outer end, to cut the long view through the gap.
		head1 = { w = 12, wide = "in", gap = 36 },
		up = { style = "slab", tone = "slate", top = 250 },
		twin = { style = "frame", tone = "teal", top = 420 },
	}, -- -64, 193
	{
		id = "D",
		own = "c",
		c = F,
		r0 = 321,
		r1 = 422,
		a0 = -23,
		step = 4.4,
		n = 5,
		floors = FLOORS,
		top = 84,
		lobby = "in",
		hole = { 338, 408 },
		up = { style = "step", tone = "pale", top = 520 },
		twin = { style = "band", tone = "sand", top = 400 },
	}, -- 261, -359
	{
		id = "N1",
		own = "b",
		c = F,
		r0 = 78,
		r1 = 145,
		a0 = -100,
		step = 10,
		n = 5,
		up = { style = "slab", tone = "coal", top = 287 },
		twin = { style = "frame", tone = "teal", top = 231 },
	}, -- -74, -390
	{
		id = "N2",
		own = "b",
		c = F,
		r0 = 78,
		r1 = 140,
		a0 = -31.64,
		step = 10,
		n = 3,
		up = { style = "step", tone = "pale", top = 384 },
		twin = { style = "slab", tone = "rust", top = 292 },
	}, -- 2, -313
	{
		id = "N3",
		own = "c",
		c = F,
		r0 = 178,
		r1 = 265,
		a0 = -105.5,
		step = 7,
		n = 2,
		up = { style = "frame", tone = "slate", top = 221 },
		twin = { style = "band", tone = "slate", top = 353 },
	}, -- -135, -501
	{
		id = "N4",
		own = "b",
		c = F,
		r0 = 178,
		r1 = 278,
		a0 = -59.81,
		step = 7,
		n = 4,
		up = { style = "slab", tone = "teal", top = 318 },
		twin = { style = "slab", tone = "sand", top = 414 },
	}, -- 56, -445
	{
		id = "V1",
		own = "b",
		c = F,
		r0 = 178,
		r1 = 273,
		a0 = -22.8,
		step = 7,
		n = 4,
		floors = FLOORS,
		top = 70,
		lobby = "out",
		up = { style = "band", tone = "rust", top = 415 },
		twin = { style = "step", tone = "coal", top = 225 },
	}, -- 120, -316
	{
		id = "V2",
		own = "b",
		c = F,
		r0 = 321,
		r1 = 405,
		a0 = 3.85,
		step = 5,
		n = 3,
		floors = FLOORS,
		top = 70,
		lobby = "in",
		up = { style = "step", tone = "sand", top = 349 },
		twin = { style = "slab", tone = "slate", top = 347 },
	}, -- 253, -210
	{
		id = "M1",
		own = "c",
		c = F,
		r0 = 450,
		r1 = 520,
		a0 = -30.5,
		step = 4,
		n = 4,
		up = { style = "frame", tone = "coal", top = 446 },
		twin = { style = "band", tone = "teal", top = 408 },
	}, -- 345, -468
	{
		id = "S1",
		own = "b",
		c = F,
		r0 = 450,
		r1 = 510,
		a0 = 9.78,
		step = 4,
		n = 3,
		up = { style = "band", tone = "slate", top = 380 },
		twin = { style = "step", tone = "slate", top = 280 },
	}, -- 359, -151
	{
		id = "S2",
		own = "b",
		c = F,
		r0 = 450,
		r1 = 523,
		a0 = 26.11,
		step = 4,
		n = 2,
		up = { style = "slab", tone = "teal", top = 217 },
		twin = { style = "frame", tone = "sand", top = 341 },
	}, -- 318, -38
	{
		id = "M2",
		own = "b",
		c = F,
		r0 = 548,
		r1 = 635,
		a0 = 6.01,
		step = 3.5,
		n = 3,
		up = { style = "frame", tone = "slate", top = 411 },
		twin = { style = "band", tone = "pale", top = 213 },
	}, -- 478, -166
	{
		id = "S3",
		own = "b",
		c = F,
		r0 = 548,
		r1 = 630,
		a0 = 38.12,
		step = 3.5,
		n = 4,
		floors = FLOORS,
		top = 70,
		lobby = "in",
		up = { style = "slab", tone = "sand", top = 248 },
		twin = { style = "slab", tone = "slate", top = 274 },
	}, -- 313, 135
	{
		id = "M3",
		own = "b",
		c = F,
		r0 = 672,
		r1 = 744,
		a0 = 22.8,
		step = 3,
		n = 3,
		up = { style = "slab", tone = "pale", top = 442 },
		twin = { style = "frame", tone = "rust", top = 396 },
	}, -- 527, 43
	{
		id = "M4",
		own = "b",
		c = F,
		r0 = 672,
		r1 = 739,
		a0 = 34.19,
		step = 3,
		n = 3,
		up = { style = "step", tone = "slate", top = 279 },
		twin = { style = "slab", tone = "slate", top = 207 },
	}, -- 448, 159
	{
		id = "S5",
		own = "b",
		c = F,
		r0 = 672,
		r1 = 747,
		a0 = 60.22,
		step = 3,
		n = 2,
		up = { style = "slab", tone = "rust", top = 213 },
		twin = { style = "slab", tone = "coal", top = 329 },
	}, -- 217, 351
	{
		id = "M5",
		own = "c",
		c = F,
		r0 = 776,
		r1 = 840,
		a0 = 30,
		step = 3,
		n = 3,
		up = { style = "band", tone = "slate", top = 310 },
		twin = { style = "step", tone = "pale", top = 390 },
	}, -- 563, 176
	{
		id = "M6",
		own = "b",
		c = F,
		r0 = 776,
		r1 = 848,
		a0 = 52.8,
		step = 3,
		n = 3,
		up = { style = "step", tone = "coal", top = 244 },
		twin = { style = "slab", tone = "teal", top = 262 },
	}, -- 336, 401
	{
		id = "M7",
		own = "c",
		c = F,
		r0 = 874,
		r1 = 929,
		a0 = 55.5,
		step = 3,
		n = 2,
		up = { style = "frame", tone = "pale", top = 341 },
		twin = { style = "band", tone = "rust", top = 323 },
	}, -- 368, 487
} :: { any }
local straights = {
	{
		id = "C",
		own = "c",
		c = F,
		a = 28.2,
		r0 = 548,
		w = 122,
		l = 98,
		capture = true,
		up = { style = "step", tone = "rust", top = 360 },
		twin = { style = "step", tone = "pale", top = 150 },
	}, -- 424, 0
	{
		id = "B1",
		own = "c",
		c = F,
		a = -43,
		r0 = 322,
		w = 79.8,
		l = 95,
		up = { style = "slab", tone = "slate", top = 252 },
		twin = { style = "frame", tone = "pale", top = 286 },
	}, -- 168, -534
	{
		id = "M8",
		own = "b",
		c = F,
		a = -2.43,
		r0 = 451,
		w = 121.26,
		l = 68,
		up = { style = "slab", tone = "pale", top = 283 },
		twin = { style = "slab", tone = "rust", top = 219 },
	}, -- 382, -302
	{
		id = "M9",
		own = "c",
		c = F,
		a = -1.75,
		r0 = 549,
		w = 96.29,
		l = 92,
		up = { style = "step", tone = "rust", top = 314 },
		twin = { style = "slab", tone = "coal", top = 402 },
	}, -- 492, -300
	{
		id = "M10",
		own = "c",
		c = F,
		a = 16,
		r0 = 673,
		w = 101.45,
		l = 74,
		up = { style = "band", tone = "coal", top = 345 },
		twin = { style = "step", tone = "teal", top = 335 },
	}, -- 580, -86
	{
		id = "S6",
		own = "b",
		c = F,
		a = 51.66,
		r0 = 673,
		w = 136.49,
		l = 74,
		up = { style = "frame", tone = "teal", top = 376 },
		twin = { style = "band", tone = "sand", top = 268 },
	}, -- 338, 275
	{
		id = "M11",
		own = "c",
		c = F,
		a = 45.86,
		r0 = 777,
		w = 117.77,
		l = 68,
		up = { style = "slab", tone = "sand", top = 407 },
		twin = { style = "frame", tone = "slate", top = 201 },
	}, -- 462, 300
	{
		id = "B2",
		own = "c",
		a = -115.77,
		r0 = 541.64,
		w = 92,
		l = 76,
		up = { style = "slab", tone = "coal", top = 240 },
		twin = { style = "slab", tone = "coal", top = 300 },
	}, -- -252, -522
	{
		id = "S4",
		own = "b",
		a = 48.07,
		r0 = 284.24,
		w = 84,
		l = 66,
		floors = true,
		up = { style = "step", tone = "pale", top = 260 },
		twin = { style = "step", tone = "pale", top = 210 },
	}, -- 212, 236
	{
		id = "M12",
		own = "c",
		a = -41.35,
		r0 = 578.43,
		w = 52,
		l = 42,
		up = { style = "band", tone = "slate", top = 210 },
		twin = { style = "band", tone = "slate", top = 180 },
	}, -- 450, -396
	{
		id = "B3",
		own = "c",
		a = -64.09,
		r0 = 530.21,
		w = 44,
		l = 38,
		up = { style = "step", tone = "sand", top = 280 },
		twin = { style = "step", tone = "sand", top = 230 },
	}, -- 240, -494
	{
		id = "M13",
		own = "c",
		a = -18.79,
		r0 = 583.43,
		w = 56,
		l = 50,
		up = { style = "slab", tone = "teal", top = 200 },
		twin = { style = "slab", tone = "teal", top = 170 },
	}, -- 576, -196
	{
		id = "B4",
		own = "c",
		a = -78.87,
		r0 = 596.69,
		w = 34,
		l = 50,
		up = { style = "step", tone = "slate", top = 170 },
		twin = { style = "step", tone = "slate", top = 170 },
	}, -- 120, -610
	{
		id = "B5",
		own = "c",
		a = -101.68,
		r0 = 584.68,
		w = 40,
		l = 56,
		up = { style = "step", tone = "slate", top = 170 },
		twin = { style = "step", tone = "slate", top = 170 },
	}, -- -124, -600
	{
		id = "M14",
		own = "c",
		a = 6.22,
		r0 = 585.58,
		w = 50,
		l = 48,
		up = { style = "slab", tone = "coal", top = 190 },
		twin = { style = "slab", tone = "coal", top = 150 },
	}, -- 606, 66
	{
		id = "M15",
		own = "c",
		a = 42.35,
		r0 = 591.59,
		w = 48,
		l = 40,
		up = { style = "band", tone = "rust", top = 220 },
		twin = { style = "band", tone = "rust", top = 200 },
	}, -- 452, 412
} :: { any }
local function mark(name: string, x: number, y: number, z: number, radius: number)
	return { name = name, at = { x, y, z }, radius = radius }
end
local Layout = {
	title = "Sweep",
	F = F,
	edge = 650,
	bases = { { 0, 28, -590 }, { 0, 28, 590 } },
	marks = {
		mark("A", -423.5, 28, 0, 24),
		mark("B", 0, -24, 0, 48),
		mark("C", 423.5, 28, 0, 24),
		mark("D", 261.3, 28, -359.3, 24),
		mark("E", -261.3, 28, 359.3, 24),
	},
	arcs = arcs,
	straights = straights,
	rounds = {
		{ id = "T", own = "b", c = F, r = 36, top = 470, twin = 540, tone = "pale", twinTone = "teal" },
	},
	-- Raised walks on the plaza, all their tops at 36. Ramps 24 long at the ends named: 0 = at a0, 1 = at the other.
	crescentData = {
		{ r0 = 88, r1 = 102, a0 = 22.5, step = 9, n = 5, y = 36, wall = true, ramps = { 0, 1 } },
		{ r0 = 88, r1 = 102, a0 = 112.5, step = 9, n = 5, y = 36, wall = true, ramps = { 0 } },
	},
	-- First street given is the avenue. Where a street runs into another, or under r 111, it stops.
	streetData = {
		{ id = "avenue", own = "b", c = F, r0 = 282, r1 = 319, a0 = -90, a1 = 70, paint = true },
		{ id = "tower street", own = "b", c = F, r0 = 53, r1 = 76, a0 = -108, a1 = 70 },
		{ id = "inner street", own = "b", c = F, r0 = 152, r1 = 176, a0 = -108, a1 = 70 },
		{ id = "C street", own = "b", c = F, r0 = 424, r1 = 448, a0 = -108, a1 = 70 },
		{ id = "C back street", own = "b", c = F, r0 = 526, r1 = 546, a0 = -108, a1 = 70 },
		{ id = "edge street", own = "b", c = F, r0 = 648, r1 = 670, a0 = -108, a1 = 70 },
		{ id = "ring street", own = "a", r0 = 242, r1 = 264, a0 = -180, a1 = 0 },
	},
	deckData = {
		{
			id = "high road",
			own = "b",
			c = F,
			r0 = 288,
			r1 = 312,
			a0 = -40,
			step = 6,
			n = 9,
			y0 = 92,
			y1 = 92,
		},
		{ id = "C road", own = "b", c = F, r0 = 424, r1 = 448, a0 = -20, step = 5, n = 10, y0 = 64, y1 = 64 },
	},
	-- Foot bridges 10 wide between floors. With `from` and `to` (points on the two fronts) those count, not the angle.
	bridgeData = {
		{ id = "R2 to S4", own = "b", a = 43.35, r0 = 240, r1 = 286, y = 42 },
		{
			id = "V1 to V2",
			own = "b",
			c = F,
			a = 4.6,
			from = { 170, -266.7 },
			to = { 216.6, -248.4 },
			r0 = 271,
			r1 = 323,
			y = 56,
		},
	},
	-- Stairs down to the under streets: 14 wide, 56 long, y 28 to 0. foot and head: middle of the low and high end.
	wellData = {
		{ foot = { 248, -140 }, head = { 248, -84 } },
		{ foot = { -242.8, -115 }, head = { -257.2, -61 } },
		{ foot = { 162, -238 }, head = { 106, -238 } },
	},
	-- P5 stands on the end wall of S3 as built: the plane of the end piece, a little out of the plan's radial line.
	-- points: the bottom corners on the wall face, left to right as seen from the front (PortalPad.layout). y = foot.
	padData = {
		{
			id = "P1",
			own = "a",
			on = "R3",
			points = { { -15, 164.8 }, { -39.8, 160.6 }, { -63.6, 152.8 }, { -86, 141.4 } },
			y = 28,
			high = 28,
		},
		{ id = "P2", own = "a", on = "R1", points = { { 241.7, 0.4 }, { 239, -36.1 } }, y = 28, high = 20 },
		{
			id = "P3",
			own = "b",
			on = "V1",
			points = { { 170.8, -290.5 }, { 167.7, -323.8 }, { 160.6, -356.4 } },
			y = 28,
			high = 20,
		},
		{
			id = "P4",
			own = "b",
			on = "V2",
			points = { { 218, -260.1 }, { 214.8, -232.2 }, { 209.3, -204.7 } },
			y = 28,
			high = 20,
		},
		{ id = "P5", own = "b", on = "S3", points = { { 377.1, 93.7 }, { 346.4, 68.1 } }, y = 28, high = 20 },
		{
			id = "P6",
			own = "b",
			on = "N4",
			points = { { 134.1, -428.7 }, { 114.5, -456.4 } },
			y = 28,
			high = 20,
		},
		{
			id = "P7",
			own = "a",
			on = "R2",
			points = { { 133.8, 201.3 }, { 162.7, 178.8 } },
			y = 44,
			high = 16,
		},
		{
			id = "P8",
			field = true,
			own = "a",
			on = "under",
			points = { { -224, -194 }, { -224, -158 } },
			y = 0,
			high = 16,
		},
		-- High on the building sides (P9 to P14), each on a flat stretch: see the table in docs/MAP_SWEEP.md.
		{
			id = "P9",
			field = true,
			own = "a",
			on = "R3",
			points = { { -15.0, 164.8 }, { -39.8, 160.6 }, { -63.6, 152.8 }, { -86.0, 141.4 } },
			y = 92,
			high = 24,
		},
		{
			id = "P10",
			field = true,
			own = "b",
			on = "C",
			points = { { 397.1, 0.8 }, { 383.9, 25.5 } },
			y = 66,
			high = 28,
		},
		{
			id = "P11",
			field = true,
			own = "b",
			on = "D",
			points = { { 208.8, -360.7 }, { 213.9, -336.6 }, { 217.2, -312.1 } },
			y = 46,
			high = 30,
		},
		{
			id = "P12",
			field = true,
			own = "b",
			on = "V1",
			points = { { 170.8, -290.5 }, { 167.7, -323.8 }, { 160.6, -356.4 } },
			y = 74,
			high = 36,
		},
		{
			id = "P13",
			field = true,
			own = "b",
			on = "N4",
			points = { { 65.7, -503.8 }, { 37.5, -522.6 } },
			y = 46,
			high = 40,
		},
		{
			id = "P14",
			field = true,
			own = "b",
			on = "N2",
			points = { { 35.0, -310.3 }, { 28.0, -333.7 }, { 17.0, -355.6 } },
			y = 56,
			high = 32,
		},
	},
}

export type Lot = { [string]: any } -- the data fields, plus id, half, kind ("arc", "straight", "round"), c, a0, a, up

local function turned(half: number, x: number, z: number): (number, number)
	return if half == 1 then x else -x, if half == 1 then z else -z
end

-- Identity for the north half, the 180 degree turn for the south one.
function Layout.half(half: number): any
	return if half == 1 then r.CFrame.new(0, 0, 0) else r.CFrame.Angles(0, math.pi, 0)
end

local function point(half: number, p: { number }): { number }
	local x, z = turned(half, p[1], p[2])
	return { x, z }
end

-- Low in the west, where the sun comes in: within 170 of the middle line a top is at most 28 + (west - 90) / 2.8.
local function sunned(x: number, z: number, up: any): any
	if up and x < -60 and math.abs(z) < 170 then
		local top = 28 + (-x - 90) / 2.8
		if top < 100 then
			return nil
		end
		return { style = up.style, tone = up.tone, top = math.min(up.top, top) }
	end
	return up
end

local function lot(given: any, half: number, kind: string): Lot
	local l = table.clone(given) :: Lot
	l.kind, l.half = kind, half
	l.id = if half == 1 then given.id else given.id .. "t"
	l.c = point(half, given.c or { 0, 0 })
	local add = if half == 1 then 0 else 180
	local x: number, z: number
	if kind == "arc" then
		l.a0 = given.a0 + add
		local mid, ra = math.rad(l.a0 + given.n * given.step / 2), (given.r0 + given.r1) / 2
		x, z = l.c[1] + ra * math.cos(mid), l.c[2] + ra * math.sin(mid)
	elseif kind == "straight" then
		l.a = given.a + add
		local at, ra = math.rad(l.a), given.r0 + given.l / 2
		x, z = l.c[1] + ra * math.cos(at), l.c[2] + ra * math.sin(at)
	else
		x, z = l.c[1], l.c[2]
		l.top = if half == 1 then given.top else given.twin
		l.tone = if half == 1 then given.tone else given.twinTone
	end
	l.at = { x, z }
	if kind ~= "round" then
		l.up = sunned(x, z, if half == 1 then given.up else given.twin)
	end
	l.twin = nil
	return l
end

-- Every lot of both halves, or those of one team.
function Layout.lots(own: string?): { Lot }
	local list = {}
	for half = 1, 2 do
		for kind, group in { arc = Layout.arcs, straight = Layout.straights, round = Layout.rounds } :: any do
			for _, given in group do
				if own == nil or given.own == own then
					table.insert(list, lot(given, half, kind))
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

-- The pads of both halves, in world coordinates. A twin's id ends in "t"; a pad and its twin share `pair`.
function Layout.pads(own: string?): { any }
	local list = {}
	for half = 1, 2 do
		for i, given in Layout.padData do
			if own == nil or given.own == own then
				local pad = table.clone(given)
				pad.id = if half == 1 then given.id else given.id .. "t"
				pad.on = if half == 1 or given.on == "under" then given.on else given.on .. "t"
				pad.pair, pad.half = i, half
				pad.points = {}
				for _, p in given.points do
					table.insert(pad.points, point(half, p))
				end
				table.insert(list, pad)
			end
		end
	end
	return list
end

function Layout.wells(): { { foot: { number }, head: { number } } }
	local list = {}
	for half = 1, 2 do
		for _, w in Layout.wellData do
			table.insert(list, { foot = point(half, w.foot), head = point(half, w.head) })
		end
	end
	return list
end

local function both(data: { any }, own: string?, fix: (any, number) -> ()): { any }
	local list = {}
	for half = 1, 2 do
		for _, given in data do
			if own == nil or given.own == own then
				local item = table.clone(given)
				item.half = half
				item.c = point(half, given.c or { 0, 0 })
				fix(item, if half == 1 then 0 else 180)
				table.insert(list, item)
			end
		end
	end
	return list
end

function Layout.streets(own: string?): { any }
	return both(Layout.streetData, own, function(s, add)
		s.a0 += add
		s.a1 += add
	end)
end

function Layout.decks(own: string?): { any }
	return both(Layout.deckData, own, function(d, add)
		d.a0 += add
	end)
end

function Layout.bridges(own: string?): { any }
	return both(Layout.bridgeData, own, function(b, add)
		b.a += add
		if b.from then
			b.from, b.to = point(b.half, b.from), point(b.half, b.to)
		end
	end)
end

function Layout.crescents(): { any }
	return both(Layout.crescentData, nil, function(q, add)
		q.a0 += add
	end)
end

return Layout
