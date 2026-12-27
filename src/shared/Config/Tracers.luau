--!strict

-- Cosmetic only. Trail duration is in seconds and dimensions in studs.
return {
	trailTime = 0.062,
	muzzleBlend = 0.115,
	maxWidth = 0.67,
	widthPerStud = 0.0036,
	flashColor = Color3.fromRGB(255, 184, 78),
	coreColor = Color3.fromRGB(255, 249, 207),
	tailColor = Color3.fromRGB(255, 143, 54),
	width = {
		Relay = 0.096,
		Zip = 0.08,
		Breaker = 0.055,
		Vesper = 0.145,
		Cadence = 0.105,
		Beacon = 0.086,
	} :: { [string]: number },
}
