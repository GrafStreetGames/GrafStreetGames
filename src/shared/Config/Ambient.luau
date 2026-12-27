--!strict
-- The moving city: lanes, vehicles, train, rain, blinking. Cosmetic only.
-- Plain numbers, because tools/look also reads this file: the baked scene and the live motion share it.

export type Lane = {
	-- Corners as {x, z}. A vehicle flies from the first to the last, then starts again.
	points: { { number } },
	y: number,
	corner: number,
	speed: number,
}
-- `at` is how far along the lane the baked vehicle stands. It must be on a straight piece.
export type Flight = { lane: string, at: number, design: string }

local Ambient = {}

Ambient.lanes = {
	canyonHigh = { points = { { 93, 330 }, { 93, -640 } }, y = 104, corner = 0, speed = 30 },
	-- The two lower canyon lanes swing around the bridge pier and between two towers.
	canyonMid = {
		points = {
			{ 91, -640 },
			{ 91, -222 },
			{ 98.3, -196 },
			{ 98.3, -150 },
			{ 87.5, -118 },
			{ 87.5, -88 },
			{ 95, -56 },
			{ 95, 330 },
		},
		y = 45,
		corner = 12,
		speed = 24,
	},
	canyonLow = {
		points = {
			{ 95, 330 },
			{ 95, -56 },
			{ 87.5, -88 },
			{ 87.5, -118 },
			{ 98.3, -150 },
			{ 98.3, -196 },
			{ 91, -222 },
			{ 91, -640 },
		},
		y = 19,
		corner = 12,
		speed = 27,
	},
	crossNorth = { points = { { -460, -212 }, { 460, -212 } }, y = 74, corner = 0, speed = 34 },
	plazaTurn = { points = { { -460, -75 }, { 50, -75 }, { 50, 185 } }, y = 72, corner = 30, speed = 26 },
	roadNorth = { points = { { 55, 205 }, { 55, -262 } }, y = 7.5, corner = 0, speed = 44 },
	roadSouth = { points = { { 45, -262 }, { 45, 205 } }, y = 7.5, corner = 0, speed = 44 },
	farLow = { points = { { 480, -336 }, { -480, -336 } }, y = 128, corner = 0, speed = 38 },
	farHigh = { points = { { -480, -338 }, { 480, -338 } }, y = 182, corner = 0, speed = 42 },
	farTurn = { points = { { 20, 330 }, { 20, -337 }, { 480, -337 } }, y = 206, corner = 40, speed = 36 },
	farWest = { points = { { -480, -209 }, { 480, -209 } }, y = 112, corner = 0, speed = 40 },
} :: { [string]: Lane }

-- "spark" is a far vehicle: a few boxes and a light trail. The other designs are voxel models.
Ambient.flights = {
	{ lane = "canyonHigh", at = 292, design = "hauler" },
	{ lane = "canyonHigh", at = 505, design = "wedge" },
	{ lane = "canyonMid", at = 615, design = "wedge" },
	{ lane = "canyonMid", at = 540, design = "coach" },
	{ lane = "canyonLow", at = 345, design = "tug" },
	{ lane = "canyonLow", at = 434, design = "cab" },
	{ lane = "crossNorth", at = 506, design = "coach" },
	{ lane = "crossNorth", at = 398, design = "cab" },
	{ lane = "plazaTurn", at = 330, design = "hauler" },
	{ lane = "plazaTurn", at = 604, design = "wedge" },
	{ lane = "roadNorth", at = 223, design = "cab" },
	{ lane = "roadNorth", at = 307, design = "wedge" },
	{ lane = "roadSouth", at = 176, design = "hauler" },
	{ lane = "roadSouth", at = 297, design = "cab" },
} :: { Flight }

-- Far vehicles per lane, with uneven gaps from the seed. Their speed is the lane speed.
Ambient.sparks = {
	{ lane = "farLow", count = 8, seed = 11 },
	{ lane = "farHigh", count = 7, seed = 23 },
	{ lane = "farTurn", count = 5, seed = 37 },
	{ lane = "farWest", count = 6, seed = 41 },
	{ lane = "crossNorth", count = 4, seed = 53 },
	{ lane = "canyonHigh", count = 3, seed = 67 },
}

Ambient.motion = {
	bob = 0.25, -- studs up and down
	bobSpeed = 1.3,
	nearDistance = 260, -- farther away a vehicle moves only every third frame
	farStep = 3,
}

-- The train shuttles on the viaduct and waits at both ends. Offsets are from its baked place, along z.
Ambient.train = { south = 96, north = -82, seconds = 15, wait = 8 }

Ambient.rain = {
	cell = 16, -- studs; one emitter per cell in a grid around the camera
	radius = 2, -- cells each way
	height = 26, -- above the camera
	skyHeight = 420, -- where the ray for a roof starts
	minFall = 6,
	refreshSeconds = 1.5,
	raysPerFrame = 6,
	rate = 34, -- drops per second and cell
	slant = 9, -- degrees, the same as in the baked emitters
	speed = 62, -- the same as in the baked emitters
}

Ambient.ripples = {
	count = 80,
	radius = 38, -- studs around the camera
	seconds = { 0.45, 1 },
	size = { 0.35, 1.1 },
	color = { 128, 150, 196 },
	alpha = 0.35,
	depth = 40, -- how far below the camera a floor may be
	raysPerFrame = 6,
}

-- Standing water on the plaza (terrain water). spots = {x, z, radius x, radius z} on the floor at y = 0.
Ambient.puddles = {
	top = 0.16, -- height of the water in the middle
	fall = 0.9, -- how much lower it is at the rim, where it runs out below the stone
	flat = 0.7, -- share of the radius that is level
	depth = 12, -- hidden in the block under the plaza; thin terrain water wobbles
	spots = {
		{ -2, 20, 15, 11 },
		{ 10, -9, 13, 8 },
		{ -36, -14, 9, 12 },
		{ -4, -68, 16, 8 },
		{ -18, 58, 13, 7 },
		{ 22, 50, 7, 11 },
	},
}

Ambient.steam = { rise = 1.6, sway = 0.5 }

Ambient.blink = {
	beaconSeconds = 1.7,
	beaconOn = 0.55, -- share of the time
	signShare = 0.07, -- share of sign panels and tubes that flicker at times
	signQuiet = { 3, 14 }, -- seconds between two flickers
	signFlashes = { 2, 6 },
	signDim = 0.25, -- brightness left during a flash
}

return Ambient
