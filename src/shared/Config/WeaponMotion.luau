--!strict
-- First-person offsets are in studs, angles in degrees.
return table.freeze({
	Blend = 14,
	StepDistance = 18,
	MaxCadence = 2.25,
	BreathRate = 0.29,
	StrideX = 0.067,
	StrideY = 0.048,
	StrideRoll = 2.7,
	SprintYaw = 13,
	SprintRoll = 14,
	SlideRoll = 19,
	ImpactDecay = 11,
	LandingSpeed = 65,
	WallRoll = 9,
	-- Studs the weapon moves left off a wall on the right, so it does not sink into it.
	WallShift = 0.35,
})
