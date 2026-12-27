--!strict
-- Every colour of the look scene, as {r, g, b}.
--
-- solid: wall and floor colours, lit by the scene. They look dark on purpose: fog lifts them, not lamps.
-- gui:   lit rectangles on a Panel. At brightness 1 the screen shows exactly this colour, without bloom.
-- neon:  Part.Color of a glowing box. The engine brightens Neon by about 1.9 and shifts the hue, so these are
--        calibrated: the comment is what the screen shows. "hot" ones bloom.
-- Violet is for portals only. None here.

type Colours = { [string]: { number } }

local Palette = {}

Palette.solid = {
	ground = { 54, 48, 53 },
	groundDark = { 44, 38, 42 },
	groundPatch = { 68, 59, 59 },
	kerb = { 78, 70, 72 },
	paint = { 150, 132, 100 },
	wallWarm = { 64, 54, 52 },
	wallBrown = { 72, 54, 46 },
	wallRust = { 78, 46, 42 },
	wallSlate = { 50, 52, 64 },
	wallBlue = { 40, 46, 66 },
	wallGrey = { 66, 64, 68 },
	wallPale = { 96, 88, 86 },
	trim = { 34, 30, 34 },
	trimLight = { 88, 80, 82 },
	steel = { 46, 42, 46 },
	steelRed = { 78, 32, 32 },
	brass = { 150, 82, 34 },
	wood = { 84, 56, 40 },
	leaf = { 38, 48, 40 },
	black = { 16, 15, 20 },
	water = { 12, 13, 20 },
} :: Colours

Palette.gui = {
	amber = { 253, 181, 61 },
	amberPale = { 255, 214, 130 },
	orange = { 255, 118, 48 },
	red = { 236, 62, 44 },
	coral = { 255, 128, 112 },
	cream = { 255, 240, 205 },
	white = { 236, 240, 244 },
	mint = { 84, 236, 200 },
	cyan = { 70, 226, 232 },
	blue = { 48, 120, 255 },
	pink = { 255, 66, 140 },
	lime = { 206, 232, 70 },
	unlit = { 27, 25, 31 },
	unlitBlue = { 25, 29, 42 },
} :: Colours

Palette.neon = {
	amber = { 150, 112, 55 }, -- 255 205 50
	amberHot = { 165, 112, 60 }, -- 255 228 66, orange rim
	orange = { 150, 75, 36 }, -- 255 95 28
	orangeHot = { 170, 80, 60 }, -- 255 115 70, red rim
	red = { 140, 45, 40 }, -- 255 32 30
	mint = { 70, 120, 90 }, -- 76 217 120
	teal = { 36, 130, 125 }, -- 20 255 236
	cyanHot = { 40, 130, 150 }, -- 28 255 255, cyan rim
	blue = { 24, 80, 130 }, -- 14 96 255
	pink = { 130, 36, 80 }, -- 255 22 96
	lime = { 110, 120, 40 }, -- 178 217 27
	white = { 140, 130, 125 }, -- 255 247 230, no bloom
	lamp = { 178, 142, 96 }, -- 255 255 228, orange rim: street lamps
	lampSoft = { 170, 150, 115 }, -- 255 255 240, yellow rim
	ember = { 100, 60, 40 }, -- 150 60 34: dim strips
} :: Colours

-- Colours of PointLights and SpotLights.
Palette.light = {
	lamp = { 255, 192, 134 },
	white = { 220, 230, 255 },
	orange = { 255, 110, 50 },
	coral = { 255, 90, 80 },
	cyan = { 70, 220, 230 },
	mint = { 80, 235, 180 },
	blue = { 70, 120, 255 },
	pink = { 255, 70, 130 },
} :: Colours

-- Haze puffs and lit clouds.
Palette.haze = {
	lamp = { 255, 170, 90 },
	grey = { 120, 130, 156 },
	blue = { 74, 104, 158 },
	cyan = { 60, 210, 215 },
	orange = { 255, 104, 56 },
	coral = { 255, 100, 96 },
} :: Colours
Palette.cloud = {
	blue = { 58, 112, 255 },
	rose = { 255, 118, 124 },
	peach = { 255, 150, 120 },
} :: Colours

return Palette
