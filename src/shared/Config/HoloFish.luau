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

local outer = ring({
	{ 0, 88, -90, 9.5, 0 },
	{ 42, 90, -87, 9.5, 0 },
	{ 72, 102, -70, 9.5, 0 },
	{ 91, 104, -40, 9.5, 0 },
	{ 96, 104, 0, 9.5, 0 },
	{ 91, 104, 36, 9.5, 0 },
	{ 72, 102, 69, 9.5, 0 },
	{ 42, 90, 87, 9.5, 0 },
})
-- The inner ring, swum the other way round.
local inner = ring({
	{ 0, 106, -46, 8, 0 },
	{ -50, 108, -46, 8, 0 },
	{ -84, 109, -30, 8, 0 },
	{ -98, 108, 0, 8, 0 },
	{ -84, 106, 30, 8, 0 },
	{ -50, 105, 46, 8, 0 },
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
		{ -86, 106, -30, 8, 0.1 },
		{ -94, 104, 2, 9, 0.45 }, -- over the west rim, the dive begins
		{ -52, 92, -1, 10, 0.6 },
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
		{ -52, 92, -66, 10, 0.5 },
		{ -30, 102, -43, 9, 0.3 },
		{ 12, 104, 0, 8, 0.1 },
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

local function fish(
	path: any,
	segment: number,
	body: { { number } },
	flank: Look,
	cap: Look,
	strand: { { number } },
	fans: { Fan }
)
	return {
		path = path,
		segment = segment,
		-- Nose to tail: half width, top, bottom (from the spine). Read by Path and Body with the tables below.
		body = body,
		looks = { flank = flank, cap = cap },
		strand = strand, -- root colour, tip colour
		fans = fans,
		wave = { base = 0.3, gain = 2.2, power = 1.6, rate = 0.22, long = 90, tuckLoss = 0.5 },
		bank = { per = 45, most = 0.4, tuckLoss = 0.8 }, -- roll = curvature * speed^2 / per
	}
end

local cinder = fish(
	{ points = outer, period = 64, samples = 1200, bankSmooth = 10 },
	5.2,
	{
		{ 3.5, 3.5, -3.5 },
		{ 5.2, 6.5, -5.5 },
		{ 6.2, 8.8, -7 },
		{ 6.5, 9.5, -7.5 },
		{ 6.2, 9, -7 },
		{ 5, 7, -5.5 },
		{ 3.4, 4.5, -3.5 },
		{ 2.4, 3, -2.5 },
	},
	-- Green stays low: orange Neon burns to yellow.
	{ rgb = { 170, 34, 14 }, clear = 0.08 },
	{ rgb = { 236, 84, 40 }, clear = 0 },
	{ { 255, 96, 44 }, { 255, 176, 104 } },
	{
		-- tail, an upright fork
		{
			count = 8,
			root = { 0, 0.3, 40.6 },
			rootLast = { 0, 2.3, 40.6 },
			tip = { 0, 3, 73.6 },
			tipLast = { 0, 15, 87.6 },
			sway = 1,
			weave = 3,
		},
		{
			count = 8,
			root = { 0, -0.3, 40.6 },
			rootLast = { 0, -2.1, 40.6 },
			tip = { 0, -3, 71.6 },
			tipLast = { 0, -12, 83.6 },
			sway = 1,
			weave = 3,
		},
		-- dorsal
		{
			count = 8,
			root = { 0, 8.8, 12 },
			rootLast = { 0, 7, 30.2 },
			tip = { 0, 16, 28 },
			tipLast = { 0, 10.2, 60.2 },
			sway = 0.5,
		},
		-- side and belly fins
		{
			count = 5,
			root = { 5.5, -4.5, 13 },
			rootLast = { 5.5, -4.5, 16.6 },
			tip = { 14, -13, 25 },
			tipLast = { 10, -7.6, 41 },
			sway = 0.5,
			both = true,
		},
		{
			count = 3,
			root = { 2, -5, 27 },
			rootLast = { 2, -5, 29.4 },
			tip = { 5, -13, 38 },
			tipLast = { 5, -9, 46 },
			sway = 0.5,
			both = true,
		},
	}
)
local rime = fish(
	{ points = deep, period = 512, samples = 8000, bankSmooth = 10 },
	4.6,
	{
		{ 4.5, 2.5, -3 },
		{ 6, 5, -5 },
		{ 7, 7, -6.5 },
		{ 7, 8, -7 },
		{ 6.5, 8, -6.5 },
		{ 5, 6.5, -5 },
		{ 3.5, 4.5, -3.2 },
		{ 2.2, 3, -2 },
	},
	{ rgb = { 30, 110, 165 }, clear = 0.65 },
	{ rgb = { 150, 218, 240 }, clear = 0.15 },
	{ { 170, 228, 250 }, { 70, 160, 235 } },
	{
		-- tail, splayed as an X so that it is a fish from below too
		{
			count = 5,
			root = { 1, 0.5, 35.8 },
			rootLast = { 1, 2, 35.8 },
			tip = { 4, 4, 66.8 },
			tipLast = { 13, 14, 80.8 },
			sway = 1,
			both = true,
		},
		{
			count = 5,
			root = { 1, -0.5, 35.8 },
			rootLast = { 1, -1.5, 35.8 },
			tip = { 4, -3, 64.8 },
			tipLast = { 13, -12, 76.8 },
			sway = 1,
			both = true,
		},
		{
			count = 6,
			root = { 0, 7.6, 14 },
			rootLast = { 0, 7.6, 27 },
			tip = { 0, 15, 32 },
			tipLast = { 0, 9, 57 },
			sway = 0.5,
		},
		{
			count = 6,
			root = { 6.5, -3, 11 },
			rootLast = { 6.5, -3, 16 },
			tip = { 19, -12, 27 },
			tipLast = { 11.5, -4, 52 },
			sway = 0.5,
			both = true,
		},
	}
)
HoloFish.fish = { cinder = cinder, rime = rime }
-- With reduced motion Rime keeps to its ring and does not dive.
HoloFish.calmPath = { points = inner, period = 64, samples = 1200, bankSmooth = 10 }
HoloFish.order = { "cinder", "rime" }

HoloFish.collar = { segment = 3, long = 1.6, rgb = { 255, 190, 130 }, clear = 0 } -- Cinder's only marking
HoloFish.eye =
	{ segment = 2, y = 1.3, size = 2.6, pupil = 1.3, rgb = { 235, 240, 235 }, dark = { 20, 14, 14 } }
HoloFish.cap = { thick = 2.4, small = 1.5, tall = 7, width = 0.62 } -- back and belly slabs: the bright rim
HoloFish.shrink = 0.45 -- folded for a gap a fish is this much smaller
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
	brightness = 1.2,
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
	fill = 0.85,
	edge = 0.6,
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
