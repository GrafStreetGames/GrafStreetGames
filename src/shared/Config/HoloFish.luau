--!strict
-- The two holographic fish over the plaza. Played by src/client/HoloFish, checked by tools/city/check/Fish.
-- Distances in studs, times in seconds, colours as RGB 0 to 255. Plain numbers only: Lune reads this file too.
-- `cinder` is warm and almost solid, `rime` is ice blue and see-through (names never shown).

local HoloFish = {}

-- The clock is Workspace:GetServerTimeNow() % wrap, so every player sees the same fish. `wrap` is a whole number of
-- both laps and of both sway waves, so nothing jumps when it turns over.
HoloFish.wrap = 51200

-- A point of a path: x, y, z, speed (before the lap is fitted to the period), tuck (0 full size, 1 folded for a gap).
-- The second half of a ring is the first turned by 180 degrees, so that both teams see the same.
local function ring(first: { { number } }): { { number } }
	local out = table.clone(first)
	for _, p in first do
		table.insert(out, { -p[1], p[2], -p[3], p[4], p[5] })
	end
	return out
end

-- The outer ring, Cinder's, swum the same way round as the inner one so that the two are often in one view.
local outer = ring({
	{ 0, 88, -90, 9.5, 0 },
	{ -42, 90, -87, 9.5, 0 },
	{ -72, 102, -70, 9.5, 0 },
	{ -91, 104, -40, 9.5, 0 },
	{ -96, 104, 0, 9.5, 0 },
	{ -91, 104, 36, 9.5, 0 },
	{ -72, 102, 69, 9.5, 0 },
	{ -42, 90, 87, 9.5, 0 },
})
-- The inner ring, Rime's.
local inner = ring({
	{ 0, 103, -46, 8, 0 },
	{ -50, 105, -46, 8, 0 },
	{ -84, 109, -30, 8, 0 },
	{ -98, 108, 0, 8, 0 },
	{ -84, 106, 30, 8, 0 },
	{ -50, 103, 46, 8, 0 },
})

-- Rime's whole cycle: six laps of the inner ring, then a dive that takes the time of two.
local deep = {}
for _ = 1, 6 do
	for _, p in inner do
		table.insert(deep, p)
	end
end
for _, p in
	{
		inner[1],
		inner[2],
		{ -86, 106, -30, 8, 0.35 },
		{ -94, 104, 2, 9, 0.8 }, -- over the west rim, the dive begins
		{ -52, 92, -1, 10, 0.95 },
		{ 3.7, 82, 0.7, 10, 0.9 }, -- through the projector light
		{ 33.8, 51, 2.3, 11, 1 }, -- under the loop shuttles
		{ 59.5, 47.4, 20, 11.27, 1 },
		{ 60.7, 41.8, 44.3, 11, 1 }, -- into the south-east gap
		{ 36.9, 23.7, 61.4, 11.27, 1 },
		{ -10.6, 14.9, 73.8, 11.27, 1 },
		{ -21.3, 14.7, 52.7, 11, 1 }, -- between the columns
		{ -19.1, 14.1, 25, 11.27, 1 },
		{ -23.7, 15, -23.7, 11, 1 }, -- a lap round the central column
		{ 18, 13.5, -34.8, 11.27, 1 },
		{ 28, 14.4, 29, 11.27, 1 },
		{ -15, 14.5, 34, 11.27, 1 },
		{ -29, 13.8, -7, 11.27, 1 },
		{ -55.5, 14.4, -24.1, 11.27, 1 },
		{ -55.5, 26, -45.5, 12, 1 }, -- steeply up through the north-west gap
		{ -61, 41, -55, 12.32, 1 },
		{ -70, 54, -69, 12, 0.9 },
		{ -67, 71, -80, 11, 0.75 },
		{ -52, 92, -66, 10, 0.85 },
		{ -30, 102, -43, 9, 0.75 },
		{ 12, 104, 0, 8, 0.4 },
		{ 50, 107, 18, 8, 0 },
		{ 84, 108, 26, 8, 0 },
		{ 98, 108, 0, 8, 0 },
		{ 84, 106, -30, 8, 0 },
		{ 50, 105, -46, 8, 0 },
	}
