--!strict
-- First-person offsets are in studs, angles in degrees.
return table.freeze({
	Blend = 14,
	StartResponse = 20,
	StopResponse = 27,
	StepDistance = 18,
	MaxCadence = 2.25,
	BreathRate = 0.29,
	StrideY = 0.029,
	SprintYaw = 13,
	SprintRoll = 14,
	SlideRoll = 19,
	ImpactDecay = 11,
	LandingSpeed = 65,
	WallRoll = 9,
	-- Studs the weapon moves left off a wall on the right, so it does not sink into it.
	WallShift = 0.35,
	-- Reduced camera-space poses keep the magazine inside the reload workspace.
	-- Columns are x, y, z in studs, then pitch, yaw, roll in degrees.
	ReloadCarry = table.freeze({
		Sprint = { -0.052, -0.018, 0.046, -1.4, 3.2, -3.9 },
		Slide = { -0.032, 0.024, 0.038, 1.5, 1.1, 4.6 },
		Wall = { 0.048, 0, 0, 0, -1.2, 3.4 },
		Air = { 0, 0.026, 0.014, -1.2, 0, 0 },
		Mantle = { -0.024, -0.045, 0.043, -2.8, 1.9, -2.5 },
		Jet = { 0, -0.016, 0.025, 2.1, 0, -1.5 },
		Landing = { 0, -0.035, 0.016, -1.3, 0, 0 },
		StepY = 0.013,
		StepZ = 0.015,
		StepPitch = 0.45,
	}),
})
