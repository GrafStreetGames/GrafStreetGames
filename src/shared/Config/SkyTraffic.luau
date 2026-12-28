--!strict
-- The air over the city (src/client/CityMotion/Sky*): flying craft, steam from roof vents, small lights deep in the
-- rifts and an airship far out. Cosmetic and client only. Plain data, because lune/test-sky.luau reads it too.
-- Heights are chosen to stay above the two fish over the plaza (their fins reach y 121) and clear of the towers.

local SkyTraffic = {}

-- Two closed lanes, both turned-half-round symmetric, so that both teams' halves get the same traffic. An even number of
-- craft on each keeps it so at every moment. `points` as in Ambient/Path: the first point is on a straight piece.
SkyTraffic.lanes = {
	-- East and west past the middle, through the gap between the northern and southern towers.
	{
		y = 142,
		corner = 40,
		speed = 34,
		craft = 4,
		points = { { 0, -76 }, { 286, -76 }, { 286, 76 }, { -286, 76 }, { -286, -76 }, { 0, -76 } },
	},
	-- North and south, between the western and eastern towers, the other way round.
	{
		y = 164,
		corner = 40,
		speed = 44,
		craft = 6,
		points = { { 84, 0 }, { 84, 318 }, { -84, 318 }, { -84, -318 }, { 84, -318 }, { 84, 0 } },
	},
}
SkyTraffic.bob = 0.6 -- studs
SkyTraffic.trail = 0.55 -- seconds a tail light's streak stays
SkyTraffic.scale = 1.25 -- of every craft

SkyTraffic.airship = { radius = 660, y = 300, seconds = 560, scale = 1 }

-- Roof vents as {x, roof height, z}, each on an open spot of a flat roof; four on each half.
SkyTraffic.vents = {
	{ 260, 52.96, -28 },
	{ -260, 52.93, 28 },
	{ -324, 53.17, -119 },
	{ 324, 53.2, 119 },
	{ 37, 47.1, -200 },
	{ -37, 47.13, 200 },
	{ -308, 53.17, -227 },
	{ 308, 53.2, 229 },
}
SkyTraffic.steam = { rate = 2.2, lowRate = 1.1, seconds = 6 }

-- Small lights gliding to and fro inside the two rifts, far below every fight. The rift is an arc round the middle,
-- split by cross walls: `segments` are the open stretches of the east rift, in degrees from the x axis, and the west
-- rift has the same turned by 180 degrees.
SkyTraffic.rift = {
	segments = { { 18, 27 }, { -27, -18 }, { -3, 2 } },
	-- {segment, radius, y, seconds for there and back, share of that time at the start}
	lights = {
		{ 1, 161, -46, 17, 0 },
		{ 1, 166, -68, 23, 0.55 },
		{ 2, 167, -52, 19, 0.3 },
		{ 2, 161, -72, 27, 0.8 },
		{ 3, 160, -56, 15, 0.15 },
		{ 3, 166, -76, 21, 0.65 },
	},
}

return SkyTraffic
