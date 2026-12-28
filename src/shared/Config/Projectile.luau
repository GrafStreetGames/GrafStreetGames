--!strict

-- Muzzle speed in studs/s and downward acceleration in studs/s^2.
-- At 130 studs the rifle takes 0.15 s to arrive and drops 0.63 studs.
export type Profile = {
	speed: number,
	gravity: number,
}

local rocket = require(game:GetService("ReplicatedStorage").Shared.Config.Specials).RPG
local profiles: { [string]: Profile } = {
	RPG = { speed = rocket.speed, gravity = rocket.gravity },
	Relay = { speed = 850, gravity = 54 },
	Zip = { speed = 660, gravity = 58 },
	Breaker = { speed = 550, gravity = 72 },
	Vesper = { speed = 1480, gravity = 42 },
	Cadence = { speed = 1000, gravity = 52 },
	Beacon = { speed = 700, gravity = 68 },
}

return profiles
