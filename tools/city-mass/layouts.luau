--!strict
-- SKETCH ONLY. The switchable block layouts. `now` is the present city. `trial` only tests the tools: it is not a
-- proposal. A new layout is one more entry here.
local Draw = require("./draw")

export type Mark = { name: string, at: { number }, radius: number }
export type Upper = { style: string, tone: string, top: number, over: { number }? } -- over: how far it hangs out, x0 z0 x1 z1
-- Fighting floors at the foot and a closed mass above. Always built twice, turned by 180 degrees; `twin` is what
-- stands on the second one, so that the skyline need not be mirrored while the floors are.
export type Building = {
	rect: Draw.Rect,
	up: Upper?,
	twin: Upper?,
	floors: { number }?, -- 28, 42 and 56
	top: number?, -- 70
	hole: { number }?, -- size of the atrium
	bridges: { number }?,
	ramps: boolean?,
}
export type Grid = {
	xs: { { number } },
	zs: { { number } }, -- north half only
	skip: { string }?, -- cells left out, "column,row"
	open: { string }?, -- cells with fighting floors
	low: number,
	high: number,
}
export type Layout = {
	title: string,
	-- Units or groups of the present model that go, by name. "*" drops everything beyond `keep` studs above y 26.
	drop: { string },
	keep: number?,
	half: { number }, -- half the playable width (x) and length (z)
	bases: { { number } }, -- x, y, z of the two bases
	marks: { Mark }, -- the control points: x, y, z on their floor
	masses: { Draw.Mass }, -- as given
	turned: { Draw.Mass }?, -- given for the north half, also built turned by 180 degrees
	halls: { Draw.Hall }?, -- as given
	turnedHalls: { Draw.Hall }?,
	raise: { min: number, max: number }?, -- tops added on the present blocks
	buildings: { Building }?,
	grid: Grid?,
	ground: { { number } }?, -- a new upper ground with these streets (north half)
	decks: { { number } }?, -- x0, z0, x1, z1, y; also turned
	dummies: { { number } }?, -- x, y, z, team
	portals: { { any } }?, -- x, y, z, face; also turned
	known: { { rect: Draw.Rect, floors: { number }, top: number } }?, -- buildings with floors in the present map
	far: boolean?, -- a closed far skyline in place of the present one
}

local Dummies = {
	{ 8, 28, -97, 1 },
	{ 34, 28, -92, 2 },
	{ 60, 40, -106, 1 },
	{ 92, 28, -30, 2 },
	{ 8, 28, -176, 1 },
	{ -4, 28, -200, 2 },
}

local NOW: Layout = {
	title = "NOW",
	drop = {},
	half = { 438, 478 },
	bases = { { 0, 28, -450 }, { 0, 28, 450 } },
	marks = {
		{ name = "A", at = { -384, 28, 0 }, radius = 28 },
		{ name = "B", at = { 0, -24, 0 }, radius = 48 },
		{ name = "C", at = { 384, 28, 0 }, radius = 28 },
	},
	masses = {},
	known = {
		{ rect = { -224, -224, -132, -132 }, floors = { 28, 42, 56, 70 }, top = 86 },
		{ rect = { 132, 132, 224, 224 }, floors = { 28, 42, 56, 70 }, top = 86 },
		{ rect = { 112, -224, 224, -112 }, floors = { 28, 42, 56, 70 }, top = 86 },
		{ rect = { -224, 112, -112, 224 }, floors = { 28, 42, 56, 70 }, top = 86 },
	},
	-- Players for scale on the plaza and in the street: the same in every layout.
	dummies = Dummies,
}

