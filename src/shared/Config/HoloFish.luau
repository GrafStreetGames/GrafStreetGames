--!strict
-- The holographic fish that swims round the plaza. Played by src/client/HoloFish, checked by tools/city/check/Fish.
-- Distances in studs, times in seconds, colours as RGB 0 to 255. Plain numbers only: Lune reads this file too.

local HoloFish = {}

HoloFish.period = 80 -- one lap; the clock is Workspace:GetServerTimeNow(), so every player sees the same fish
HoloFish.samples = 1200 -- equal steps of arc length the path is baked into at the start
HoloFish.bankSmooth = 15 -- samples either side that the curvature of the bank is averaged over

-- The path of the nose: x, y, z, speed (before the lap is fitted to the period), tuck (0 fins open, 1 folded).
-- High up it stays within |z| 50 and near y 99: above the shuttle lane (up to y 88) and inside the sky lanes (z 76).
HoloFish.points = {
	{ -94, 98, 0, 23, 0.4 }, -- over the west rim, the dive begins
	{ -52, 92, -2, 27, 0.6 },
	{ 3.7, 80, 0.7, 31, 0.9 }, -- through the projector light
	{ 33.8, 51, 2.3, 31, 1 }, -- under the loop shuttles
	{ 59.5, 47.4, 20, 27, 1 },
	{ 60.7, 41.8, 44.3, 24, 1 }, -- into the south-east gap
	{ 36.9, 23.7, 61.4, 23, 1 },
	{ -10.6, 14.9, 73.8, 22, 1 },
	{ -21.3, 14.7, 52.7, 20, 1 }, -- between the columns
	{ -19.1, 14.1, 25, 19, 1 },
	{ -23.7, 15, -23.7, 19, 0.65 }, -- a lap round the central column
	{ 18, 13.5, -34.8, 19, 0.65 },
	{ 28, 14.4, 29, 20, 0.65 },
	{ -15, 14.5, 34, 21, 0.75 },
	{ -29, 13.8, -7, 22, 0.9 },
	{ -55.5, 14.4, -24.1, 25, 1 },
	{ -55.5, 26, -45.5, 30, 1 }, -- the breach: steeply up through the north-west gap, away from the ring
	{ -61, 41, -55, 34, 1 },
	{ -70, 54, -69, 34, 0.9 },
	{ -66, 70, -78, 32, 0.75 },
	{ -52, 85, -62, 30, 0.6 },
	{ -28, 99.3, -36, 27, 0.3 },
	{ 24, 99, -44, 26, 0.3 }, -- past TESSUM
	{ 82, 99, -38, 25, 0.3 },
	{ 108, 99, -6, 25, 0.3 },
	{ 90, 99, 34, 25, 0.3 },
	{ 40, 99, 45, 26, 0.3 },
	{ -26, 99, 45, 26, 0.3 },
	{ -84, 99, 36, 25, 0.3 },
	{ -108, 99, 2, 24, 0.3 },
	{ -84, 99, -34, 23, 0.3 },
	{ -30, 99, -43, 22, 0.3 },
	{ 34, 99, -40, 21, 0.3 },
	{ 70, 99, -12, 20, 0.3 },
	{ 62, 99, 28, 20, 0.3 },
	{ 20, 99, 43, 20, 0.3 },
	{ -36, 99, 43, 21, 0.3 },
	{ -76, 99, 40, 22, 0.3 },
	{ -101, 99, 22, 22, 0.35 },
}

