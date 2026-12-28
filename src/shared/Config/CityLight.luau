--!strict
-- The light of the city (src/client/CityLight). Two looks on one fixed sun: late afternoon on the upper level, a wet
-- neon night below. The sun never moves; low Brightness, a blue Atmosphere and blue Clouds turn its sky into night.
-- DAY is also what old-city.project.json holds, so that the editor shows it.

local function rgb(r: number, g: number, b: number): Color3
	return Color3.new(r, g, b)
end

local CityLight = {}

-- Due west, 21 degrees high: exactly side-on for both bases.
CityLight.sun = { clock = 16.6, latitude = 23.5 }

-- The curved city's streets run between high fronts, where little sky reaches the ground: a cool, neutral fill, so
-- that an enemy is seen in the shade. default.project.json and sweep.project.json hold the same values for the editor.
local sweep = game:GetService("Workspace"):GetAttribute("Map") == "Sweep"

-- The camera's height decides: standing eyes are about y 5.5 below and 33 above, so the stairs do the whole change.
CityLight.blend = {
	from = 16,
	to = 31,
	seconds = 0.35, -- how softly it follows
	jump = 25, -- studs in one frame: a portal or a respawn, so no fade
	least = 0.002, -- smaller changes are not written
}

export type Look = { [string]: { [string]: any } }

CityLight.day = {
	lighting = {
		Brightness = 4.2,
		Ambient = rgb(0.24, 0.26, 0.31),
		OutdoorAmbient = rgb(0.48, 0.52, 0.6),
		EnvironmentDiffuseScale = 0.15,
		EnvironmentSpecularScale = 0.6,
		ExposureCompensation = -0.08,
		ColorShift_Top = rgb(0.8, 0.36, 0),
		ShadowSoftness = 0.12,
		-- The screen shows the Atmosphere instead; portal views read the fog.
		FogColor = rgb(0.5, 0.56, 0.6),
		FogStart = 60,
		FogEnd = 1400,
	},
	Atmosphere = {
		Density = 0.31,
		Offset = 0.1,
		Haze = 2,
		Glare = 0.34,
		Color = rgb(0.88, 0.77, 0.67),
		Decay = rgb(0.36, 0.42, 0.52),
	},
	BloomEffect = { Intensity = 0.4, Size = 12, Threshold = 1.3 },
	ColorCorrectionEffect = {
		Brightness = 0,
		Contrast = 0.16,
		Saturation = -0.12,
		TintColor = rgb(1, 0.965, 0.92),
	},
	SunRaysEffect = { Intensity = 0.05, Spread = 0.5 },
	Clouds = { Cover = 0.5, Density = 0.4, Color = rgb(0.95, 0.82, 0.7) },
	-- What a portal view's one sun may use: the real Brightness would clip it. And the Atmosphere as a view can show it:
	-- `air` studs away, 63% of what you see is `haze`. `shade` is the colour of the light where no sun or lamp reaches.
	-- All matched to the scene from the same spot.
	portal = {
		brightness = 2,
		sun = rgb(1, 0.86, 0.68),
		shade = rgb(0.75, 1.05, 1.4),
		haze = rgb(0.5, 0.56, 0.6),
		air = 700,
		-- The sky without its clouds, at 0, 6, 12, 25 and 60 degrees up, and the glow under the sun. Views can't draw the
		-- real one. Measured from pictures of it: change the Atmosphere, and these have to be measured again.
		sky0 = rgb(0.51, 0.63, 0.68),
		sky6 = rgb(0.52, 0.7, 0.75),
		sky12 = rgb(0.49, 0.75, 0.82),
		sky25 = rgb(0.43, 0.73, 0.85),
		sky60 = rgb(0.39, 0.63, 0.8),
		glow = rgb(0.93, 0.93, 0.88),
		glowing = 1,
	},
} :: Look

if sweep then
	local lighting = CityLight.day.lighting
	lighting.Ambient = rgb(0.72, 0.75, 0.82)
	lighting.OutdoorAmbient = rgb(0.84, 0.89, 0.98)
	lighting.ExposureCompensation = -0.08
end

