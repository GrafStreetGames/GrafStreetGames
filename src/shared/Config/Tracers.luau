--!strict

-- Width in studs near the barrel, trail in seconds. The strongest rounds
-- leave a faint expanding wake behind the incandescent streak.
export type Profile = {
	width: number,
	trail: number,
	flash: number,
	wake: number,
	color: Color3,
}

local profiles: { [string]: Profile } = {
	Relay = { width = 0.041, trail = 0.023, flash = 1.1, wake = 0.17, color = Color3.fromRGB(255, 142, 47) },
	Zip = { width = 0.032, trail = 0.018, flash = 0.73, wake = 0, color = Color3.fromRGB(255, 168, 63) },
	Breaker = { width = 0.023, trail = 0.012, flash = 1.45, wake = 0, color = Color3.fromRGB(255, 122, 52) },
	Vesper = {
		width = 0.051,
		trail = 0.028,
		flash = 1.75,
		wake = 0.55,
		color = Color3.fromRGB(255, 188, 103),
	},
	Cadence = {
		width = 0.036,
		trail = 0.021,
		flash = 0.98,
		wake = 0.24,
		color = Color3.fromRGB(255, 151, 65),
	},
	Beacon = { width = 0.038, trail = 0.016, flash = 0.88, wake = 0, color = Color3.fromRGB(255, 127, 49) },
}

return {
	profiles = profiles,
	muzzleBlend = 0.063,
	maxWidth = 0.32,
	widthPerStud = 0.0022,
	flashTime = 0.027,
	flashColor = Color3.fromRGB(255, 176, 74),
	coreColor = Color3.fromRGB(255, 250, 218),
	wakeColor = Color3.fromRGB(176, 205, 207),
	chipColor = Color3.fromRGB(121, 120, 109),
	woodColor = Color3.fromRGB(180, 120, 67),
	maxDebris = 90,
	impactDistance = 300,
}
