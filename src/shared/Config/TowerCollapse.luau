--!strict
-- Every number of a tower coming down (TESSUM so far). Plain values only, so the Lune tools and tests load it.
-- Times are seconds after the last support breaks (T); places are studs in the city's own space.

export type West = {
	low: number,
	high: number,
	tear: number,
	strike: number,
	x: number,
	floor: number,
	angle: number,
}
export type East = { low: number, high: number, drop: number }

local west: { West } = {
	{ low = 86, high = 156, tear = 5.8, strike = 6.5, x = 78, floor = 30, angle = 80 },
	{ low = 156, high = 224, tear = 5.4, strike = 6.85, x = 34, floor = 30, angle = 86 },
	{ low = 224, high = 292, tear = 4.7, strike = 7.2, x = -4, floor = 32, angle = 93 },
	{ low = 292, high = 400, tear = 4.0, strike = 7.6, x = -34, floor = 40, angle = 102 },
}
-- `drop` is how far the blade has sunk when this band is crushed.
local east: { East } = {
	{ low = 86, high = 141, drop = 30 },
	{ low = 141, high = 196, drop = 85 },
	{ low = 196, high = 251, drop = 140 },
	{ low = 251, high = 400, drop = 195 },
}

return {
	-- What of the city belongs to the tower
	footprint = { x0 = 107, x1 = 229, z0 = -229, z1 = -107 }, -- balconies and fins stand proud of the walls
	stumpTop = 43, -- all below this stays: one storey, so the heap lies low
	bandFoot = 86, -- the blades fall from here; between stumpTop and this the storeys are crushed
	westEdge = 159, -- parts centred west of this go with the west blade
	blades = { west = { x0 = 126, x1 = 158 }, east = { x0 = 178, x1 = 210 } },
	middleZ = -168,

	-- West blade: leans about its west foot, then tears into bands, top first
	pivot = { x = 128, y = 86 },
	lean = 0.7, -- degrees per second squared
	west = west,

	-- East blade: sinks into itself and tilts
	eastStart = 4.2,
	eastGravity = 47,
	eastTilt = 10, -- degrees, reached when the last band goes
	eastPivot = { x = 194, y = 86 },
	east = east,

	crushAt = 5.0, -- the storeys between stumpTop and bandFoot go

	-- Chunks of one band, up and along (long faces, end faces, floors). Each is a cluster of `voxel`-sized cells,
	-- so its edges are stepped. Bands up to `brokenBands` break finest; the top ones keep some big pieces.
	wallChunks = { 3, 5 },
	wallChunksHigh = { 2, 3 },
	endChunks = { 2, 2 },
	floorChunks = { 3, 1 },
	brokenBands = 2,
	voxel = 10,
	maxPiece = 21, -- studs between the middles of a chunk's furthest parts; longer ones break again
	tooth = 5, -- width of one step of that break
	cellJitter = 3,
	-- Tears follow a jagged line: how far a strip of the cut sits above or below the band edge, along and across
	tearStrip = 12,
	tearAlong = { -7, 5, -2, 9, -8, 3, 7 },
	tearAcross = { -5, 4, -3 },

	-- Kept clear while the shards settle, both running along Z: a way through at street level and a ramp over
	ground = 28, -- the upper street the heap lies on
	lane = { x = -40, half = 9, high = 16 },
	ramp = { x = 8, half = 8, height = 13, reach = 46, top = 10 }, -- `top` is half the flat's length
	solidVolume = 22, -- cubic studs; smaller bits go into the dust
	seed = 41,

	-- Shatter recording. A shard is simulated at this share of its box: close to 1, so what is seen is what is solid
	colliderShare = 0.93,

	-- Small rubble thrown where a band strikes (client only, not solid)
	rubblePerBand = 26,
	rubbleAtCrush = 40, -- thrown from the crushed storeys, so they do not just vanish
	rubbleAtTear = 16, -- slabs, columns and strips trailing from each tear
	rubbleAtFoot = 260, -- medium and small chunks round the foot and in the gaps of the heap
	rubbleGravity = 90,

	-- Kill volume: what a body takes up around its root, and how far under resting rubble counts as pinned
	body = 1.5,
	pinned = 40,

	recordStep = 0.25,
	recordEnd = 17,

	-- Test supports: points of bullet damage each upright takes, and how many of a blade's four must go
	uprightHealth = 1200,
	uprightsNeeded = 3,
	secondBladeDelay = 4.2,

	-- Lamps left flickering on a falling blade: one window in this many
	flickerEvery = 5,

	-- Sounds (placeholders from Roblox's licensed library, not final) and camera shake
	sounds = {
		creak = "rbxassetid://9113969177",
		tear = "rbxassetid://9116893799",
		boom = "rbxassetid://9113169432",
		rumble = "rbxassetid://9119388384",
	},
	soundSpeed = 700, -- studs per second: a far boom comes late
	shakeStuds = 0.35,
	shakeDegrees = 0.6,
	shakeReach = 500, -- studs; no shake beyond

	-- Dust
	dustSpriteSize = 34,
	dustClearAt = 15,
	lampLights = 10, -- broken lamps that still give light while they fall
}
