--!strict
-- The holographic fish that swims round the plaza. Played by src/client/HoloFish, checked by tools/city/check/Fish.
-- Distances in studs, times in seconds, colours as RGB 0 to 255. Plain numbers only: Lune reads this file too.

local HoloFish = {}

HoloFish.period = 80 -- one lap; the clock is Workspace:GetServerTimeNow(), so every player sees the same fish
HoloFish.samples = 1200 -- equal steps of arc length the path is baked into at the start
HoloFish.bankSmooth = 15 -- samples either side that the curvature of the bank is averaged over

-- The path of the nose: x, y, z, speed (before the lap is fitted to the period), tuck (0 fins open, 1 folded).
HoloFish.points = {
	{ -99, 121, 4, 24, 0.1 }, -- over the west rim, the dive begins
	{ -52, 108, -2, 27, 0.5 },
	{ 3.7, 84.9, 0.7, 31, 0.9 }, -- through the projector light
	{ 33.8, 52.5, 2.3, 31, 1 }, -- under the loop shuttles
	{ 59.5, 47.6, 20, 27, 1 },
	{ 60.7, 41.8, 44.3, 24, 1 }, -- into the south-east gap
	{ 36.9, 23.7, 61.4, 23, 1 },
	{ -10.6, 14.9, 73.8, 22, 1 },
	{ -21.3, 14.7, 52.7, 20, 1 }, -- between the columns
	{ -19.1, 14.1, 25, 19, 1 },
	{ -23.7, 15, -23.7, 19, 0.7 }, -- a lap round the central column
	{ 18, 13.5, -34.8, 19, 0.7 },
	{ 28, 14.4, 29, 20, 0.7 },
	{ -14, 14.5, 31.7, 21, 0.8 },
	{ -29, 13.8, -7, 22, 0.95 },
	{ -55.5, 14.4, -24.1, 23, 1 },
	{ -56.4, 25.9, -46.8, 24, 1 }, -- north-west gap
	{ -23.5, 37, -68.4, 26, 1 },
	{ -8, 45.9, -75.4, 28, 1 },
	{ 49.4, 53.5, -91.1, 29, 1 },
	{ 68, 78, -107, 28, 0.2 },
	{ 112, 103, -104, 24, 0 }, -- along the TESSUM front
	{ 146, 115, -72, 24, 0 },
	{ 140, 121, 20, 25, 0 },
	{ 62, 124, 92, 26, 0 },
	{ -34, 126, 104, 26, 0 },
	{ -108, 130, 52, 25, 0 },
	{ -104, 136, -46, 24, 0 },
	{ -38, 142, -88, 23, 0 },
	{ 44, 146, -58, 21, 0 },
	{ 60, 146, 14, 20, 0 },
	{ 10, 143, 60, 20, 0 },
	{ -66, 138, 68, 20, 0 },
	{ -116, 131, 38, 21, 0 },
}

HoloFish.segment = 3.5 -- length of one spine segment
HoloFish.frames = 25 -- spine frames: 18 carry the body, the rest the tail
HoloFish.length = 84
-- 18 body segments, nose to peduncle: half width, top, bottom (from the spine), skyline height of the back above it.
HoloFish.body = {
	{ 1.6, 1.5, -1.6, 0.5 },
	{ 2.6, 2.8, -2.6, 1.5 },
	{ 3.3, 3.8, -3.4, 1.5 },
	{ 3.8, 4.6, -4.2, 2.5 },
	{ 4.0, 5.2, -4.8, 1.0 },
	{ 4.0, 5.5, -5.0, 3.0 },
	{ 4.0, 5.5, -5.0, 3.0 },
	{ 4.0, 5.4, -5.0, 1.5 },
	{ 3.8, 5.2, -4.8, 0.5 },
	{ 3.6, 4.9, -4.4, 2.5 },
	{ 3.3, 4.5, -4.0, 2.5 },
	{ 3.0, 4.1, -3.5, 0.5 },
	{ 2.6, 3.6, -3.0, 1.5 },
	{ 2.2, 3.1, -2.5, 1.5 },
	{ 1.8, 2.6, -2.1, 0 },
	{ 1.5, 2.2, -1.8, 1.0 },
	{ 1.2, 1.9, -1.5, 0 },
	{ 1.0, 1.7, -1.3, 0.5 },
}
HoloFish.windows = { 3, 5, 6, 7, 9, 10, 12, 13 } -- body segments (nose is 0) with rows of lit windows
HoloFish.sail = { 5.5, 9.5, 12.5, 14, 12.5, 10.5, 8, 6, 4 } -- slat heights on segments 4 to 12

-- Neon colour and transparency of every surface, tuned in daylight; brighter values burn out to white.
HoloFish.looks = {
	flank = { rgb = { 138, 120, 20 }, clear = 0.48 },
	belly = { rgb = { 116, 128, 40 }, clear = 0.48 },
	back = { rgb = { 8, 92, 96 }, clear = 0.4 },
	edge = { rgb = { 196, 206, 150 }, clear = 0 }, -- opaque: see-through parts vanish behind a shop's glass
	window = { rgb = { 230, 214, 150 }, clear = 0 },
	eye = { rgb = { 10, 40, 44 }, clear = 0 },
} :: { [string]: { rgb: { number }, clear: number } }

-- Sideways swimming wave, x from 0 at the nose to 1 at the tail: (base + gain * x^power) * (1 - tuckLoss * tuck).
HoloFish.wave = { base = 0.5, gain = 4.5, power = 1.6, tuckLoss = 0.85, rate = 0.45, long = 64 }
HoloFish.fins = { late = 0.35, beatRate = 0.22, beat = math.rad(16) } -- fins follow the body late; wings beat
HoloFish.bank = { per = 45, most = 0.5, tuckLoss = 0.8 } -- roll = curvature * speed^2 / per

HoloFish.trail = { count = 24, long = 65, size = 0.95, last = 0.2, drift = 2.5 }
-- Small followers: how far behind the tail, and to the side and above (times 1 - tuck).
HoloFish.followers = { { 6, 14, 4 }, { 12, -16, -3 }, { 18, 5, 17 } }
-- The 9-stud echo that circles in the projector's light while the fish is away.
HoloFish.echo = { y = 74, radius = 5, turn = 12, gone = 78, back = 8, fade = 2 }

HoloFish.light = { rgb = { 226, 214, 110 }, range = 36, bright = 0.8, low = 1.6, below = 40, frame = 8 }
HoloFish.scan = { every = 5, wide = 3, gain = 1.35 } -- a brightness step running nose to tail, edges and windows only
HoloFish.flicker = { every = 23, long = 0.35, slip = 0.8, segments = 3, fade = 0.4 }
HoloFish.ripple = { reach = 10, push = 0.8, long = 0.6, most = 4, near = 6, range = 600 }
-- Fairness: low or close to the camera the fish turns into a line drawing.
HoloFish.fair = { below = 60, within = 45, body = 0.92, edge = 0.6, dim = 0.8, over = 0.4 }

HoloFish.near = 260 -- every frame within this
HoloFish.mid = 600 -- 30 Hz up to here, 15 Hz beyond it or behind the camera
HoloFish.writes = 60 -- most colour or transparency writes a frame
HoloFish.step = 0.05 -- smaller changes are not written
HoloFish.resize = 0.25 -- a fin is resized once its length has changed by this much
HoloFish.lowQuality = 3 -- graphics quality at or below this: no trail or followers, 30 Hz

return HoloFish
