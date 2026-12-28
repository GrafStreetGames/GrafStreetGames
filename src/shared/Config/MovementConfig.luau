--!strict
return table.freeze({
	WalkSpeed = 27,
	SprintSpeed = 41,
	MoveDeadzone = 0.10,
	GroundAccel = 480,
	GroundDecel = 600,
	-- When the wished direction jumps by the trigger angle, the ground velocity turns toward it at
	-- this rate and keeps its speed, for at most the turn time. Sharper than the max angle is a
	-- reversal, which brakes through zero instead.
	GroundTurnDegPerSec = 790,
	GroundTurnTriggerDeg = 20,
	GroundTurnTime = 0.2,
	GroundTurnMaxDeg = 135,
	GroundTurnMinSpeed = 8,
	AirAccel = 56,
	AirDecel = 0,
	-- Sideways studs/s2 for steering earned speed. It turns the heading and never adds speed.
	AirTurnAccel = 125,
	-- Ordinary airtime (a plain jump or a ledge) turns and stops firmly. Earned speed keeps the two above.
	AirControlAccel = 250,
	AirControlBrake = 275,
	JumpSpeed = 50,
	CoyoteTime = 0.10,
	JumpBuffer = 0.12,
	GroundTolerance = 0.20,
	MaxSlopeDeg = 48,
	ProbeInset = 0.15,
	SlideMinSpeed = 28,
	SlideImpulse = 12,
	SlideExitSpeed = 16,
	SlideFriction = 20,
	SlideSlopeBoost = 1.15,
	SlideMaxSpeed = 64,
	SlideDuration = 1.05,
	SlideCooldown = 0.35,
	SlideExitEase = 0.16,
	SlideFloorTolerance = 0.36,
	SlideSeparationSpeed = 14,
	-- A slide pressed this long before touchdown still counts, and a tap that was let go slides this long.
	SlideBuffer = 0.15,
	SlideTapTime = 0.35,
	FuelCapacity = 100,
	FuelDrain = 50,
	FuelRegen = 40,
	JetDelay = 0.14,
	JetBoostTime = 0.12,
	JetBoostRise = 28,
	JetBoostAccel = 270,
	-- Seconds of fuel burned on each relight in one airtime.
	JetRestartTime = 0.05,
	JetRiseSpeed = 19,
	JetAccel = 180,
	WallReach = 1.25,
	-- Extra reach for the face being run on only. More than the body turning can take away.
	WallHoldReach = 0.25,
	-- Keep the root clear of shallow trim. Check both sides of narrow seams.
	WallRunClearance = 0.42,
	WallRunSample = 0.55,
	WallRunResponse = 16,
	WallRunPush = 6,
	-- A first run ramps from the speed it was entered with up to this.
	WallRunSpeed = 48,
	WallRunRampTime = 0.6,
	WallRunMinSpeed = 8,
	WallRunDuration = 1.5,
	WallRunGrace = 0.22,
	-- Share of gravity held off during the grace after a wall ends.
	WallRunEndSupport = 0.5,
	-- A first catch refuses a wish this far off the wall, or moving off it this fast.
	WallRunLeaveDot = 0.05,
	WallRunLeaveSpeed = 1,
	-- A first contact this close to parallel (cosine, about 46 degrees) keeps this share of its speed.
	WallRunEntryDot = 0.7,
	WallRunEntryKeep = 0.95,
	-- Steeper than that the share kept eases down, to this at about 65 degrees.
	WallRunSteepDot = 0.42,
	WallRunSteepKeep = 0.75,
	-- A first catch wants the view at least this much along the run, so backing or strafing past a
	-- wall does not grab it.
	WallRunEntryLook = 0.3,
	WallRunAccel = 165,
	-- A run lifts, then sags harder the older it gets, so the end can be felt coming.
	WallRunGravity = 14,
	WallRunEndGravity = 30,
	WallRunFall = 14,
	WallRunLift = 12,
	WallRunCatchTime = 0.25,
	WallRunCatchAccel = 260,
	WallRunMinHeight = 2,
	-- Studs of wall that must lie ahead before a new run starts.
	WallRunMinLength = 4,
	-- Running this long earns one more kick at the limit.
	WallRunEarn = 0.25,
	WallRunCornerKeep = 0.85,
	-- Each kick since landing raises the next run's speed. Past two it lifts less, down to nothing,
	-- so kicking between two close walls cannot climb forever.
	WallRunChainSpeed = 3,
	WallRunChainMax = 52,
	WallChainFade = 0.15,
	WallChainFloor = 0,
	WallRunPull = 1.5,
	-- The run keeps the root centre this far off the outermost relief on the wall (frames, ribs,
	-- ledges), up to WallReliefMax deep. Deeper is an obstacle.
	WallClear = 1.4,
	WallReliefMax = 3.2,
	-- How far the wall being run on may be: deepest relief, the clearance and a margin.
	WallHoldDistance = 4.95,
	WallHoverTime = 0.08,
	WallHoverIn = 3,
	WallHoverOut = 12,
	-- Something standing out closer than WallHoverNear studs ahead may be dodged faster than that.
	-- The body reaches it WallHoverLead studs early, and sideways speed otherwise changes this fast.
	WallHoverUrgent = 18,
	-- Trim this shallow (studs to move out) is only ever stepped round this softly.
	WallHoverShallow = 1.1,
	WallHoverSoft = 4,
	WallHoverNear = 12,
	WallHoverLead = 1,
	WallHoverEase = 60,
	WallHoverBrake = 500,
	-- Openings in the wall up to this long are run across.
	WallGapBridge = 5,
	-- A run also holds on a face found this far under the root.
	WallRunLowHold = 1,
	WallRunIntent = 0.4,
	-- Mid run, turning the view this far off the wall keeps the run, so a kick can be aimed.
	WallRunLookAway = 0.97,
	WallRunBank = 7,
	WallBankEase = 14,
	WallMaxUpDot = 0.2,
	-- Running past an open portal, a wish this far into the wall goes in instead.
	PortalSteerIn = 0.7,
	SameWallDot = 0.95,
	WallJumpImpulse = 26,
	WallJumpUp = 44,
	WallJumpMaxAngle = 75,
	WallCooldown = 0.25,
	WallDuration = 0.14,
	MaxWallJumps = 2,
	MantleDuration = 0.55,
	MantleCooldown = 0.7,
	MantleMaxHeight = 6.5,
	MantleMinHeight = 0.65,
	MantleApproach = 0.55,
	MantleReach = 1.5,
	MantleInset = 1.65,
	MantleLift = 0.65,
	MantleSpeed = 27,
	MantleAccel = 480,
	MantleResponse = 16,
	MantleArrival = 0.55,
	SprintFovDelta = 5,
	SlideFovDelta = 8,
	SlideCameraDrop = 0.65,
	CameraEase = 0.085,
})
