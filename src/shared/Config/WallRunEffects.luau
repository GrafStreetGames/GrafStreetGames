--!strict
-- What a wall run looks and sounds like. Client only: nothing here changes gameplay.
return table.freeze({
	-- Camera. Degrees of field of view, studs, seconds.
	Fov = 9,
	FovPerChain = 1,
	FovMax = 10,
	KickFov = 2,
	KickFovTime = 0.12,
	AimBankScale = 0.3,
	Dip = 0.25,
	DipTime = 0.18,
	ReducedMotionScale = 0.3,

	-- Support hand on a wall to the left.
	HandAhead = 1.6,
	HandBelowEye = 0.2,
	HandIn = 0.12,
	HandOut = 0.10,
	HandYield = 0.04,
	HandShotHold = 0.24,

	-- World effects.
	ContactRay = 3.5,
	-- The runner's own bits: cast this far ahead, this far under the eye, and travel with them.
	OwnAhead = 4,
	OwnBelowEye = 1.8,
	OwnCarry = 0.85,
	OwnGravity = 10,
	OwnLife = 0.25,
	-- Where they go when the wall is out of view: studs to the wall side, below and ahead of the eye.
	OwnViewSide = 2.6,
	OwnViewDown = 1.9,
	OwnViewAhead = 4,
	-- A wall on the right hides behind the weapon, so its bits go further ahead and higher.
	OwnRightSide = 3.2,
	OwnRightDown = 0.7,
	OwnRightAhead = 4.5,
	-- The weapon knocks off a wall on the right as the run starts: studs inward and back, degrees.
	BrushTime = 0.22,
	BrushIn = 0.14,
	BrushBack = 0.08,
	BrushRoll = 6,

	-- The hand slides back and is planted again as the wall goes by.
	HandSlide = 0.4,
	-- The last moments of a run tip the camera back up as a warning.
	EndWarnTime = 0.3,
	EndWarnBank = 4,
	ContactChips = 8,
	ContactSparks = 5,
	PuffChips = 3,
	PuffSpacing = 9,
	KickChips = 12,
	ChipSize = NumberRange.new(0.15, 0.35),
	Life = 0.35,
	FlashSize = 0.6,
	FlashTime = 0.1,
	Gravity = 60,
	Pool = 80,
	OtherCount = 6,
	OtherRange = 120,
	RollbackWindow = 0.1,
	ChipColor = Color3.fromRGB(88, 86, 98),
	DustColor = Color3.fromRGB(128, 134, 150),
	SparkColor = Color3.fromRGB(255, 160, 70),

	-- Sound hook. An empty id creates no player. No audio is uploaded yet.
	RunLoopAsset = "",
	KickAsset = "",
	ContactAsset = "",
	-- One per PuffSpacing studs of run, pitched up with the chain like the kick.
	StepAsset = "",
	ContactVolume = 0.6,
	StepVolume = 0.35,
	LoopVolume = 0.45,
	LoopIn = 0.08,
	LoopOut = 0.12,
	KickVolume = 0.6,
	KickPitchStep = 0.04,
	KickPitchSteps = 4,
})