HoloFish.segment = 3.2 -- length of one spine segment
HoloFish.frames = 25 -- spine frames: 18 carry the body, the rest the tail
HoloFish.length = 77
HoloFish.swell = 0.3 -- the body is this much wider and deeper in the open than folded for a gap
-- 18 body segments, nose to peduncle: half width, top, bottom (from the spine), skyline height of the back above it.
HoloFish.body = {
	{ 2.4, 2.4, -0.6, 0.8 },
	{ 3.3, 3.9, -1.2, 1.5 },
	{ 3.8, 4.8, -2.0, 2.0 },
	{ 4.1, 5.3, -4.4, 2.5 },
	{ 4.2, 5.6, -5.0, 1.5 },
	{ 4.2, 5.8, -5.2, 3.0 },
	{ 4.2, 5.8, -5.2, 3.0 },
	{ 4.1, 5.6, -5.1, 2.0 },
	{ 3.9, 5.3, -4.8, 1.5 },
	{ 3.7, 4.9, -4.4, 2.5 },
	{ 3.4, 4.5, -4.0, 2.0 },
	{ 3.0, 4.1, -3.5, 1.0 },
	{ 2.6, 3.6, -3.0, 1.5 },
	{ 2.2, 3.1, -2.5, 1.0 },
	{ 1.8, 2.6, -2.1, 0.5 },
	{ 1.5, 2.3, -1.9, 0.8 },
	{ 1.3, 2.1, -1.7, 0.3 },
	{ 1.2, 2.0, -1.6, 0.5 },
}
HoloFish.windows = { 5, 6, 7, 9, 10, 12 } -- body segments (nose is 0) with a row of lit windows
HoloFish.sail = { 3.5, 6, 8, 9, 8.5, 7.5, 6, 4.5, 3 } -- column heights on segments 4 to 12
-- The tail fan, one column a spine frame: top, bottom (down), and the notch above and below the spine.
HoloFish.tail = {
	{ 3.5, 2.5, 0, 0 },
	{ 5.5, 4, 0, 0 },
	{ 8, 5.5, 1.5, 1 },
	{ 10.5, 7, 3.5, 2.2 },
	{ 13, 8.5, 6.5, 4 },
	{ 15, 10, 10, 6.5 },
}

-- Neon colour and transparency of every surface, tuned in daylight; brighter values burn out to white.
HoloFish.looks = {
	back = { rgb = { 4, 50, 66 }, clear = 0.18 }, -- the dark core that holds the outline against the sky
	flank = { rgb = { 10, 118, 136 }, clear = 0.3 },
	belly = { rgb = { 52, 128, 132 }, clear = 0.36 },
	fin = { rgb = { 172, 68, 8 }, clear = 0.26 },
	edge = { rgb = { 128, 214, 222 }, clear = 0 }, -- opaque: see-through parts vanish behind a shop's glass
	finEdge = { rgb = { 238, 128, 40 }, clear = 0 },
	window = { rgb = { 140, 180, 176 }, clear = 0 },
	eye = { rgb = { 4, 14, 20 }, clear = 0 },
} :: { [string]: { rgb: { number }, clear: number } }

-- Sideways swimming wave, x from 0 at the nose to 1 at the tail: (base + gain * x^power) * (1 - tuckLoss * tuck).
HoloFish.wave = { base = 0.5, gain = 4.5, power = 1.6, tuckLoss = 0.5, rate = 0.45, long = 64 }
HoloFish.fins = { late = 0.35, beatRate = 0.22, beat = math.rad(16) } -- fins follow the body late; wings beat
HoloFish.bank = { per = 45, most = 0.5, tuckLoss = 0.8 } -- roll = curvature * speed^2 / per

HoloFish.trail = { count = 24, long = 60, size = 0.95, last = 0.2, drift = 2.5 }
-- Small followers: how far behind the tail, and to the side and above (times 1 - tuck).
HoloFish.followers = { { 6, 14, 0 }, { 12, -16, -3 }, { 18, 8, 4 } }
-- The 9-stud echo that circles in the projector's light while the fish is away.
HoloFish.echo = { y = 74, radius = 5, turn = 12, gone = 78, back = 8, fade = 2 }

HoloFish.light = { rgb = { 110, 210, 230 }, range = 36, bright = 0.8, low = 1.6, below = 40, frame = 8 }
HoloFish.scan = { every = 5, wide = 3, gain = 1.35 } -- a brightness step running nose to tail, edges and windows only
HoloFish.flicker = { every = 23, long = 0.35, slip = 0.8, segments = 3, fade = 0.4 }
HoloFish.ripple = { reach = 10, push = 0.8, long = 0.6, most = 4, near = 6, range = 600 }
-- Fairness: low or close to the camera the fish turns into an outline. Its edges thin further from `within` studs
-- down to `closest`; the body keeps a faint fill while the whole fish is further than `within`.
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
}

HoloFish.rate = 30 -- poses a second; the frames between two are blended
HoloFish.near = 260 -- every frame within this
HoloFish.mid = 600 -- 30 Hz up to here, 15 Hz beyond it or behind the camera
HoloFish.writes = 60 -- most colour or transparency writes a frame
HoloFish.step = 0.05 -- smaller changes are not written
HoloFish.resize = 0.25 -- a fin is resized once its length has changed by this much
HoloFish.lowQuality = 3 -- graphics quality at or below this: no trail or followers, 30 Hz

return HoloFish
