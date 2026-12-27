--!strict
-- Camera kick is measured in degrees using weapon.kick. Each successive round
-- adds a fraction of that kick horizontally. The pattern restarts after a pause.
export type Profile = {
	pattern: { number },
	recovery: number,
	adsKick: number,
	raiseSpeed: number,
	lift: number,
	weight: number,
}

local profiles: { [string]: Profile } = {
	Relay = {
		pattern = { 0.12, 0.28, 0.45, 0.36, -0.16, -0.45, -0.28, 0.18 },
		recovery = 2.2,
		adsKick = 0.72,
		raiseSpeed = 16,
		lift = 3.5,
		weight = 1,
	},
	Zip = {
		pattern = { -0.25, 0.4, -0.52, -0.65, 0.25, 0.68, 0.46, -0.1 },
		recovery = 3.1,
		adsKick = 0.78,
		raiseSpeed = 22,
		lift = 3,
		weight = 0.78,
	},
	Breaker = {
		pattern = { -0.16, 0.19, -0.1 },
		recovery = 3.9,
		adsKick = 0.81,
		raiseSpeed = 13,
		lift = 2.5,
		weight = 1.25,
	},
	Vesper = {
		pattern = { 0.09, -0.08 },
		recovery = 3,
		adsKick = 0.49,
		raiseSpeed = 10,
		lift = 2,
		weight = 1.4,
	},
	Cadence = {
		pattern = { 0.06, 0.31, -0.24 },
		recovery = 4.8,
		adsKick = 0.64,
		raiseSpeed = 15,
		lift = 3.8,
		weight = 1.05,
	},
	Beacon = {
		pattern = { 0.21, -0.24, 0.15, -0.32 },
		recovery = 5.8,
		adsKick = 0.69,
		raiseSpeed = 24,
		lift = 6.2,
		weight = 0.72,
	},
}

return {
	profiles = profiles,
	resetDelay = 0.32,
	cameraAttack = 74,
	modelAttack = 145,
	modelRecovery = 19,
	maxPitch = 85,
	adsLift = 0.32,
	adsSway = 0.08,
	walkSpeed = 16,
	strideRate = 0.65,
	strafeRoll = 3.2,
	strafeTravel = 0.085,
	airTravel = 0.085,
	pumpStart = 0.2,
	pumpBack = 0.46,
	pumpReturn = 0.5,
	pumpEnd = 0.78,
}