do
	table.insert(deep, p)
end

export type Look = { rgb: { number }, clear: number }
-- A fan of strands: from `root` to `rootLast` and `tip` to `tipLast`, each {x, y, behind the nose}. `both` mirrors it to
-- the other side; `weave` moves every other tip to the other side; `sway` is the share of the full tail sway.
export type Fan = {
	count: number,
	root: { number },
	rootLast: { number },
	tip: { number },
	tipLast: { number },
	sway: number,
	both: boolean?,
	weave: number?,
}

-- A solid block that is not a segment: jaw, sail, tail fin. `d0` to `d1` behind the nose, `y0` to `y1` from the spine,
-- `wide` across, `x` to the side. `line` 1 draws a bright line along its top, -1 along its bottom.
export type Block = {
	d0: number,
	d1: number,
	y0: number,
	y1: number,
	wide: number,
	look: string,
	line: number?,
}

local function fish(
	path: any,
	lead: number,
	segment: number,
	body: { { number } },
	looks: { [string]: Look },
	strand: { { number } },
	blocks: { Block },
	fans: { Fan }
)
	return {
		path = path,
		lead = lead, -- seconds this fish is ahead on the clock
		segment = segment,
		-- Nose to tail: half width, top, bottom (from the spine). Read by Path and Body with the tables below.
		body = body,
		looks = looks, -- flank (see-through), back (deep), belly (pale), edge (the thin bright outline), fin
		strand = strand, -- root colour, tip colour
		blocks = blocks,
		fans = fans,
		wave = { base = 0.3, gain = 2.2, power = 1.6, rate = 0.22, long = 90, tuckLoss = 0.5 },
		bank = { per = 45, most = 0.4, tuckLoss = 0.8 }, -- roll = curvature * speed^2 / per
	}
end

