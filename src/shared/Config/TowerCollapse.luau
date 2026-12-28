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
	footprint = { x0 = 112, x1 = 224, z0 = -226, z1 = -110 },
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

	-- Shards: cells of one band, up and along. Long faces and end faces give wall slabs, the middle floor slabs
	wallCells = { 2, 3 },
	endCells = { 2, 1 },
	floorCells = { 3, 2 },
	cellJitter = 4,
	solidVolume = 9, -- cubic studs; smaller bits go into the dust
	seed = 41,

	-- Shatter recording. A shard is simulated at this share of its box: close to 1, so what is seen is what is solid
	colliderShare = 0.93,

	-- Small rubble thrown where a band strikes (client only, not solid)
	rubblePerBand = 26,
	rubbleAtCrush = 40, -- thrown from the crushed storeys, so they do not just vanish
	rubbleGravity = 90,

	recordStep = 0.15,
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
}
