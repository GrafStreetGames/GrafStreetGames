--!strict

-- Width in world studs, trail in seconds. The strongest rounds
-- leave a faint expanding wake behind the incandescent streak.
export type Profile = {
	width: number,
	trail: number,
	flash: number,
	wake: number,
	color: Color3,
}

local profiles: { [string]: Profile } = {
	Relay = { width = 0.068, trail = 0.042, flash = 1.1, wake = 0.17, color = Color3.fromRGB(255, 142, 47) },
	Zip = { width = 0.056, trail = 0.033, flash = 0.73, wake = 0, color = Color3.fromRGB(255, 168, 63) },
	Breaker = { width = 0.037, trail = 0.025, flash = 1.45, wake = 0, color = Color3.fromRGB(255, 122, 52) },
	Vesper = {
		width = 0.081,
		trail = 0.047,
		flash = 1.75,
		wake = 0.55,
		color = Color3.fromRGB(255, 188, 103),
	},
	Cadence = {
		width = 0.066,
		trail = 0.039,
		flash = 0.98,
		wake = 0.24,
		color = Color3.fromRGB(255, 151, 65),
	},
	Beacon = { width = 0.058, trail = 0.032, flash = 0.88, wake = 0, color = Color3.fromRGB(255, 127, 49) },
}

return {
	profiles = profiles,
	muzzleBlend = 0.055,
	-- A barrel further than this from where the shot starts is not drawn to: the shooter has just gone through a portal.
	maxMuzzleOffset = 8,
	halfDistance = 185,
	coreBrightness = 3.1,
	glowBrightness = 1.95,
	glowScale = 2.75,
	gold = Color3.fromRGB(255, 183, 32),
	flashTime = 0.027,
	flashColor = Color3.fromRGB(255, 176, 74),
	coreColor = Color3.fromRGB(255, 255, 248),
	wakeColor = Color3.fromRGB(176, 205, 207),
	chipColor = Color3.fromRGB(121, 120, 109),
	woodColor = Color3.fromRGB(180, 120, 67),
	maxDebris = 90,
	impactDistance = 300,
}