local cinder = fish(
	{ points = outer, period = 64, samples = 1200, bankSmooth = 10 },
	12,
	5.2,
	{
		{ 3.6, 2.8, -1.4 }, -- snout over the set-back lower jaw
		{ 5.6, 6.2, -6 },
		{ 6.6, 8.4, -9.5 },
		{ 6.8, 9.2, -10.5 }, -- the deep belly
		{ 6, 8.4, -9 },
		{ 4.2, 5.8, -6 },
		{ 2.2, 3, -2.8 },
		{ 1.2, 1.8, -1.8 }, -- the narrow tail root
	},
	-- Green stays low: orange Neon burns to yellow.
	{
		flank = { rgb = { 104, 14, 6 }, clear = 0.58 },
		back = { rgb = { 76, 6, 12 }, clear = 0.32 },
		belly = { rgb = { 176, 82, 54 }, clear = 0.48 },
		edge = { rgb = { 255, 108, 56 }, clear = 0 },
		fin = { rgb = { 124, 22, 8 }, clear = 0.52 },
	},
	{ { 255, 96, 44 }, { 255, 160, 96 } },
	{
		{ d0 = 2, d1 = 5.2, y0 = -4.8, y1 = -2.6, wide = 6, look = "belly", line = -1 }, -- lower jaw
		-- the dorsal sail
		{ d0 = 13, d1 = 19, y0 = 8.4, y1 = 12, wide = 1.2, look = "fin", line = 1 },
		{ d0 = 19, d1 = 25, y0 = 8, y1 = 15.5, wide = 1.2, look = "fin", line = 1 },
		{ d0 = 25, d1 = 30, y0 = 6, y1 = 13, wide = 1.2, look = "fin", line = 1 },
		-- the split tail fin
		{ d0 = 40.5, d1 = 45, y0 = 0.3, y1 = 6.5, wide = 1.4, look = "fin", line = 1 },
		{ d0 = 45, d1 = 50, y0 = 3.5, y1 = 12, wide = 1.2, look = "fin", line = 1 },
		{ d0 = 40.5, d1 = 44.5, y0 = -5.5, y1 = -0.3, wide = 1.4, look = "fin", line = -1 },
		{ d0 = 44.5, d1 = 48.5, y0 = -10, y1 = -3, wide = 1.2, look = "fin", line = -1 },
	},
	{
		-- tail, an upright fork
		{
			count = 8,
			root = { 0, 4.5, 49.6 },
			rootLast = { 0, 11.5, 49.6 },
			tip = { 0, 3, 73.6 },
			tipLast = { 0, 15, 87.6 },
			sway = 1,
			weave = 3,
		},
		{
			count = 8,
			root = { 0, -3.5, 48.2 },
			rootLast = { 0, -9.5, 48.2 },
			tip = { 0, -3, 71.6 },
			tipLast = { 0, -12, 83.6 },
			sway = 1,
			weave = 3,
		},
		-- dorsal
		{
			count = 8,
			root = { 0, 14.5, 22 },
			rootLast = { 0, 11, 29.8 },
			tip = { 0, 16, 36 },
			tipLast = { 0, 10.2, 60.2 },
			sway = 0.5,
		},
		-- side and belly fins
		{
			count = 3,
			root = { 6, -6, 13 },
			rootLast = { 6, -6, 16.6 },
			tip = { 11, -13.5, 24 },
			tipLast = { 9, -10, 40 },
			sway = 0.5,
			both = true,
		},
		{
			count = 3,
			root = { 2, -6.5, 27 },
			rootLast = { 2, -5.5, 29.4 },
			tip = { 5, -13, 38 },
			tipLast = { 5, -9, 46 },
			sway = 0.5,
			both = true,
		},
	}
)
-- Rime is Cinder's equal in size: a flatter, wider head and a tail splayed as an X.
local rime = fish({ points = deep, period = 512, samples = 8000, bankSmooth = 10 }, 0, 5.6, {
	{ 5.4, 2.4, -2 },
	{ 7.4, 5.2, -6 },
	{ 8.4, 7.8, -8.6 },
	{ 8.4, 9, -9.6 },
	{ 7.6, 8.2, -8.4 },
	{ 5.4, 6, -6 },
	{ 3, 3.4, -3 },
	{ 1.5, 2, -2 },
}, {
	flank = { rgb = { 14, 72, 178 }, clear = 0.55 },
	back = { rgb = { 8, 36, 116 }, clear = 0.3 },
	belly = { rgb = { 66, 132, 204 }, clear = 0.52 },
	edge = { rgb = { 140, 208, 246 }, clear = 0.05 },
	fin = { rgb = { 20, 96, 192 }, clear = 0.4 },
}, { { 112, 190, 232 }, { 30, 104, 214 } }, {
	{ d0 = 2.4, d1 = 6, y0 = -5, y1 = -3, wide = 8.6, look = "belly", line = -1 },
	{ d0 = 17, d1 = 24, y0 = 8, y1 = 12, wide = 1.2, look = "fin", line = 1 },
	{ d0 = 24, d1 = 31, y0 = 7, y1 = 14, wide = 1.2, look = "fin", line = 1 },
	{ d0 = 44, d1 = 49, y0 = 0.3, y1 = 6, wide = 2.4, look = "fin", line = 1 },
	{ d0 = 49, d1 = 53.5, y0 = 3, y1 = 10.5, wide = 4.4, look = "fin", line = 1 },
	{ d0 = 44, d1 = 49, y0 = -5.4, y1 = -0.3, wide = 2.4, look = "fin", line = -1 },
	{ d0 = 49, d1 = 53.5, y0 = -9.5, y1 = -3, wide = 4.4, look = "fin", line = -1 },
}, {
	-- tail, splayed as an X so that it is a fish from below too
	{
		count = 5,
		root = { 2, 4, 53 },
		rootLast = { 2, 10, 53 },
		tip = { 5, 5, 80 },
		tipLast = { 15, 15.5, 97 },
		sway = 1,
		both = true,
	},
	{
		count = 5,
		root = { 2, -3.5, 53 },
		rootLast = { 2, -9, 53 },
		tip = { 5, -4, 78 },
		tipLast = { 15, -13, 92 },
		sway = 1,
		both = true,
	},
	{
		count = 6,
		root = { 0, 13.5, 26 },
		rootLast = { 0, 12, 31 },
		tip = { 0, 16.5, 42 },
		tipLast = { 0, 10, 68 },
		sway = 0.5,
	},
	{
		count = 6,
		root = { 8, -4, 13 },
		rootLast = { 8, -4, 19 },
		tip = { 23, -13, 32 },
		tipLast = { 14, -5, 62 },
		sway = 0.5,
		both = true,
	},
})
HoloFish.fish = { cinder = cinder, rime = rime }
-- With reduced motion Rime keeps to its ring and does not dive.
HoloFish.calmPath = { points = inner, period = 64, samples = 1200, bankSmooth = 10 }
HoloFish.order = { "cinder", "rime" }