local function with(more: { { number } }): { { number } }
	local all = table.clone(Dummies)
	table.move(more, 1, #more, #all + 1, all)
	return all
end

-- A sketch keeps only the round plaza (and the under layer) of the present map.
local PLAZA = { "*", "Beyond" }

-- The capture building of A; C is the same turned. Hall 96 x 72, 26 clear, a gallery 14 up.
local function capture(x: number, up: Upper?, twin: Upper?): Building
	return {
		rect = { x - 61, -49, x + 61, 49 },
		floors = { 28, 42 },
		top = 56,
		hole = { 96, 72 },
		bridges = {},
		ramps = true,
		up = up,
		twin = twin,
	}
end
local function inHall(x: number): { { number } }
	return with({
		{ x - 10, 28, -6, 1 },
		{ x - 4, 28, 9, 1 },
		{ x + 22, 28, -14, 2 },
		{ x - 40, 28, 16, 1 },
		{ x - 53, 42, 6, 1 },
		{ x - 20, 42, -42, 2 },
		{ x + 30, 28, 4, 2 },
	})
end
local B: Mark = NOW.marks[2]
local function floorMark(name: string, x: number, y: number, z: number): Mark
	return { name = name, at = { x, y, z }, radius = 24 }
end

-- 1: the research's map. A closed ring of ten buildings round a plaza of 240, A and C at the ends of an avenue.
local RING: Layout = {
	title = "1  CLOSED RING",
	drop = PLAZA,
	keep = 111,
	half = { 540, 500 },
	bases = { { 0, 28, -450 }, { 0, 28, 450 } },
	marks = { floorMark("A", -440, 28, 0), B, floorMark("C", 440, 28, 0) },
	masses = {
		-- Two corner towers stand on legs: covered ways 24 wide into the plaza.
		{ rect = { 84, -196, 196, -84 }, y0 = 62, y1 = 400, style = "slab", tone = "coal", legs = true },
		{ rect = { -196, 84, -84, 196 }, y0 = 62, y1 = 210, style = "frame", tone = "slate", legs = true },
	},
	buildings = {
		{
			rect = { -196, -196, -84, -84 },
			up = { style = "slab", tone = "slate", top = 330 },
			twin = { style = "slab", tone = "coal", top = 360 },
		},
		{
			rect = { -84, -184, -16, -120 },
			up = { style = "step", tone = "teal", top = 210, over = { 0, 0, 0, 8 } },
			twin = { style = "band", tone = "slate", top = 230, over = { 0, 8, 0, 0 } },
		},
		{
			rect = { 16, -184, 84, -120 },
			up = { style = "band", tone = "pale", top = 270, over = { 0, 0, 0, 10 } },
			twin = { style = "slab", tone = "coal", top = 190, over = { 0, 10, 0, 0 } },
		},
		{
			rect = { -184, -84, -120, -20 },
			up = { style = "frame", tone = "slate", top = 124 },
			twin = { style = "step", tone = "pale", top = 330, over = { 10, 0, 0, 0 } },
		},
		{
			rect = { -184, 20, -120, 84 },
			up = { style = "band", tone = "coal", top = 134 },
			twin = { style = "band", tone = "sand", top = 250, over = { 8, 0, 0, 0 } },
		},
		{ rect = { -330, -62, -258, 62 } },
		capture(
			-440,
			{ style = "step", tone = "pale", top = 128 },
			{ style = "step", tone = "rust", top = 260 }
		),
	},
	grid = {
		xs = { { -540, -404 }, { -372, -228 }, { -196, -16 }, { 16, 196 }, { 228, 372 }, { 404, 540 } },
		zs = { { -500, -372 }, { -340, -216 }, { -184, -80 } },
		skip = { "3,3", "4,3", "3,1", "4,1" },
		low = 130,
		high = 330,
	},
	ground = {
		{ -16, -410, 16, -112 },
		{ -540, -214, 540, -186 },
		{ -372, -370, 372, -342 },
		{ -379, -18, -112, 18 },
		{ -226, -340, -198, -20 },
		{ 198, -340, 226, -20 },
	},
	portals = { { -352, 28, -80, "+z" }, { -121, 28, -52, "+x" }, { -254, 42, -14, "+x" } },
	decks = { { -100, -150, 100, -138, 176 }, { -256, -40, -184, -28, 42 }, { -379, 24, -330, 36, 42 } },
	dummies = inHall(-440),
	far = true,
}

-- 2: twice the ground. Five points, D and E in towers between the ring and the bases, a second ring of buildings.
local METRO: Layout = {
	title = "2  BIG CITY",
	drop = PLAZA,
	keep = 111,
	half = { 660, 640 },
	bases = { { 0, 28, -590 }, { 0, 28, 590 } },
	marks = {
		floorMark("A", -520, 28, 0),
		B,
		floorMark("C", 520, 28, 0),
		floorMark("D", 300, 28, -307),
		floorMark("E", -300, 28, 307),
	},
	masses = {
		{ rect = { -196, 84, -84, 196 }, y0 = 62, y1 = 260, style = "slab", tone = "coal", legs = true },
		{ rect = { 84, -196, 196, -84 }, y0 = 62, y1 = 560, style = "slab", tone = "coal", legs = true },
	},
	buildings = {
		{
			rect = { -196, -196, -84, -84 },
			up = { style = "frame", tone = "slate", top = 470 },
			twin = { style = "slab", tone = "slate", top = 520, over = { 12, 12, 0, 0 } },
		},
		{
			rect = { -84, -196, -16, -120 },
			up = { style = "slab", tone = "coal", top = 330, over = { 0, 0, 0, 12 } },
			twin = { style = "frame", tone = "teal", top = 360, over = { 0, 12, 0, 0 } },
		},
		{
			rect = { 16, -196, 84, -120 },
			up = { style = "band", tone = "rust", top = 420, over = { 0, 0, 0, 12 } },
			twin = { style = "slab", tone = "coal", top = 300, over = { 0, 14, 0, 0 } },
		},
		{
			rect = { -196, -84, -120, -20 },
			up = { style = "slab", tone = "coal", top = 134 },
			twin = { style = "band", tone = "sand", top = 460, over = { 14, 0, 0, 0 } },
		},
		{
			rect = { -196, 20, -120, 84 },
			up = { style = "frame", tone = "slate", top = 128 },
			twin = { style = "step", tone = "rust", top = 400, over = { 10, 0, 0, 0 } },
		},
		{ rect = { -400, -62, -250, 62 } },
		capture(
			-520,
			{ style = "step", tone = "pale", top = 150 },
			{ style = "step", tone = "rust", top = 340 }
		),
		-- D: a tower. The point is at the foot of a shaft of air 56 high, with two galleries and three bridges.
		{
			rect = { 226, -390, 374, -224 },
			top = 84,
			hole = { 84, 70 },
			bridges = { 42, 56, 56 },
			up = { style = "step", tone = "pale", top = 520 },
			twin = { style = "band", tone = "sand", top = 380 },
		},
	},
	grid = {
		xs = {
			{ -660, -488 },
			{ -460, -340 },
			{ -312, -224 },
			{ -196, -16 },
			{ 16, 196 },
			{ 224, 376 },
			{ 404, 500 },
			{ 528, 660 },
		},
		zs = { { -640, -540 }, { -512, -418 }, { -390, -224 }, { -196, -80 } },
		skip = { "4,4", "5,4", "4,1", "5,1", "6,3" },
		open = { "4,3", "5,3", "2,3", "7,4", "2,4", "5,2" },
		low = 180,
		high = 440,
	},
	ground = {
		{ -16, -550, 16, -112 },
		{ -660, -222, 660, -198 },
		{ -660, -416, 660, -392 },
		{ -459, -18, -112, 18 },
		{ -222, -540, -198, -20 },
		{ 198, -540, 222, -20 },
		{ 378, -540, 402, -20 },
	},
	portals = {
		{ -432, 28, -80, "+z" },
		{ -121, 28, -52, "+x" },
		{ 230, 28, -196, "+z" },
		{ -248, 42, -14, "+x" },
	},
	-- Two roads above each other round the north and south side, and bridges high up.
	decks = {
		{ -240, -222, 240, -200, 64 },
		{ -340, -222, 380, -202, 92 },
		{ -84, -160, 84, -146, 210 },
		{ -250, 24, -196, 36, 42 },
		{ 196, -160, 260, -146, 176 },
	},
	dummies = with({
		{ 290, 28, -300, 1 },
		{ 312, 28, -316, 1 },
		{ 302, 28, -290, 2 },
		{ 270, 28, -326, 2 },
		{ 285, 42, -320, 1 },
		{ 315, 56, -300, 2 },
		{ 250, 42, -300, 2 },
		{ 246, 56, -330, 1 },
		{ 290, 56, -350, 1 },
	}),
	far = true,
}

-- 3: two giants. The way from B to A and to C is an indoor street through one building 380 long.
local function wing(x0: number, x1: number, z0: number, z1: number, up: Upper, twin: Upper): Building
	return { rect = { x0, z0, x1, z1 }, up = up, twin = twin }
end
local GIANTS: Layout = {
	title = "3  TWO GIANTS",
	drop = PLAZA,
	keep = 111,
	half = { 540, 500 },
	bases = { { 0, 28, -450 }, { 0, 28, 450 } },
	marks = { floorMark("A", -440, 28, 0), B, floorMark("C", 440, 28, 0) },
	masses = {
		-- The east giant closes above its street: a gate 44 wide and 210 high. The west one stays open for the sun.
		{ rect = { 124, -24, 228, 24 }, y0 = 238, y1 = 330, style = "frame", tone = "sand" },
	},
	buildings = {
		wing(
			-240,
			-120,
			-124,
			-22,
			{ style = "slab", tone = "coal", top = 134 },
			{ style = "step", tone = "sand", top = 440, over = { 12, 0, 0, 0 } }
		),
		wing(
			-240,
			-120,
			22,
			124,
			{ style = "slab", tone = "coal", top = 150, over = { 0, 0, 12, 0 } },
			{ style = "step", tone = "sand", top = 440, over = { 12, 0, 0, 0 } }
		),
		wing(
			-368,
			-240,
			-124,
			-22,
			{ style = "slab", tone = "slate", top = 200 },
			{ style = "step", tone = "sand", top = 540 }
		),
		wing(
			-368,
			-240,
			22,
			124,
			{ style = "slab", tone = "slate", top = 230 },
			{ style = "step", tone = "pale", top = 420 }
		),
		capture(
			-440,
			{ style = "frame", tone = "slate", top = 140 },
			{ style = "step", tone = "pale", top = 280 }
		),
		-- The dark walls north and south of the plaza.
		wing(
			-112,
			-16,
			-230,
			-150,
			{ style = "slab", tone = "coal", top = 380 },
			{ style = "slab", tone = "coal", top = 300 }
		),
		wing(
			16,
			112,
			-230,
			-150,
			{ style = "frame", tone = "teal", top = 280 },
			{ style = "slab", tone = "slate", top = 420 }
		),
	},
	grid = {
		xs = {
			{ -540, -404 },
			{ -376, -260 },
			{ -232, -112 },
			{ -112, -16 },
			{ 16, 112 },
			{ 112, 232 },
			{ 260, 376 },
			{ 404, 540 },
		},
		zs = { { -500, -390 }, { -362, -258 }, { -230, -152 } },
		skip = { "4,1", "5,1", "4,3", "5,3" },
		low = 150,
		high = 360,
	},
	ground = {
		{ -16, -410, 16, -112 },
		{ -540, -150, 540, -126 },
		{ -540, -256, 540, -232 },
		{ -379, -20, -112, 20 },
	},
	portals = { { -366, 28, -58, "+x" }, { -121, 28, -72, "+x" }, { -300, 42, -23, "+z" } },
	-- Bridges over the indoor street; two roads above each other along the north and south edge of the plaza.
	decks = {
		{ -176, -22, -162, 22, 42 },
		{ -250, -22, -236, 22, 56 },
		{ -320, -22, -306, 22, 42 },
		{ -240, -148, 240, -128, 62 },
		{ -240, -146, 240, -128, 88 },
		{ -112, -200, 112, -186, 190 },
	},
	dummies = with({
		{ -350, 28, -4, 1 },
		{ -340, 28, 8, 1 },
		{ -286, 28, -10, 2 },
		{ -270, 28, 3, 2 },
		{ -313, 42, 6, 1 },
		{ -330, 42, 25, 1 },
		{ -243, 56, -5, 2 },
		{ -210, 28, 11, 2 },
		{ -292, 42, -25, 2 },
	}),
	far = true,
}

return { now = NOW, ["1"] = RING, ["2"] = METRO, ["3"] = GIANTS } :: { [string]: Layout }