CityLight.under = {
	lighting = {
		Brightness = 0.8,
		Ambient = rgb(0.37, 0.36, 0.44),
		OutdoorAmbient = rgb(0.43, 0.42, 0.54),
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0.7,
		ExposureCompensation = 0.1,
		ColorShift_Top = rgb(0, 0, 0),
		ShadowSoftness = 0.12,
		FogColor = rgb(0.25, 0.3, 0.44),
		FogStart = 15,
		FogEnd = 500,
	},
	Atmosphere = {
		Density = 0.46,
		Offset = 0,
		Haze = 3,
		Glare = 0,
		Color = rgb(0.48, 0.52, 0.64),
		Decay = rgb(0.4, 0.46, 0.62),
	},
	BloomEffect = { Intensity = 0.6, Size = 12, Threshold = 1.15 },
	ColorCorrectionEffect = {
		Brightness = 0.02,
		Contrast = 0.05,
		Saturation = 0.05,
		TintColor = rgb(1, 1, 1),
	},
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.6, Density = 0.9, Color = rgb(0.16, 0.35, 1) },
	portal = {
		brightness = 0.8,
		sun = rgb(0.6, 0.7, 1),
		shade = rgb(1, 1, 1),
		haze = rgb(0.24, 0.35, 0.46),
		air = 140,
		sky0 = rgb(0.22, 0.38, 0.57),
		sky6 = rgb(0.22, 0.38, 0.57),
		sky12 = rgb(0.22, 0.38, 0.57),
		sky25 = rgb(0.22, 0.38, 0.57),
		sky60 = rgb(0.24, 0.4, 0.58),
		glow = rgb(0.93, 0.93, 0.88),
		glowing = 0,
	},
} :: Look

-- Real lamps that throw shadows: the nearest ones, as many as the graphics setting carries (tier 1, 2, 3).
CityLight.shadows = {
	every = 0.25, -- seconds
	budget = { 0, 4, 12 },
	range = 30, -- a lamp that reaches less far never casts
	ahead = 15, -- studs a lamp in front of the camera counts as closer
	rule = { on = 90, off = 110, closer = 12, switches = 2 },
}

-- The under layer's lamps that were cool in the bake, made warmer in play (src/client/CityLight/Lamps).
CityLight.lamps = {
	cold = { light = rgb(1, 196 / 255, 146 / 255), lens = rgb(214 / 255, 160 / 255, 112 / 255), dim = 0.75 },
	cyan = { dim = 0.6 },
}

-- Weather of the under layer and dust above. Counts fall with the graphics tier and with reduced motion.
CityLight.rain = {
	grid = 12, -- studs; one emitter per open cell
	from = 48, -- the ray for a roof starts here
	open = 20, -- a cell is open if the first thing hit is below this
	floor = -40, -- drops over a hole end here
	emit = 27,
	slant = 6,
	rate = 70,
	speed = 62,
	size = 0.34,
	clear = 0.3,
	color = rgb(150 / 255, 165 / 255, 190 / 255),
	radius = 90,
	cells = 24,
	fewCells = 8, -- on tier 1
	emitters = 72,
	inset = 0.02, -- of a cell
	looks = 2, -- cells looked at in a frame, 25 rays each
	recheck = 4,
}
-- Light from the lamps of shop rooms, and from lit windows and signs under y `below` (src/client/CityLight/Spill).
CityLight.spill = {
	every = 0.25, -- seconds
	fade = 0.4,
	radius = 90,
	ahead = 15,
	apart = 12,
	count = { 6, 14, 26 }, -- by graphics tier
	below = 18,
	area = 5, -- a glowing face smaller than this lights nothing
	ceiling = 25, -- a glow light under the city reaches no higher than this
	least = 8,
	shop = { color = rgb(1, 196 / 255, 130 / 255), range = 14, brightness = 1.3, drop = 1.2 },
	glow = { range = 18, brightness = 1.4, drop = 0 },
}
CityLight.ripples = { count = 40, calm = 10, radius = 38, rays = 6, splash = 3 }
-- Water dripping off the edges of the great opening: the two rims, without the bridges.
CityLight.drips = { radii = { 63, 83 }, y = 24.6, count = 16, step = 7.5, bridge = 8 }
CityLight.haze = { puffs = 6, near = 12, far = 60, size = { 14, 20 }, clear = 0.93, seconds = 9 }
CityLight.dust = { box = Vector3.new(40, 16, 40), rate = 12, size = 0.06, color = rgb(1, 0.82, 0.6) }

return CityLight
