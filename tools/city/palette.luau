--!strict
-- Colours of the two cities. The upper one lies in daylight, the under layer lives from its lamps.
-- Glowing violet (hue 245 to 310) is for portals only: test-city fails on it.
export type Rgb = { number }

local Palette = {}

-- Upper city, day.
Palette.STONE, Palette.STONE2, Palette.EDGE = { 214, 210, 200 }, { 186, 184, 178 }, { 234, 231, 223 }
Palette.STEEL, Palette.GREEN = { 44, 47, 54 }, { 74, 122, 62 }
Palette.LEAF2 = { 96, 146, 76 }

-- Under layer, wet night.
Palette.WET, Palette.ROAD, Palette.GRIME = { 50, 55, 64 }, { 76, 77, 82 }, { 88, 84, 84 }
Palette.WARM, Palette.RED, Palette.WORK = { 255, 176, 104 }, { 255, 104, 66 }, { 214, 228, 255 }

-- Greybox towers.
Palette.DARK, Palette.DARK2, Palette.GOLD = { 58, 60, 68 }, { 42, 44, 52 }, { 214, 160, 74 }

-- Common options of parts.
Palette.GLOW = { material = "Neon", solid = false, shadow = false }
Palette.DECOR = { solid = false, shadow = false }

export type Tower = { wall: Rgb, deep: Rgb, trim: Rgb, glow: Rgb, light: Rgb }
-- One family per tower. `glow` is for Neon parts, `light` for real lights.
Palette.towers = {
	ORVANE = {
		wall = { 226, 230, 232 },
		deep = { 92, 112, 126 },
		trim = { 164, 178, 186 },
		glow = { 120, 206, 226 },
		light = { 206, 240, 255 },
	},
	TESSUM = {
		wall = { 40, 42, 48 },
		deep = { 24, 25, 30 },
		trim = { 150, 108, 58 },
		glow = { 226, 160, 60 },
		light = { 255, 204, 128 },
	},
	KALLUM = {
		wall = { 150, 66, 44 },
		deep = { 58, 66, 74 },
		trim = { 96, 44, 34 },
		glow = { 226, 84, 40 },
		light = { 255, 138, 84 },
	},
	BRISK = {
		wall = { 206, 184, 146 },
		deep = { 92, 116, 98 },
		trim = { 236, 226, 204 },
		glow = { 150, 206, 90 },
		light = { 214, 255, 190 },
	},
} :: { [string]: Tower }

-- The hologram: the upper half of the little city, its under half, traffic, and the dark body that gives it contrast by day.
Palette.hologram = {
	upper = { 40, 176, 206 },
	upperEdge = { 190, 240, 246 },
	under = { 236, 120, 40 },
	underEdge = { 250, 196, 96 },
	traffic = { 236, 240, 232 },
	body = { 10, 26, 34 },
}

return Palette
