--!strict
-- The light of the city (src/client/CityLight). Two looks on one fixed sun: late afternoon on the upper level, a wet
-- neon night below. The sun never moves; low Brightness, a blue Atmosphere and blue Clouds turn its sky into night.
-- DAY is also what default.project.json holds, so that the editor shows it.

local function rgb(r: number, g: number, b: number): Color3
	return Color3.new(r, g, b)
end

local CityLight = {}

-- Due west, 21 degrees high: exactly side-on for both bases.
CityLight.sun = { clock = 16.6, latitude = 23.5 }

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
		Ambient = rgb(0.2, 0.23, 0.28),
		OutdoorAmbient = rgb(0.34, 0.4, 0.47),
		EnvironmentDiffuseScale = 0.15,
		EnvironmentSpecularScale = 0.6,
		ExposureCompensation = 0,
		ColorShift_Top = rgb(0.5, 0.18, 0),
		ShadowSoftness = 0.12,
		-- The screen shows the Atmosphere instead; portal views read the fog.
		FogColor = rgb(0.5, 0.56, 0.6),
		FogStart = 60,
		FogEnd = 1400,
	},
	Atmosphere = {
		Density = 0.33,
		Offset = 0.1,
		Haze = 2.2,
		Glare = 0.55,
		Color = rgb(0.9, 0.75, 0.58),
		Decay = rgb(0.32, 0.43, 0.57),
	},
	BloomEffect = { Intensity = 0.5, Size = 24, Threshold = 1.3 },
	ColorCorrectionEffect = {
		Brightness = 0,
		Contrast = 0.14,
		Saturation = -0.08,
		TintColor = rgb(1, 0.965, 0.92),
	},
	SunRaysEffect = { Intensity = 0.05, Spread = 0.5 },
	Clouds = { Cover = 0.5, Density = 0.4, Color = rgb(1, 0.84, 0.7) },
	-- What a portal view's one sun may use: the real Brightness would clip it.
	portal = { brightness = 2, sun = rgb(1, 0.86, 0.68) },
} :: Look

CityLight.under = {
	lighting = {
		Brightness = 0.8,
		Ambient = rgb(0.37, 0.33, 0.39),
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
		Density = 0.45,
		Offset = 0,
		Haze = 3,
		Glare = 0,
		Color = rgb(0.5, 0.52, 0.62),
		Decay = rgb(0.44, 0.47, 0.58),
	},
	BloomEffect = { Intensity = 0.5, Size = 24, Threshold = 1.15 },
	ColorCorrectionEffect = {
		Brightness = 0.02,
		Contrast = 0.05,
		Saturation = 0.05,
		TintColor = rgb(1, 1, 1),
	},
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.6, Density = 0.9, Color = rgb(0.16, 0.35, 1) },
	portal = { brightness = 0.8, sun = rgb(0.6, 0.7, 1) },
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
	rays = 6, -- a frame
	recheck = 1.5,
}
CityLight.ripples = { count = 40, calm = 10, radius = 38, rays = 6, splash = 3 }
-- Water dripping off the edges of the great opening: the two rims, without the bridges.
CityLight.drips = { radii = { 63, 83 }, y = 24.6, count = 16, step = 7.5, bridge = 8 }
CityLight.haze = { puffs = 6, near = 12, far = 60, size = { 14, 20 }, clear = 0.93, seconds = 9 }
CityLight.dust = { box = Vector3.new(40, 16, 40), rate = 12, size = 0.06, color = rgb(1, 0.82, 0.6) }

return CityLight