HoloFish.eye =
	{ segment = 2, y = 1.6, size = 2.2, pupil = 1.5, rgb = { 214, 222, 216 }, dark = { 14, 10, 12 } }
HoloFish.cap = { thick = 2.6, small = 0.9, tall = 6, width = 0.7 } -- the back and belly slabs
HoloFish.line = 0.4 -- thickness of the bright outline
HoloFish.scan = { at = 0.38, high = 0.2, clear = 0.5 } -- one faint line along each flank, at this share of its height
HoloFish.shrink = 0.56 -- folded for a gap a fish is this much smaller
HoloFish.fold = 5 -- and its strands keep this close to the spine

HoloFish.tips = {
	group = 3, -- most strands whose tips share one carrier part
	side = 5, -- tail sway, the outer fans up to `more` further
	more = 2,
	heave = 3,
	rate = 0.13,
	late = 0.9,
	phase = 0.25, -- radians a strand
	top = 17, -- no tip goes further above or below the spine than this
	bottom = -14,
	curve = 0.35, -- of a strand's length, where the root and the tip aim
	bulge = 0.55, -- of the way out, at the first control point
}
HoloFish.beam = {
	width0 = 1.9,
	width1 = 0.35,
	segments = 12,
	lowSegments = 6,
	emission = 0.3,
	brightness = 1,
	clear = { 0.1, 0.3, 0.95 }, -- root, middle, tip
}

HoloFish.night = 0.7 -- colours below `light.below` are dimmed to this
HoloFish.light = { rgb = { 120, 205, 240 }, range = 36, bright = 0.8, below = 60, segment = 4 } -- Rime, below only
HoloFish.ripple = { reach = 10, push = 0.8, long = 0.6, most = 4, near = 8, range = 600 }
-- Fairness: low or close to the camera a fish turns into a faint outline. Its rims thin further from `within` studs
-- down to `closest`; the flanks keep a faint fill while the whole fish is further than `within`.
HoloFish.fair = {
	below = 60,
	within = 45,
	closest = 25,
	body = 0.93,
	fill = 0.8,
	edge = 0.15,
	edgeClosest = 0.9,
	dim = 0.8,
	over = 0.4,
	strands = 0.75, -- of a strand's opacity taken away in the faintest of 5 steps
}

HoloFish.rate = 30 -- poses a second; the frames between two are blended
HoloFish.near = 260 -- every frame within this
HoloFish.mid = 600 -- 30 Hz up to here, 15 Hz beyond it or behind the camera
HoloFish.writes = 60 -- most colour or transparency writes a frame
HoloFish.step = 0.05 -- smaller changes are not written
HoloFish.resize = 0.25 -- a slab is resized once it has changed by this much
HoloFish.lowQuality = 3 -- graphics quality at or below this: half the strands, fewer segments, 15 Hz

return HoloFish
