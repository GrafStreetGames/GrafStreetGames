--!strict
-- Ambient motion of the city: what each kind of motion can do, its default values, and the work limit.
-- Plain data, because the bake (tools/city/motion.luau) and the tests read it too.
--
-- In the map a moving group is a Model with the tag "CityMotion" and these attributes:
--   Motion  kinds in order, separated by commas: "spin,bob"
--   Pivot   CFrame of its axes in the world: things spin around its Y, rise along its Y and sway around its Z
--   Phase   seconds added to the clock, so that neighbours differ
--   Range   studs from the camera beyond which it stands still
-- and one attribute per value below, kind first: spinSeconds, liftWait, stageShow.

local CityMotion = {}

CityMotion.tag = "CityMotion"

CityMotion.kinds = {
	-- Turns around Y. A negative time turns the other way. Step in degrees makes it tick instead of glide.
	spin = { Seconds = 24, Step = 0 },
	bob = { Studs = 1, Seconds = 7 },
	-- Leans to and fro in the wind. The pivot is the foot.
	sway = { Degrees = 2, Seconds = 6 },
	-- Follows a path of the table below. The pivot must be the pose at distance `At`. Cosmetic things only.
	travel = { Path = "", At = 0, Speed = 28 },
	-- Rides up by `Studs`, waits, rides back, waits.
	lift = { Studs = 40, Seconds = 9, Wait = 4 },
	-- Light that fails for a moment now and then. Quiet is the time between two failures.
	flicker = { Dim = 0.15, Quiet = 7 },
	-- Falls by `Studs` from the pivot, faster and faster, and starts again: a drip.
	drop = { Studs = 8, Seconds = 2 },
	-- The parts run outward from the pivot in the level plane, to `Scale` times their baked distance: a ripple.
	ripple = { Scale = 3, Seconds = 2 },
	-- Carried along the pivot's X by `Studs` and back to the start: goods on a belt. Hide both ends.
	slide = { Studs = 6, Seconds = 6 },
	-- Light that fades out over the time, for a ripple.
	wane = { Seconds = 2 },
	-- Lit from `At` for `For` (shares of the time), `Dim` otherwise: strokes of a sign, lamps round a rim.
	chase = { Seconds = 4, At = 0, For = 0.5, Dim = 0.12 },
	-- Light that breathes.
	pulse = { Dim = 0.45, Seconds = 5 },
	-- Moves Texture children in studs a second, and every Frame called "Strip" by that share of its height.
	scroll = { U = 0, V = 0.1 },
	-- Shows the children of a SurfaceGui called "Picture 1", "Picture 2", ... in turn.
	pictures = { Seconds = 9 },
	-- Seen only in some states of a cycle of the table below: Show = "1,3".
	stage = { Cycle = "", Show = "1" },
} :: { [string]: { [string]: number | string } }

-- Lanes for `travel`: corners as {x, z}; from the last corner it starts again at the first, so hide both ends.
-- Never through fighting space: under the promenade only above y 18 or outside the walls.
CityMotion.paths = {
	-- Deep in the rift, below all fighting: a narrow round in one closed stretch of the trench, between two bridges.
	underRiftEast = {
		points = {
			{ 152, 49 },
			{ 147, 63 },
			{ 141, 75 },
			{ 150, 80 },
			{ 156, 66 },
			{ 162, 53 },
			{ 152, 49 },
		},
		y = -34,
		corner = 4,
	},
	underRiftWest = {
		points = {
			{ -152, -49 },
			{ -147, -63 },
			{ -141, -75 },
			{ -150, -80 },
			{ -156, -66 },
			{ -162, -53 },
			{ -152, -49 },
		},
		y = -38,
		corner = 4,
	},
} :: { [string]: { points: { { number } }, y: number, corner: number } }

-- Flights of the delivery pods under the promenade, swept clear of the map (north half; the loop below adds the same
-- turned half round for the south).
local twins: { [string]: { number } } = {
	-- Over head height under the promenade.
	podOuter = { -186, -112, -166, 88, 20 },
	podInner = { -138, -112, -98, 88, 20 },
}
for name, box in twins do
	for _, turned in { 1, -1 } do
		local x0, z0, x1, z1 = box[1] * turned, box[2] * turned, box[3] * turned, box[4] * turned
		CityMotion.paths[name .. (if turned > 0 then "North" else "South")] = {
			points = { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 }, { x0, z0 } },
			y = box[5],
			corner = 1.5,
		}
	end
end

-- Slow changes of the whole place (src/client/CityMotion/Ambience).
CityMotion.ambience = {
	rate = 10, -- updates a second
	wind = 9,
	gustSeconds = 23,
	cover = 0.55,
	coverSwing = 0.08,
	cloudSeconds = 240,
	clock = 14.4,
	clockSwing = 0.12,
	sunSeconds = 600,
	lampsPerUpdate = 30,
	breath = 0.09, -- share of a lamp's brightness
	breathSeconds = 9,
}

-- Stronger wind for what the map's pieces hang or grow, by the name of the moving group: a wider swing, and a quick
-- rustle on top (a share of the swing). Baked values alone moved a crown by a sixth of a stud, which nobody saw.
CityMotion.gust = {
	tree = { swing = 2.6, rustle = 0.3 },
	awning = { swing = 2.4, rustle = 0.35 },
	banner = { swing = 2.6, rustle = 0.3 },
	flag = { swing = 2.4, rustle = 0.45 },
	vine = { swing = 1.7, rustle = 0.3 },
} :: { [string]: { swing: number, rustle: number } }

-- Screens with changing pictures: they change faster than baked, and a band of light runs across them.
CityMotion.screens = {
	pace = 0.45, -- of the baked seconds per picture
	sheenSeconds = 2.6,
	sheenWide = 0.18, -- share of the screen
	sheenRange = 260,
}

-- Delivery drones on the lanes the bake found clear above the streets (City/Motion/Drones).
CityMotion.drones = { range = 260, rotorSeconds = 0.22, bob = 0.35, near = 90 }

-- States for `stage`, in seconds. All clients see the same state at the same time.
CityMotion.cycles = {
	hologram = { 26, 18, 22, 10 },
} :: { [string]: { number } }
CityMotion.stageFade = 1.6 -- seconds to appear and to vanish

CityMotion.range = 420 -- default Range
CityMotion.near = 160 -- closer than this: every frame
CityMotion.farStep = 3 -- farther away, or behind the camera: every third frame
CityMotion.behind = 60 -- things behind the camera count as far from here on
CityMotion.partsPerFrame = 900 -- moving stops here and goes on with the next group in the next frame
CityMotion.nearParts = 600 -- of these, the most that the groups closer than `near` take before the far ones
CityMotion.lightsPerFrame = 120 -- the same for parts, lights and screens that change their brightness

return CityMotion
