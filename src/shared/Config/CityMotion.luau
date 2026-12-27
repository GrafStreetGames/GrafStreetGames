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
CityMotion.paths = {} :: { [string]: { points: { { number } }, y: number, corner: number } }

-- States for `stage`, in seconds. All clients see the same state at the same time.
CityMotion.cycles = {
	hologram = { 26, 18, 22, 10 },
} :: { [string]: { number } }
CityMotion.stageFade = 1.6 -- seconds to appear and to vanish

CityMotion.range = 420 -- default Range
CityMotion.near = 160 -- closer than this: every frame
CityMotion.farStep = 3 -- farther away, or behind the camera: every third frame
CityMotion.behind = 60 -- things behind the camera count as far from here on
CityMotion.partsPerFrame = 500 -- moving stops here and goes on with the next group in the next frame
CityMotion.lightsPerFrame = 120 -- the same for parts, lights and screens that change their brightness

return CityMotion
