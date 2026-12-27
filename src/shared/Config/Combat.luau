--!strict

-- Distances in studs, angles in degrees, times in seconds. Damage is per pellet.
-- rpm counts trigger pulls. burstDelay separates rounds inside one trigger pull.
export type Weapon = {
	name: string,
	damage: number,
	headMultiplier: number,
	range: number,
	falloffStart: number,
	minFactor: number,
	rpm: number,
	magazine: number,
	reserve: number,
	reloadTime: number,
	automatic: boolean,
	triggerBuffer: number,
	pellets: number,
	spread: number,
	adsSpread: number,
	kick: number,
	zoom: number,
	burst: number,
	burstDelay: number,
	equipTime: number,
}

-- This order also defines the quick-select slots.
local weapons: { Weapon } = {
	require(script.Parent.Weapons.Relay),
	require(script.Parent.Weapons.Zip),
	require(script.Parent.Weapons.Breaker),
	require(script.Parent.Weapons.Vesper),
	require(script.Parent.Weapons.Cadence),
	require(script.Parent.Weapons.Beacon),
}

return {
	Weapons = weapons,
	StarterIndex = 1,
	MaxHealth = 100,
	RegenDelay = 4,
	RegenRate = 25,
	MaxDistanceFromHead = 6,
	RespawnTime = 3,
	FriendlyFire = false,

	-- Degrees added per round, then recovered per second between shots.
	Bloom = { hip = 0.19, aimed = 0.14, recovery = 1.2, limit = 0.85 },

	Effects = {
		impactTime = 0.14,
		volume = 0.38,
		pitch = {
			Relay = 1.65,
			Zip = 2.1,
			Breaker = 1.05,
			Vesper = 0.85,
			Cadence = 1.32,
			Beacon = 1.85,
		} :: { [string]: number },
	},

	MouseSensitivity = { hip = 0.75, aimed = 0.55, referenceZoom = 0.64 },

	Viewmodel = {
		-- Frame each grip relative to the eye. Longer guns need less pitch
		-- to keep the muzzle below the aiming point.
		carry = {
			Relay = CFrame.new(0.84, -1.17, -1.56) * CFrame.Angles(math.rad(12), math.rad(15), 0),
			Zip = CFrame.new(0.75, -1.09, -1.51) * CFrame.Angles(math.rad(14), math.rad(17), 0),
			Breaker = CFrame.new(0.85, -1.16, -1.55) * CFrame.Angles(math.rad(12), math.rad(15), 0),
			Vesper = CFrame.new(0.93, -1.26, -1.60) * CFrame.Angles(math.rad(7.1), math.rad(9), 0),
			Cadence = CFrame.new(0.81, -1.17, -1.50) * CFrame.Angles(math.rad(12), math.rad(15), 0),
			Beacon = CFrame.new(0.48, -0.94, -1.51) * CFrame.Angles(math.rad(14), math.rad(17), 0),
		} :: { [string]: CFrame },
		eyeRelief = 1.55,
		aimSpeed = 19,
		swaySpeed = 10,
		recovery = 20,
		kickTravel = 0.055,
		boltTravel = 0.14,
		pumpTravel = 0.35,
	},
}
