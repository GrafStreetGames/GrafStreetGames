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
	read regen: number?,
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
	require(script.Parent.Weapons.Katana),
	require(script.Parent.Weapons.RPG),
}

-- Keep the grip level in roll. Every barrel sits 17/40 studs above the grip,
-- so aim the grip axis that far below the crosshair at 12 studs.
local function carry(x: number, y: number, z: number): CFrame
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(0, -17 / 40, -12), Vector3.yAxis)
end

return {
	Weapons = weapons,
	MaxHealth = 100,
	RegenDelay = 4,
	RegenRate = 25,
	MaxDistanceFromHead = 6,
	RespawnTime = 3,
	-- Degrees. Where each player looks is shared in steps of this, for others to see the gun point there.
	AimStep = 2,
	FriendlyFire = false,

	-- Degrees added per round, then recovered per second between shots.
	-- Keep the ramp during sustained fire, but let short bursts settle faster.
	Bloom = { hip = 0.22, aimed = 0.18, recovery = 1.6, limit = 0.68 },

	Effects = {
		impactTime = 0.14,
		-- How others are seen holding a gun. `grip` is from the middle of the chest, along the aim (x right,
		-- y up, -z forward). The elbow points are from the grip and say which way each arm bends.
		hold = {
			grip = Vector3.new(0.35, -0.1, -0.85),
			rightElbow = Vector3.new(1.6, -2, 0.8),
			leftElbow = Vector3.new(-2, -2, -0.2),
		},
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
		carry = {
			Relay = carry(0.84, -1.17, -1.56),
			Zip = carry(0.75, -1.09, -1.51),
			Breaker = carry(0.85, -1.16, -1.55),
			Vesper = carry(0.93, -1.26, -1.60),
			Cadence = carry(0.81, -1.17, -1.50),
			RPG = carry(0.91, -1.29, -1.59),
			Katana = CFrame.identity,
			Beacon = carry(0.48, -0.94, -1.51),
		} :: { [string]: CFrame },
		eyeRelief = 1.55,
		aimSpeed = 19,
		swaySpeed = 10,
		recovery = 20,
		readyPhase = 0.78,
		spawnDrawTime = 0.46,
		turnResponse = 46,
		maxTurn = 0.24,
		sprintReturn = 32,
		actionStroke = {
			Relay = 0.048,
			Zip = 0.035,
			Breaker = 0,
			Vesper = 0.10,
			Cadence = 0.055,
			Beacon = 0.085,
			RPG = 0.055,
			Katana = 0,
		} :: { [string]: number },
		boltTravel = 0.14,
		pumpTravel = 0.35,
	},
}
