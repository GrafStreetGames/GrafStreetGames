--!strict

-- Muzzle speed in studs/s and downward acceleration in studs/s^2.
-- At 130 studs the rifle takes 0.24 s to arrive and drops 1.6 studs.
export type Profile = {
	speed: number,
	gravity: number,
}

local profiles: { [string]: Profile } = {
	Relay = { speed = 540, gravity = 54 },
	Zip = { speed = 400, gravity = 58 },
	Breaker = { speed = 330, gravity = 72 },
	Vesper = { speed = 920, gravity = 42 },
	Cadence = { speed = 640, gravity = 52 },
	Beacon = { speed = 425, gravity = 68 },
}

return profiles
