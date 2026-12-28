--!strict
local V = require("@lune/roblox").Vector3.new
local Rules = require("../src/simulation/MovementRules")
local config = require("../src/shared/Config/MovementConfig")
local zero = V(0, 0, 0)
local gravity = V(0, -196.2, 0)
local function near(a: number, b: number)
	return math.abs(a - b) <= 0.001
end
local distances: { [number]: number } = {}
for _, hz in { 30, 60, 120 } do
	local function run(o, previous)
		local isSlide = o.slideAge ~= nil
		local s = previous
			or {
				State = if isSlide then "Slide" elseif o.air or o.landing then "Airborne" else "Idle",
				StateAt = if isSlide then (o.now or 10) - o.slideAge else 0,
				PrevButtons = o.PrevButtons or 0,
				WasGrounded = if isSlide then true else not (o.air or o.landing),
				JumpAvailable = isSlide or o.ledgeAge ~= nil or not o.air,
				CoyoteUntil = if o.ledgeAge then 10 - o.ledgeAge + 0.10 else -1,
				BufferUntil = if o.bufferAge then 10 - o.bufferAge + 0.12 else -1,
				SlideReadyAt = o.SlideReadyAt or 0,
				Fuel = o.Fuel or 100,
				JetReadyAt = o.JetReadyAt or 0,
				JetArmed = o.JetArmed ~= false,
				WallCount = o.WallCount or 0,
				WallReadyAt = o.WallReadyAt or 0,
				LastWallNormal = o.LastWallNormal or zero,
				RunNormal = o.RunNormal or zero,
				RunUntil = o.RunUntil or -1,
				WallSeenUntil = o.WallSeenUntil or -1,
				MantleTarget = o.MantleTarget or zero,
				MantleReadyAt = o.MantleReadyAt or 0,
			}
		return Rules.Step(s, {
			now = o.now or 10,
			dt = o.dt or (1 / hz),
			velocity = o.velocity or zero,
			normal = o.normal or V(0, 1, 0),
			up = V(0, 1, 0),
			wish = if o.missingWish then nil else o.wish or zero,
			grounded = not o.air,
			buttons = o.buttons or 0,
			sprint = o.sprint or false,
			gravity = o.gravity or gravity,
			passiveTangentAccel = o.passiveTangentAccel or zero,
			wallNormal = o.wallNormal,
			wallGap = o.wallGap,
			barrier = o.barrier,
			mantleTarget = o.mantleTarget,
			position = o.position or zero,
			look = o.look,
			height = o.height,
			brush = o.brush,
			gaps = o.gaps,
		}, config)
	end
	local takeoff = run({ buttons = 1 })
	assert(
		takeoff.kick.Y == 50 and takeoff.next.JetReadyAt == 10.14,
		"Space jump delays held jetpack by 140 ms"
	)
	assert(near(run({ wish = V(1, 0, 1) }).drive.Magnitude, 27), "diagonal walking")
	assert(near(run({ wish = V(1, 0, 1), sprint = true }).drive.Magnitude, 41), "sprint")
	assert(run({ wish = V(0 / 0, 0, 1) }).drive.Magnitude == 0)
	assert(run({ missingWish = true }).drive.Magnitude == 0)
	assert(run({ buttons = 1, PrevButtons = 1 }).kick.Magnitude == 0)
	assert(run({ air = true, ledgeAge = 0.09, buttons = 1 }).kick.Y == 50)
	assert(run({ air = true, ledgeAge = 0.11, buttons = 1 }).kick.Y == 0)
	assert(run({ landing = true, bufferAge = 0.11 }).kick.Y == 50)
	assert(run({ landing = true, bufferAge = 0.13 }).kick.Y == 0)
	assert(run({ air = true, velocity = V(44, 0, 0) }).accel.Magnitude == 0)
	local left = run({ air = true }, run({}).next)
	local jump = run({ air = true, buttons = 1, now = 10.05, velocity = V(35, -10, 0) }, left.next)
	assert(jump.kick == V(0, 60, 0) and not jump.next.JumpAvailable)
	assert(
		run({ air = true, buttons = 1, now = 10.05, velocity = V(35, -10, 0) }, left.next).kick == jump.kick,
		"replay"
	)
	assert(run({ air = true, buttons = 1, now = 10.3 }, left.next).kick.Y == 0, "frame spike")
	local buffered = run({ air = true, buttons = 1 })
	local land = run({ buttons = 1, now = 10.08 }, buffered.next)
	assert(land.kick.Y == 50 and land.next.BufferUntil < 0)
	assert(run({ buttons = 1, now = 10.6 }, land.next).kick.Y == 0, "held repeat")
	assert(near(run({ air = true, wish = V(1, 0, 0) }).accel.X, 56))

	-- Exact coyote deadline is inclusive; strictly past disarms jump availability.
	local leftAt10 = run({ air = true, now = 10 }, run({ now = 9.9 }).next)
	local coyoteDeadline = leftAt10.next.CoyoteUntil
	assert(coyoteDeadline == 10 + config.CoyoteTime, "coyote deadline set on ledge exit")
	local coyoteExpiredNoPress = run({ air = true, now = coyoteDeadline + 1e-6 }, leftAt10.next)
	assert(not coyoteExpiredNoPress.next.JumpAvailable, "coyote disarms after expiry")
	local coyoteAtEdge = run({ air = true, now = coyoteDeadline, buttons = 1 }, leftAt10.next)
	assert(
		coyoteAtEdge.kick.Y == config.JumpSpeed
			and not coyoteAtEdge.next.JumpAvailable
			and coyoteAtEdge.next.CoyoteUntil == -1
			and coyoteAtEdge.next.BufferUntil == -1,
		"coyote jump succeeds at exact deadline"
	)
	local coyotePastEdge = run({ air = true, now = coyoteDeadline + 1e-6, buttons = 1 }, leftAt10.next)
	assert(
		coyotePastEdge.kick.Y == 0
			and not coyotePastEdge.next.JumpAvailable
			and coyotePastEdge.next.BufferUntil == coyoteDeadline + 1e-6 + config.JumpBuffer,
		"coyote jump fails past deadline but still buffers for landing"
	)

	-- Exact buffer deadline is inclusive; strictly past clears BufferUntil.
	local bufferedAt10 = run({ air = true, now = 10, buttons = 1 })
	local bufferDeadline = bufferedAt10.next.BufferUntil
	assert(bufferDeadline == 10 + config.JumpBuffer, "buffer deadline set on press")
	local bufferAtEdge = run({ now = bufferDeadline, buttons = 1 }, bufferedAt10.next)
	assert(
		bufferAtEdge.kick.Y == config.JumpSpeed
			and not bufferAtEdge.next.JumpAvailable
			and not bufferAtEdge.next.WasGrounded
			and bufferAtEdge.next.BufferUntil == -1
			and bufferAtEdge.next.CoyoteUntil == -1
			and bufferAtEdge.next.State == "Airborne",
		"buffered jump succeeds at exact deadline"
	)
	local bufferPastEdge = run({ now = bufferDeadline + 1e-6, buttons = 1 }, bufferedAt10.next)
	assert(
		bufferPastEdge.kick.Y == 0
			and bufferPastEdge.next.JumpAvailable
			and bufferPastEdge.next.BufferUntil == -1
			and bufferPastEdge.next.State == "Idle",
		"buffered jump fails past deadline and lands cleanly"
	)
	local bufferExpiredAir = run({ air = true, now = bufferDeadline + 1e-6, buttons = 1 }, bufferedAt10.next)
	assert(bufferExpiredAir.next.BufferUntil == -1, "expired buffer clears mid-air")

	-- Jump consumption, no coyote after consumed jump, rearming on land, and non-jump bit masking.
	local groundIdle = run({ now = 20 })
	local groundJump = run({ now = 20.1, buttons = 1, velocity = V(12, 0, 0) }, groundIdle.next)
	assert(
		groundJump.kick == V(0, config.JumpSpeed, 0)
			and groundJump.next.State == "Airborne"
			and groundJump.next.StateAt == 20.1
			and not groundJump.next.WasGrounded
			and not groundJump.next.JumpAvailable
			and groundJump.next.CoyoteUntil == -1
			and groundJump.next.BufferUntil == -1,
		"ground jump consumes availability and updates StateAt"
	)
	local airAfterRelease = run({ air = true, now = 20.2, buttons = 0 }, groundJump.next)
	local airSecondPress = run({ air = true, now = 20.25, buttons = 1 }, airAfterRelease.next)
	assert(
		airSecondPress.kick.Magnitude == 0
			and not airSecondPress.next.JumpAvailable
			and airSecondPress.next.BufferUntil == 20.25 + config.JumpBuffer,
		"consumed jump cannot fire again in air"
	)
	local consumedLedge = run({ air = true, now = 20.3, buttons = 1 }, {
		State = "Idle",
		StateAt = 0,
		PrevButtons = 0,
		WasGrounded = true,
		JumpAvailable = false,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 100,
		JetReadyAt = 0,
		JetArmed = true,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = zero,
		RunUntil = -1,
		WallSeenUntil = -1,
		MantleTarget = zero,
		MantleReadyAt = 0,
	})
	assert(
		consumedLedge.kick.Magnitude == 0
			and not consumedLedge.next.JumpAvailable
			and consumedLedge.next.CoyoteUntil == -1,
		"leaving support without JumpAvailable grants no coyote window"
	)
	local landedRearm = run({ now = 20.5, buttons = 0 }, airAfterRelease.next)
	assert(
		landedRearm.next.JumpAvailable
			and landedRearm.next.WasGrounded
			and landedRearm.next.CoyoteUntil == -1
			and landedRearm.next.State == "Idle"
			and landedRearm.next.StateAt == 20.5,
		"landing rearms jump availability"
	)
	local rearmedJump = run({ now = 20.6, buttons = 1 }, landedRearm.next)
	assert(rearmedJump.kick.Y == config.JumpSpeed, "rearmed jump fires on fresh press")
	local nonJumpToggle = run({ now = 20.7, buttons = 2, PrevButtons = 0 })
	assert(
		nonJumpToggle.kick.Magnitude == 0 and nonJumpToggle.next.PrevButtons == 2,
		"non-jump bits do not trigger jump"
	)
	local holdJumpToggleOther = run({ now = 20.8, buttons = 3, PrevButtons = 1 })
	assert(
		holdJumpToggleOther.kick.Magnitude == 0 and holdJumpToggleOther.next.PrevButtons == 3,
		"toggling other buttons while holding jump never retriggers jump"
	)

	-- Air steering cap when overspeed and at WalkSpeed, plus vertical velocity isolation.
	local dt = 1 / hz
	local perpOver = run({ air = true, velocity = V(44, -60, 0), wish = V(0, 0, 1) })
	local perpOverNext = V(44, 0, 0) + perpOver.accel * dt
	assert(
		near(perpOverNext.Magnitude, 44)
			and perpOver.accel.Z > 0
			and perpOver.accel.X < 0
			and perpOver.accel.Y == 0,
		"overspeed perpendicular air steer caps horizontal speed and ignores vertical velocity"
	)
	local diagOver = run({ air = true, velocity = V(44, 0, 0), wish = V(1, 0, 1) })
	assert(
		diagOver.accel.Magnitude == 0,
		"overspeed diagonal wish with dot product above WalkSpeed adds no acceleration"
	)
	local angledOver = run({ air = true, velocity = V(44, 0, 0), wish = V(0.4, 0, 0.9) })
	local angledOverNext = V(44, 0, 0) + angledOver.accel * dt
	assert(
		near(angledOverNext.Magnitude, 44)
			and angledOver.accel.Z > 0
			and angledOver.accel.X < 0
			and angledOver.accel.Y == 0,
		"overspeed angled air steer caps horizontal speed when gain is positive"
	)
	assert(
		run({ air = true, velocity = V(44, 0, 0), wish = V(1, 0, 0) }).accel.Magnitude == 0,
		"overspeed forward air wish adds no speed"
	)
	local perpAtWalk = run({ air = true, velocity = V(config.WalkSpeed, 0, 0), wish = V(0, 0, 1) })
	local perpAtWalkNext = V(config.WalkSpeed, 0, 0) + perpAtWalk.accel * dt
	assert(
		near(perpAtWalkNext.Magnitude, config.WalkSpeed) and perpAtWalk.accel.Z > 0,
		"air steer at WalkSpeed caps horizontal speed at WalkSpeed"
	)
	local belowWalk = run({ air = true, velocity = V(20, 0, 0), wish = V(1, 0, 0) })
	assert(near(belowWalk.accel.X, config.AirAccel), "below WalkSpeed accelerates at full AirAccel")

	-- Analog input, exact deadzone, infinite rejection, vertical wish, and over-unit clamping.
	local atDeadzone = run({ wish = V(config.MoveDeadzone, 0, 0) })
	assert(
		atDeadzone.drive.Magnitude == 0 and atDeadzone.next.State == "Idle",
		"exact deadzone is treated as neutral"
	)
	assert(
		run({ air = true, wish = V(config.MoveDeadzone, 0, 0) }).accel.Magnitude == 0,
		"exact deadzone in air adds no acceleration"
	)
	assert(
		run({ wish = V(math.huge, 0, 0) }).drive.Magnitude == 0
			and run({ wish = V(-math.huge, 0, 0) }).drive.Magnitude == 0,
		"infinite wish rejected"
	)
	assert(
		run({ wish = V(0, 1, 0) }).drive.Magnitude == 0
			and run({ air = true, wish = V(0, 1, 0) }).accel.Magnitude == 0,
		"pure vertical wish ignored"
	)
	local justAboveDeadzone = run({ wish = V(0.11, 0, 0) })
	assert(
		near(justAboveDeadzone.drive.X, config.WalkSpeed * 0.11) and justAboveDeadzone.next.State == "Walk",
		"just above deadzone preserves analog magnitude"
	)
	local halfWalk = run({ wish = V(0.5, 0, 0) })
	assert(
		near(halfWalk.drive.X, config.WalkSpeed * 0.5) and halfWalk.next.State == "Walk",
		"half-stick walk scales drive"
	)
	local halfSprint = run({ wish = V(0.5, 0, 0), sprint = true })
	assert(
		near(halfSprint.drive.X, config.SprintSpeed * 0.5) and halfSprint.next.State == "Sprint",
		"half-stick sprint scales drive"
	)
	local overUnit = run({ wish = V(2, 0, 0), sprint = true })
	assert(near(overUnit.drive.X, config.SprintSpeed), "over-unit wish clamps to unit disk")
	local halfAirRest = run({ air = true, wish = V(0.5, 0, 0) })
	assert(near(halfAirRest.accel.X, config.AirAccel), "half-stick air accelerates from rest")
	local halfAirNearCap =
		run({ air = true, velocity = V(config.WalkSpeed * 0.5 - 0.1, 0, 0), wish = V(0.5, 0, 0) })
	assert(near(halfAirNearCap.accel.X, 0.1 / dt), "half-stick air clamps gain to analog WalkSpeed target")
	assert(
		run({ air = true, velocity = V(config.WalkSpeed * 0.5, 0, 0), wish = V(0.5, 0, 0) }).accel.Magnitude
			== 0,
		"half-stick air stops accelerating at analog target"
	)

	-- Reversal intent on ground (immediate opposite target drive) and in air (full AirAccel).
	local revWalk = run({ velocity = V(config.WalkSpeed, 0, 0), wish = V(-1, 0, 0) })
	assert(
		near(revWalk.drive.X, -config.WalkSpeed) and revWalk.next.State == "Walk",
		"ground walk reversal targets opposite speed"
	)
	local revSprint = run({ velocity = V(config.SprintSpeed, 0, 0), wish = V(-1, 0, 0), sprint = true })
	assert(
		near(revSprint.drive.X, -config.SprintSpeed) and revSprint.next.State == "Sprint",
		"ground sprint reversal targets opposite speed"
	)
	local revAirOver = run({ air = true, velocity = V(44, 0, 0), wish = V(-1, 0, 0) })
	assert(
		near(revAirOver.accel.X, -config.AirAccel) and revAirOver.accel.Y == 0,
		"air overspeed reversal accelerates opposite at full AirAccel"
	)
	local revAirWalk = run({ air = true, velocity = V(config.WalkSpeed, 0, 0), wish = V(-1, 0, 0) })
	assert(
		near(revAirWalk.accel.X, -config.AirAccel),
		"air walk reversal accelerates opposite at full AirAccel"
	)

	-- Respawn latch: held buttons latched in initial PrevButtons never fire on spawn or landing.
	local respawnSnapshot = {
		State = "Airborne",
		StateAt = 30,
		PrevButtons = 1,
		WasGrounded = false,
		JumpAvailable = false,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 100,
		JetReadyAt = 0,
		JetArmed = false,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = zero,
		RunUntil = -1,
		WallSeenUntil = -1,
		MantleTarget = zero,
		MantleReadyAt = 0,
	}
	local spawnAir = run({ air = true, now = 30.05, buttons = 1 }, respawnSnapshot)
	assert(
		spawnAir.kick.Magnitude == 0
			and spawnAir.next.BufferUntil == -1
			and spawnAir.next.PrevButtons == 1
			and spawnAir.next.StateAt == 30,
		"respawn latched jump does not buffer or launch in air"
	)
	local spawnLand = run({ now = 30.1, buttons = 1 }, spawnAir.next)
	assert(
		spawnLand.kick.Magnitude == 0
			and spawnLand.next.JumpAvailable
			and spawnLand.next.BufferUntil == -1
			and spawnLand.next.State == "Idle"
			and spawnLand.next.StateAt == 30.1,
		"respawn latched jump does not fire on landing"
	)
	local spawnRelease = run({ now = 30.2, buttons = 0 }, spawnLand.next)
	assert(
		spawnRelease.kick.Magnitude == 0
			and spawnRelease.next.PrevButtons == 0
			and spawnRelease.next.StateAt == 30.1,
		"releasing latched jump stays in Idle without resetting StateAt"
	)
	local spawnFreshJump = run({ now = 30.25, buttons = 1 }, spawnRelease.next)
	assert(spawnFreshJump.kick.Y == config.JumpSpeed, "fresh press after respawn release jumps")

	-- Rollback immutability: frozen inputs never mutate and branching replays stay isolated.
	local saved = table.freeze({
		State = "Idle",
		StateAt = 40,
		PrevButtons = 0,
		WasGrounded = true,
		JumpAvailable = true,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 100,
		JetReadyAt = 0,
		JetArmed = true,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = zero,
		RunUntil = -1,
		WallSeenUntil = -1,
		MantleTarget = zero,
		MantleReadyAt = 0,
	})
	local frameLeave = table.freeze({
		now = 40.05,
		dt = dt,
		velocity = V(10, 0, 0),
		wish = V(1, 0, 0),
		normal = V(0, 1, 0),
		up = V(0, 1, 0),
		grounded = false,
		buttons = 0,
		sprint = false,
		gravity = gravity,
		passiveTangentAccel = zero,
		position = zero,
	})
	local leftFrozen = Rules.Step(saved, frameLeave, config)
	local leftSnapshot = table.freeze(leftFrozen.next)
	local branchA = Rules.Step(
		leftSnapshot,
		table.freeze({
			now = 40.08,
			dt = dt,
			velocity = V(10, -2, 0),
			wish = V(1, 0, 0),
			normal = V(0, 1, 0),
			up = V(0, 1, 0),
			grounded = false,
			buttons = 1,
			sprint = false,
			gravity = gravity,
			passiveTangentAccel = zero,
			position = zero,
		}),
		config
	)
	local branchB = Rules.Step(
		leftSnapshot,
		table.freeze({
			now = 40.08 + config.CoyoteTime,
			dt = dt,
			velocity = V(10, -10, 0),
			wish = V(0, 0, 0),
			normal = V(0, 1, 0),
			up = V(0, 1, 0),
			grounded = false,
			buttons = 1,
			sprint = false,
			gravity = gravity,
			passiveTangentAccel = zero,
			position = zero,
		}),
		config
	)
	local replayA = Rules.Step(
		leftSnapshot,
		table.freeze({
			now = 40.08,
			dt = dt,
			velocity = V(10, -2, 0),
			wish = V(1, 0, 0),
			normal = V(0, 1, 0),
			up = V(0, 1, 0),
			grounded = false,
			buttons = 1,
			sprint = false,
			gravity = gravity,
			passiveTangentAccel = zero,
			position = zero,
		}),
		config
	)
	assert(
		saved.State == "Idle"
			and saved.StateAt == 40
			and saved.WasGrounded
			and saved.JumpAvailable
			and saved.CoyoteUntil == -1
			and leftSnapshot.State == "Airborne"
			and leftSnapshot.StateAt == 40.05
			and leftSnapshot.CoyoteUntil == 40.05 + config.CoyoteTime
			and leftSnapshot.JumpAvailable
			and branchA.kick.Y == config.JumpSpeed + 2
			and branchA.next.StateAt == 40.05
			and not branchA.next.JumpAvailable
			and branchB.kick.Y == 0
			and not branchB.next.JumpAvailable
			and replayA.kick == branchA.kick
			and replayA.accel == branchA.accel
			and replayA.next.BufferUntil == branchA.next.BufferUntil
			and replayA.next.CoyoteUntil == branchA.next.CoyoteUntil
			and replayA.next.JumpAvailable == branchA.next.JumpAvailable,
		"rollback replay is immutable and deterministic"
	)

	-- Reversal braking cutoff: ignore tiny residual velocity while still braking real reversals.
	local residualVel = V(-0.000468, 0, -0.000466)
	local diagTarget = V(1, 0, 1).Unit
	local brakeCutoff = config.GroundDecel * dt
	assert(
		not Rules.shouldBrake(residualVel, diagTarget, config.GroundDecel, dt),
		"tiny negative residue does not trigger reversal braking"
	)
	local exactCutoff = 2
	assert(
		not Rules.shouldBrake(V(-exactCutoff, 0, 0), V(1, 0, 0), exactCutoff * hz, dt),
		"reverse speed at exact one-step cutoff does not brake"
	)
	assert(
		not Rules.shouldBrake(V(-brakeCutoff * 0.99, 0, 0), V(1, 0, 0), config.GroundDecel, dt),
		"reverse speed inside one-step cutoff does not brake"
	)
	assert(
		Rules.shouldBrake(V(-brakeCutoff * 1.01, 0, 0), V(1, 0, 0), config.GroundDecel, dt),
		"reverse speed past one-step cutoff brakes"
	)
	assert(
		Rules.shouldBrake(V(-config.WalkSpeed, 0, 0), V(1, 0, 0), config.GroundDecel, dt),
		"walk reverse velocity brakes"
	)
	assert(
		Rules.shouldBrake(V(-config.SprintSpeed, 0, 0), V(1, 0, 0), config.GroundDecel, dt),
		"sprint reverse velocity brakes"
	)
	assert(
		Rules.shouldBrake(-diagTarget * config.SprintSpeed, diagTarget, config.GroundDecel, dt),
		"diagonal sprint reverse velocity brakes"
	)
	assert(not Rules.shouldBrake(zero, diagTarget, config.GroundDecel, dt), "zero velocity does not brake")
	assert(
		not Rules.shouldBrake(diagTarget * config.SprintSpeed, diagTarget, config.GroundDecel, dt),
		"forward velocity does not brake"
	)

	-- M2: Slide entry, caps, jump exit, seam/impact, cooldown and flat/slope integration.
	local fullSprint = run({ now = 0, wish = V(1, 0, 0), sprint = true })
	assert(fullSprint.drive == V(41, 0, 0), "full sprint before slide")
	local slideEntry = run({ now = 1, velocity = fullSprint.drive, buttons = 2 }, fullSprint.next)
	assert(
		slideEntry.kick == V(12, 0, 0)
			and slideEntry.next.State == "Slide"
			and slideEntry.drive.Magnitude == 0
			and slideEntry.accel.Magnitude == 0,
		"slide entry adds 12 studs/s tangent kick with zero continuous drive"
	)
	assert(run({ velocity = V(27, 0, 0), buttons = 2 }).next.State ~= "Slide", "below SlideMinSpeed rejected")
	local earlyCtrl = run({ velocity = V(26, 0, 0), buttons = 2, sprint = true, wish = V(1, 0, 0) }).next
	local function accelerate(now, buttons)
		return run({ now = now, velocity = V(34, 0, 0), buttons = buttons }, earlyCtrl).next.State
	end
	assert(accelerate(10.06, 2) == "Slide", "a held early press catches sprint speed")
	assert(accelerate(10.06, 0) ~= "Slide" and accelerate(10.2, 2) ~= "Slide", "release or timeout cancels")
	local function exitSpeed(wish)
		local v = V(50, 0, 0)
		local result = run({ slideAge = 0.2, velocity = v, PrevButtons = 2, wish = wish, sprint = true })
		return (v + result.accel / hz).X
	end
	assert(exitSpeed(V(1, 0, 0)) > 46, "exiting with forward held sheds excess speed gradually")
	local expiredSlide = run({
		slideAge = 1.06,
		velocity = V(32, 0, 0),
		wish = V(1, 0, 0),
		buttons = 2,
		PrevButtons = 2,
		sprint = true,
	})
	assert(
		expiredSlide.next.State == "Sprint" and expiredSlide.accel.X > 0 and expiredSlide.accel.X / hz < 2,
		"a full slide eases back to sprint speed"
	)
	assert(near(exitSpeed(zero), 50 - config.GroundDecel / hz), "releasing movement still brakes")
	assert(run({ velocity = V(70, 0, 0), buttons = 2 }).kick.X == 0, "overspeed slide adds no kick")
	assert(
		run({ velocity = V(70, 0, 0), buttons = 2 }).next.State == "Slide",
		"overspeed slide still enters Slide while preserving speed"
	)
	assert(
		near(run({ velocity = V(60, 0, 0), buttons = 2 }).kick.X, 4),
		"slide kick clamps to SlideMaxSpeed headroom"
	)
	local slideJump = run({ slideAge = 0.5, velocity = V(32, 0, 0), buttons = 3, PrevButtons = 2 })
	assert(
		slideJump.kick == V(0, 50, 0)
			and slideJump.next.State == "Airborne"
			and near(slideJump.next.SlideReadyAt, 10 + config.SlideCooldown),
		"jump wins over slide, preserves XZ and starts cooldown"
	)
	local seam = run({ slideAge = 0.2, velocity = V(21, 0, 0), buttons = 2, PrevButtons = 2 })
	assert(seam.kick.Magnitude == 0 and seam.accel.X <= 0, "seam impact never restores slide speed")
	local lip = run({ slideAge = 0.2, velocity = V(42, 12, 0), buttons = 2, PrevButtons = 2 })
	assert(
		lip.next.State == "Slide" and near(lip.accel.Y / hz, -12) and lip.accel.X < 0,
		"damp a supported bump without adding speed"
	)
	assert(
		run({ slideAge = 0.2, velocity = V(4, 0, 0), buttons = 2 }).next.State ~= "Slide",
		"low speed exits"
	)
	assert(
		run({ slideAge = 0.2, velocity = V(16, 0, 0), buttons = 2, PrevButtons = 2 }).next.State ~= "Slide",
		"exact SlideExitSpeed exits"
	)
	assert(
		run({ slideAge = 1.049, velocity = V(32, 0, 0), buttons = 2, PrevButtons = 2 }).next.State == "Slide",
		"slide continues just before 1.05 seconds"
	)
	local started = run({ now = 1, velocity = V(36, 0, 0), buttons = 2 }).next
	assert(started.State == "Slide")
	local deadline = started.StateAt + 1.05
	local expired = run({ now = deadline, velocity = V(22, 0, 0), buttons = 2 }, started).next
	assert(
		expired.State ~= "Slide" and expired.SlideReadyAt == deadline + config.SlideCooldown,
		"slide deadline"
	)
	local releasedSlide = run({ slideAge = 0.2, velocity = V(32, 0, 0), buttons = 0, PrevButtons = 2 })
	assert(
		releasedSlide.next.State ~= "Slide"
			and near(releasedSlide.next.SlideReadyAt, 10 + config.SlideCooldown),
		"releasing slide exits and starts cooldown"
	)
	assert(
		run({ velocity = V(36, 0, 0), buttons = 2, now = 10.349 }, releasedSlide.next).next.State ~= "Slide",
		"repeated slide press at 0.349 s after exit fails"
	)
	assert(
		run({ velocity = V(36, 0, 0), buttons = 2, now = 10.35 }, releasedSlide.next).next.State == "Slide",
		"repeated slide press at 0.35 s after exit succeeds"
	)
	local airExit = run({ slideAge = 0.2, air = true, velocity = V(32, 8, 0), buttons = 2, PrevButtons = 2 })
	assert(
		airExit.next.State == "Airborne" and near(airExit.next.SlideReadyAt, 10 + config.SlideCooldown),
		"losing support during slide starts cooldown and enters Airborne"
	)
	assert(
		run({ landing = true, velocity = V(36, 0, 0), buttons = 2 }).next.State ~= "Slide",
		"newly landed character defers slide until next press"
	)
	-- Camera yaw / wish cannot redirect Slide.
	local steerSlide =
		run({ slideAge = 0.2, velocity = V(32, 0, 0), wish = V(0, 0, 1), buttons = 2, PrevButtons = 2 })
	assert(near(steerSlide.accel.Z, 0) and steerSlide.drive.Magnitude == 0, "wish cannot redirect slide")

	-- Integrate from the measured sprint plus the entry kick, including a fractional final tick.
	local slideV = fullSprint.drive + slideEntry.kick
	assert(slideV == V(53, 0, 0), "full sprint enters slide at 53")
	local tSim = 0
	local slideSnap = slideEntry.next
	while tSim < 0.50 - 1e-9 do
		local stepDt = math.min(dt, 0.50 - tSim)
		local res = Rules.Step(slideSnap, {
			now = slideEntry.next.StateAt + tSim + stepDt,
			dt = stepDt,
			velocity = slideV,
			normal = V(0, 1, 0),
			up = V(0, 1, 0),
			wish = V(0, 0, 1),
			grounded = true,
			buttons = 2,
			sprint = true,
			gravity = gravity,
			passiveTangentAccel = zero,
			position = zero,
		}, config)
		slideV = slideV + res.accel * stepDt
		slideSnap = res.next
		tSim += stepDt
	end
	assert(near(slideV.Magnitude, 43), "0.50s flat slide from 53 ends at 43")

	-- Slope response: downhill > flat > uphill at ±20 deg, plus passive subtraction.
	local ang = math.rad(20)
	local downNormal = V(math.sin(ang), math.cos(ang), 0)
	local downTangent = V(math.cos(ang), -math.sin(ang), 0)
	local upNormal = V(-math.sin(ang), math.cos(ang), 0)
	local upTangent = V(math.cos(ang), math.sin(ang), 0)
	local aDown = Rules.SlideAcceleration(downTangent * 32, downNormal, gravity, zero, dt, config)
	local aFlat = Rules.SlideAcceleration(V(32, 0, 0), V(0, 1, 0), gravity, zero, dt, config)
	local aUp = Rules.SlideAcceleration(upTangent * 32, upNormal, gravity, zero, dt, config)
	assert(
		aDown:Dot(downTangent) > aFlat.X and aFlat.X > aUp:Dot(upTangent),
		"downhill > flat > uphill slide acceleration"
	)
	local gDownTangent = gravity - downNormal * gravity:Dot(downNormal)
	local aDownComp = Rules.SlideAcceleration(downTangent * 32, downNormal, gravity, gDownTangent, dt, config)
	assert(
		near((aDownComp + gDownTangent - aDown).Magnitude, 0),
		"passive tangent acceleration is subtracted exactly once"
	)

	-- M3: holding Space after takeoff waits for the deadline, a fresh press in flight does not.
	local waiting = run({ air = true, now = 10.139, buttons = 1 }, takeoff.next)
	assert(
		waiting.next.State == "Airborne" and waiting.accel == zero and waiting.next.Fuel == 100,
		"jump grace"
	)
	local start = run({ air = true, now = 10.14, buttons = 1, wish = V(1, 0, 0) }, waiting.next)
	assert(
		start.next.State == "Jetpack" and near(start.next.Fuel, 100 - 50 * dt),
		"held Space engages at deadline"
	)
	assert(
		start.kick == zero and near(start.accel.X, 56) and near(start.accel.Y + gravity.Y, 270),
		"powered steering"
	)
	local released = run({ air = true, now = 10.14 + dt }, start.next)
	local boost =
		run({ air = true, now = start.next.StateAt + 0.10, buttons = 1, velocity = V(0, 19, 0) }, start.next)
	local cruise =
		run({ air = true, now = start.next.StateAt + 0.12, buttons = 1, velocity = V(0, 19, 0) }, boost.next)
	assert(boost.accel.Y > -gravity.Y and near(cruise.accel.Y, -gravity.Y), "ignition eases into cruise")
	local rising = run({ air = true, buttons = 1, velocity = V(0, 65, 0) })
	assert(rising.accel == zero and rising.kick == zero, "jet cannot stack on a faster launch")
	assert(
		released.next.State == "Airborne" and released.accel == zero and released.next.Fuel == start.next.Fuel,
		"release cuts thrust without airborne refill"
	)
	local tap = run({ air = true, now = 10.04 }, takeoff.next)
	local fresh = run({ air = true, now = 10.08, buttons = 1, velocity = V(0, -60, 0) }, tap.next)
	assert(
		fresh.next.State == "Jetpack" and fresh.kick == zero and near(fresh.accel.Y + gravity.Y, 270),
		"fresh airborne press starts immediately"
	)
	assert(
		not spawnAir.next.JetArmed
			and spawnAir.accel == zero
			and spawnAir.next.Fuel == 100
			and spawnRelease.next.JetArmed,
		"held respawn disarms until release"
	)
	local partial = { air = true, Fuel = 25 * dt, buttons = 1 }
	local a, b = run(partial), run(partial)
	assert(a.next.Fuel == 0 and near(a.accel.Y, (270 - gravity.Y) / 2), "last half tick receives half thrust")
	assert(a.next.Fuel == b.next.Fuel and a.accel == b.accel and a.kick == b.kick, "exhaustion replay")
	local empty = run({ air = true, now = 10 + dt, buttons = 1 }, a.next)
	assert(
		empty.next.State == "Airborne" and empty.accel == zero and empty.next.Fuel == 0,
		"empty tank cuts thrust"
	)
	local ledger = run({ air = true, now = 9, Fuel = 100 }).next
	local velocity = zero
	for i = 1, 2 * hz do
		local tick = run({ air = true, now = 9 + i * dt, buttons = 1, velocity = velocity }, ledger)
		velocity += (tick.accel + gravity) * dt
		assert(tick.kick == zero and velocity.Y <= 28.001, "no launch or speed overshoot")
		ledger = tick.next
		if i == math.floor(hz * 0.12) then
			assert(velocity.Y >= 26.99, "initial thrust feels distinct from cruise")
		end
		if i == hz then
			assert(near(ledger.Fuel, 50) and near(velocity.Y, 19), "one second of sustained flight")
		end
	end
	assert(near(ledger.Fuel, 0) and near(velocity.Y, 19), "full tank provides two seconds of flight")
	for i = 1, hz do
		ledger = run({ now = 11 + i * dt }, ledger).next
	end
	assert(near(ledger.Fuel, 40), "ground recovery is forty per second")
	assert(run({ Fuel = 99.99 }).next.Fuel == 100, "regen caps at capacity")
	-- Wall relief. The body is driven along +Z past a face with outward normal -X, using the run's
	-- own force: velocity and distance are integrated from it and the gaps come from a profile.
	do
		local h = V(-1, 0, 0)
		local onward = V(0, 0, 1)
		-- profile(z) is how far the relief sticks out at z, with nil gaps when there is no layer.
		local function gapsAt(profile, z: number, out: number)
			local gaps = {}
			local ends = { -1.5, 3, 6, 9, 12, 16, 20, 24, 28, 32, 36, 40 }
			for n = 1, #ends - 1 do
				local most = 0
				for i = 0, math.round((ends[n + 1] - ends[n]) * 4) do
					most = math.max(most, profile(z + ends[n] + i / 4))
				end
				table.insert(gaps, { at = math.max(ends[n], 0), gap = out - most })
			end
			return gaps
		end
		local function sim(profile, o)
			local out, z, t = o.out or 1.4, 0, 0
			local velocity = V(-(o.inward or 0), 0, o.speed or 48)
			local s = {
				State = "WallRun",
				StateAt = 9,
				PrevButtons = 0,
				WasGrounded = false,
				JumpAvailable = false,
				CoyoteUntil = -1,
				BufferUntil = -1,
				SlideReadyAt = 0,
				Fuel = 100,
				JetReadyAt = 0,
				JetArmed = true,
				WallCount = 0,
				WallReadyAt = 0,
				LastWallNormal = zero,
				RunNormal = h,
				RunUntil = 11.5,
				WallSeenUntil = 10.1,
				RunDir = onward,
				MantleTarget = zero,
				MantleReadyAt = 0,
			}
			if o.fresh then
				s.State, s.RunNormal, s.RunDir = "Airborne", zero, zero
				s.RunUntil, s.WallSeenUntil = 0, -1
			end
			local first, least, most, sideways, always = math.huge, math.huge, -math.huge, 0, true
			local quick, furthest = 0, 0
			local untils = s.RunUntil
			for _ = 1, math.floor((o.time or 1.2) * hz + 0.5) do
				local result = Rules.Step(s, {
					now = 10 + t,
					dt = 1 / hz,
					velocity = velocity,
					normal = V(0, 1, 0),
					up = V(0, 1, 0),
					wish = onward,
					grounded = false,
					buttons = 0,
					sprint = true,
					gravity = gravity,
					passiveTangentAccel = zero,
					wallNormal = h,
					position = zero,
					gaps = gapsAt(profile, z, out),
				}, config)
				s = result.next
				always = always and s.State == "WallRun"
				velocity += result.kick + (result.accel + gravity) / hz
				out += velocity:Dot(h) / hz
				z += velocity.Z / hz
				t += 1 / hz
				local clearance = out - profile(z)
				first = math.min(first, clearance)
				most = math.max(most, clearance)
				-- `quick` counts from the first step, `side` and clearance once the start is past.
				quick = math.max(quick, math.abs(velocity.X))
				furthest = math.max(furthest, out)
				if t > 0.5 then
					least = math.min(least, clearance)
					sideways = math.max(sideways, math.abs(velocity.X))
				end
				assert(o.fresh or s.RunUntil == untils, "hover changed the run's timer")
			end
			return {
				out = out,
				z = z,
				speed = velocity.Z,
				first = first,
				least = least,
				most = most,
				side = sideways,
				quick = quick,
				furthest = furthest,
				run = always,
			}
		end
		local function flat(_): number
			return 0
		end
		local function ribs(deep: number, every: number)
			return function(z: number): number
				return if z % every > every - 0.5 then deep else 0
			end
		end
		local function front(deep: number, long: number)
			return function(z: number): number
				return if z > 25 and z < 25 + long then deep else 0
			end
		end
		local level = sim(flat, {})
		assert(level.run and math.abs(level.out - 1.4) < 0.05, `flat wall settles at {level.out}`)
		assert(level.most < 1.45 and level.first > 1.35, "no oscillation on a flat wall")
		for _, profile in { ribs(1, 8), ribs(0.5, 4) } do
			local over = sim(profile, {})
			assert(over.run, "a rib ended the run")
			assert(over.least >= 1.3, `rib clearance {over.least}`)
			assert(math.abs(over.speed - level.speed) <= 0.1, "a rib cost speed")
			assert(over.side <= 4, `rib sideways {over.side}`)
			-- From the very first rib, not only once settled.
			assert(over.quick <= 4.1, `rib entry sideways {over.quick}`)
			assert(over.first >= 0.7, `first rib clearance {over.first}`)
		end
		for _, speed in { 48, 64 } do
			for _, case in { { front(1.35, 200), 1.25 }, { front(2, 30), 1.25 }, { front(3, 3), 1.1 } } do
				local over = sim(case[1], { speed = speed, time = 1 })
				assert(over.run, "relief ended the run")
				assert(over.least >= case[2], `clearance {over.least} under {case[2]} at {speed}`)
				assert(over.speed >= speed - 0.1, "relief cost speed")
			end
		end
		local beside = sim(ribs(1, 8), { out = 2.4 })
		assert(beside.run and beside.least >= 1.3, `entry beside a rib {beside.least}`)
		local fast = sim(flat, { out = 2.25, inward = 20 })
		assert(fast.run and fast.first >= 1.2, `fast entry {fast.first}`)
		local long = sim(front(1.35, 200), { time = 1.5, speed = 48 })
		distances[hz] = long.z
		local again = sim(front(1.35, 200), { time = 1.5, speed = 48 })
		assert(again.z == long.z and again.out == long.out, "replay gives the same result")
		assert(Rules.Hover({}, 48, config) == 0, "nothing read asks for nothing")
		assert(Rules.Hover({ { at = 20, gap = 1.4 - 80 } }, 48, config) == config.WallHoverOut, "capped")
		assert(Rules.Hover({ { at = 3, gap = 1.4 - 8 } }, 48, config) == config.WallHoverUrgent, "close")
		-- Relief that comes into sight from far off is stepped round gently, from the first step on.
		for _, case in { { 1.35, 4 }, { 3, 6 } } do
			local far = sim(function(z: number): number
				return if z > 45 then case[1] else 0
			end, { time = 1.3 })
			assert(far.quick <= case[2], `{case[1]} deep from afar moved {far.quick} sideways`)
			assert(far.speed >= 47.9 and far.least >= 1.25, `{case[1]} deep from afar: {far.least}`)
		end
		-- A run that starts close to a 3 deep frame moves out no faster than WallHoverUrgent. From 8 studs
		-- that is enough; closer than that the camera and the lens hiding have to cover the rest.
		for _, ahead in { 4, 6, 8, 10 } do
			local at = sim(function(z: number): number
				return if z >= ahead then 3 else 0
			end, { fresh = true, time = (ahead - 0.5) / 48 })
			assert(
				at.run and at.quick <= config.WallHoverUrgent + 0.1,
				`close entry moved {at.quick} sideways`
			)
			assert(at.out >= (if ahead >= 8 then 3.5 else 2.5), `only {at.out} out after {ahead} studs`)
			-- And does not overshoot off the wall past a narrow one.
			local post = sim(function(z: number): number
				return if z >= ahead and z < ahead + 1.5 then 3 else 0
			end, { fresh = true, time = 0.8 })
			assert(post.furthest <= config.WallHoldDistance - 0.1, `thrown {post.furthest} off the wall`)
		end
		-- A kick leaves at the same speed from a flat wall and from over deep relief.
		local function kickFrom(gap: number)
			return run({
				air = true,
				wallNormal = h,
				buttons = 1,
				velocity = onward * 48,
				RunNormal = h,
				RunUntil = 11,
				WallSeenUntil = 10.1,
				gaps = { { at = 0, gap = gap } },
			}).kick
		end
		assert(kickFrom(1.4) == kickFrom(4.4), "a kick is the same from any distance")
	end
	-- M4: vertical walls, one launch per press, and two different faces per airtime.
	local h = V(1, 0, 0)
	local along = V(0, 0, 1)
	local wallRun = run({ air = true, wallNormal = h, wish = along, velocity = along * 8 })
	assert(wallRun.next.State == "WallRun", "running along a wall engages at 8 studs/s")
	assert(
		wallRun.next.RunNormal == h and wallRun.next.RunUntil == 11.5,
		"run remembers its face and deadline"
	)
	assert(
		wallRun.accel.Z > 0 and wallRun.accel.Y > 0 and wallRun.accel.Y < -gravity.Y,
		"run accelerates along the wall under reduced gravity"
	)
	-- A 3 deep frame just ahead: the run waits until it is past. Trim, a far frame, or relief that goes
	-- on for good does not hold a run up.
	local function meets(gaps)
		return run({ air = true, wallNormal = h, wish = along, velocity = along * 48, gaps = gaps }).next.State
	end
	local clear, frame = { at = 16, gap = 1.4 }, -1.6
	assert(meets({ { at = 4, gap = frame }, clear }) ~= "WallRun", "caught in front of a deep frame")
	assert(meets({ { at = 4, gap = 0.6 }, clear }) == "WallRun", "trim holds nothing up")
	assert(
		meets({ { at = 24, gap = frame }, { at = 32, gap = 1.4 } }) == "WallRun",
		"a far frame is eased round"
	)
	assert(
		meets({ { at = 0, gap = frame }, { at = 16, gap = frame } }) == "WallRun",
		"a long ledge still runs"
	)
	assert(
		run({ air = true, wallNormal = h, wish = along, velocity = along * 7.99 }).next.State ~= "WallRun",
		"insufficient tangent speed"
	)
	assert(
		run({ air = true, wallNormal = h, wish = along, velocity = h * -36 }).next.State ~= "WallRun",
		"normal speed cannot start run"
	)
	local function beside(now, previous, wish, buttons, face)
		return run({
			air = true,
			now = now,
			wallNormal = face,
			wish = wish,
			velocity = along * 44,
			buttons = buttons,
		}, previous)
	end
	local atSpeed = beside(10.5, wallRun.next, along, 0, h)
	assert(
		atSpeed.next.State == "WallRun" and atSpeed.accel.Z > 0 and atSpeed.next.RunUntil == 11.5,
		"target speed and fixed duration"
	)
	local heldRun = run({
		air = true,
		wallNormal = h,
		wish = along,
		velocity = along * 24,
		buttons = 1,
		PrevButtons = 1,
		Fuel = 42,
	})
	assert(
		heldRun.next.State == "WallRun" and heldRun.next.Fuel == 42 and heldRun.kick == zero,
		"held Space does not spend fuel or kick"
	)
	local push = beside(10.6, atSpeed.next, along, 1, h)
	local pushReplay = beside(10.6, atSpeed.next, along, 1, h)
	assert(
		push.kick == pushReplay.kick and push.next.WallCount == 1 and pushReplay.next.WallCount == 1,
		"wall run kick replay"
	)
	local reverseRun = run({ air = true, wallNormal = -along, wish = -h, velocity = -h * 24 })
	assert(
		reverseRun.next.State == "WallRun" and reverseRun.accel.X < 0,
		"wall runs follow the other axis and direction"
	)
	assert(
		push.next.State == "WallJump" and push.kick == V(26, 44, 0) and push.next.Fuel == 100,
		"jump off preserves wall-run speed"
	)
	local seamGap = beside(10.51, atSpeed.next, along, 0, nil)
	local lateKick = beside(10.6, seamGap.next, along, 1, nil)
	assert(
		lateKick.next.State == "WallJump" and lateKick.kick == push.kick,
		"kick still works 100 ms after last contact"
	)
	assert(
		beside(11, seamGap.next, along, 1, nil).next.State ~= "WallJump",
		"wall contact eventually expires"
	)
	assert(
		beside(10.6, atSpeed.next, zero, 0, h).next.State ~= "WallRun",
		"releasing movement stops wall run"
	)
	assert(beside(10.6, atSpeed.next, h, 0, h).next.State ~= "WallRun", "steering away detaches")
	local endRun = beside(11.5, atSpeed.next, along, 0, h)
	assert(endRun.next.State ~= "WallRun", "wall run expires at 1.5 seconds")
	assert(beside(12, endRun.next, along, 0, h).next.State ~= "WallRun", "cannot refresh the same face")
	local grounded = run({ now = 12.1 }, endRun.next)
	assert(
		grounded.next.RunNormal == zero and grounded.next.WallSeenUntil < 0,
		"landing clears wall run contact"
	)
	assert(beside(12.3, grounded.next, along, 0, h).next.State == "WallRun", "landing allows same face again")

	local kick = run({ air = true, wallNormal = h, buttons = 1, velocity = V(-5, 0, 20) })
	assert(kick.kick == V(31, 44, 0) and kick.next.State == "WallJump", "fresh Space kicks off a wall")
	assert(
		kick.next.WallCount == 1 and kick.next.LastWallNormal == h and kick.next.WallReadyAt == 10.25,
		"wall history"
	)
	assert(
		kick.accel == zero and kick.next.Fuel == 100 and kick.next.BufferUntil == -1,
		"wall beats jet and clears buffer"
	)
	local fastWall = run({ air = true, wallNormal = h, buttons = 1, velocity = V(50, 60, 20) })
	assert(fastWall.kick == zero and fastWall.next.State == "WallJump", "preserve faster launch components")
	for _, face in { zero, V(0, 1, 0), V(0, -1, 0), V(1, 0.5, 0), V(0 / 0, 0, 0) } do
		assert(run({ air = true, wallNormal = face, buttons = 1 }).next.State ~= "WallJump", "invalid wall")
	end
	assert(
		run({ air = true, wallNormal = h, buttons = 1, PrevButtons = 1 }).kick == zero,
		"held jump does not kick"
	)
	assert(run({ air = true, wallNormal = h, bufferAge = 0.02 }).kick == zero, "no buffered wall kick")
	local wallLock = run({ air = true, now = 10.13, wallNormal = -h, wish = -h, buttons = 1 }, kick.next)
	assert(
		wallLock.next.State == "WallJump"
			and wallLock.accel == zero
			and wallLock.kick == zero
			and wallLock.next.Fuel == 100,
		"no steering or jet during wall lock"
	)
	local freeWall = run({ air = true, now = 10.14 }, wallLock.next)
	assert(freeWall.next.State == "Airborne", "wall lock expires at 140ms")
	local function nextWall(face, now, snapshot)
		return run({ air = true, now = now, wallNormal = face, buttons = 1 }, snapshot)
	end
	assert(nextWall(-h, 10.249, freeWall.next).kick == zero, "wall cooldown")
	assert(nextWall(h, 10.25, freeWall.next).kick == zero, "adjacent same-plane block")
	assert(nextWall(V(0.98, 0, 0.2).Unit, 10.25, freeWall.next).kick == zero, "near-parallel wall")
	local opposite = nextWall(-h, 10.25, freeWall.next)
	assert(
		opposite.kick == V(-26, 44, 0) and opposite.next.WallCount == 2,
		"opposite wall at cooldown deadline"
	)
	local secondRelease = run({ air = true, now = 10.45 }, opposite.next)
	assert(nextWall(h, 10.5, secondRelease.next).kick == zero, "third kick rejected")
	local reset = run({ now = 10.6 }, secondRelease.next)
	assert(reset.next.WallCount == 0 and reset.next.LastWallNormal == zero, "landing resets wall history")

	-- A valid ledge outranks a wall. Ground and coyote jumps outrank both.
	local top = V(3, 4, 0)
	local ledge = { air = true, buttons = 1, wallNormal = -h, wish = h, mantleTarget = top, Fuel = 24 }
	local climb = run(ledge)
	assert(
		climb.next.State == "Mantle" and climb.next.MantleTarget == top and climb.kick == zero,
		"mantle priority"
	)
	assert(
		climb.accel.Y > -gravity.Y and climb.next.Fuel == 24 and climb.next.WallCount == 0,
		"powered ascent without fuel or kick"
	)
	local replay = run(ledge)
	assert(
		replay.accel == climb.accel and replay.next.MantleTarget == top and replay.next.Fuel == 24,
		"mantle replay"
	)
	for _, direction in { zero, -h } do
		assert(
			run({ air = true, buttons = 1, wish = direction, mantleTarget = top }).next.State ~= "Mantle",
			"must move toward ledge"
		)
	end
	assert(
		run({ air = true, buttons = 1, wish = h, mantleTarget = top, MantleReadyAt = 10.01 }).next.State
			~= "Mantle",
		"mantle cooldown"
	)
	assert(
		run({ buttons = 1, wish = h, wallNormal = -h, mantleTarget = top }).kick.Y == 50,
		"ground jump priority"
	)
	assert(
		run({ air = true, ledgeAge = 0.09, buttons = 1, wish = h, wallNormal = -h, mantleTarget = top }).kick.Y
			== 50,
		"coyote priority"
	)
	local climbing = run({ air = true, now = 10.2, position = V(0, 2, 0) }, climb.next)
	assert(
		climbing.next.State == "Mantle" and climbing.next.MantleTarget == top,
		"retain the original target"
	)
	local blocked =
		run({ air = true, now = 10.3, position = V(0, 2, 0), wallNormal = h, buttons = 1 }, climbing.next)
	assert(
		blocked.next.State == "Mantle" and blocked.next.Fuel == 24 and blocked.kick == zero,
		"no jet or wall cancel"
	)
	local timeout = run({ air = true, now = 10.55, buttons = 1, wish = h, mantleTarget = top }, blocked.next)
	assert(timeout.next.State == "Airborne" and timeout.kick == zero, "mantle times out at 550ms")
	local heldLedge = run({ air = true, now = 12, buttons = 1, wish = h, mantleTarget = top }, timeout.next)
	assert(heldLedge.next.State ~= "Mantle", "held Space cannot restart a mantle")

	-- Carry a single snapshot through the full movement chain, injecting measured velocities.
	local sprint = run({ wish = h, sprint = true })
	local slide = run({ now = 10.3, velocity = sprint.drive, buttons = 2 }, sprint.next)
	local launch = run({ now = 10.5, velocity = h * 39, buttons = 3 }, slide.next)
	local jet = run({ now = 10.7, air = true, velocity = V(39, 11, 0), buttons = 1 }, launch.next)
	local coast = run({ now = 10.8, air = true }, jet.next)
	local rebound = nextWall(-h, 10.9, coast.next)
	assert(sprint.next.State == "Sprint" and slide.next.State == "Slide" and launch.kick.Y == 50)
	assert(
		jet.next.State == "Jetpack" and coast.next.State == "Airborne" and rebound.next.State == "WallJump"
	)
	assert(
		rebound.next.Fuel == jet.next.Fuel and rebound.next.WallCount == 1,
		"preserve spent fuel through wall jump"
	)

	-- Wall-run feel: the look aims the kick, and never adds speed.
	local out = V(1, 0, 0)
	local forth = V(0, 0, 1)
	local function lookKick(degrees)
		local r = math.rad(degrees)
		local velocity = forth * 44
		local result = run({
			air = true,
			wallNormal = out,
			buttons = 1,
			velocity = velocity,
			look = V(math.sin(r), 0, math.cos(r)),
		})
		return velocity + result.kick
	end
	for _, row in
		{
			{ 0, 26, 44 },
			{ 45, 36.13, 36.13 },
			{ 60, 44.26, 25.55 },
			{ 75, 49.36, 13.23 },
			{ 150, 49.36, 13.23 },
		}
	do
		local v = lookKick(row[1])
		assert(math.abs(v.X - row[2]) < 0.1 and math.abs(v.Z - row[3]) < 0.1, "look kick " .. row[1])
		assert(V(v.X, 0, v.Z).Magnitude <= math.sqrt(44 ^ 2 + 26 ^ 2) + 0.001, "kick adds no speed")
	end
	local into = run({ air = true, wallNormal = out, buttons = 1, velocity = forth * 44, look = -out })
	assert((into.kick - V(26, 44, 0)).Magnitude < 0.001, "looking into the wall gives the minimum angle")

	-- A point-mass run along one wall from a floor jump, and a catch from a fall.
	local function arc(vy)
		local velocity, feet, peak, low = V(0, vy, 44), if vy > 0 then 2.5 else 10, 0, 100
		local snapshot = run({ air = true, velocity = velocity }, nil).next
		local now = 10
		while now < 11.5 - 1e-6 do
			local result =
				run({ air = true, now = now, wallNormal = out, wish = forth, velocity = velocity }, snapshot)
			if result.next.State ~= "WallRun" then
				break
			end
			snapshot = result.next
			velocity += V(0, (result.accel.Y + gravity.Y) / hz, result.accel.Z / hz)
			feet += velocity.Y / hz
			peak, low = math.max(peak, feet), math.min(low, feet)
			now += 1 / hz
		end
		return peak, feet, low
	end
	-- Takeoff is 50 up, so half a second in the air first leaves about 2.5 studs and rising.
	local peak, finish = arc(30)
	assert(peak > 8 and peak < 14 and finish < peak - 3, "the run lifts, then sags")
	local _, _, low = arc(-40)
	assert(10 - low <= 4, "a fall is caught within 4 studs")

	-- Each kick raises the next run's speed to a cap, and a real run earns another kick.
	for chain, speed in { [0] = 48, [1] = 51, [2] = 52, [3] = 52, [4] = 52 } do
		local result =
			run({ air = true, wallNormal = out, wish = forth, velocity = forth * speed, WallCount = 0 })
		result.next.WallChain = chain
		local again = run(
			{ air = true, now = 10.1, wallNormal = out, wish = forth, velocity = forth * speed },
			result.next
		)
		assert(again.next.State == "WallRun" and near(again.accel.Z, 0), "chain speed " .. speed)
	end
	local function earned(last)
		local first = run({
			air = true,
			wallNormal = out,
			wish = forth,
			velocity = forth * 44,
			WallCount = 2,
			LastWallNormal = -out,
		}).next
		assert(first.State == "WallRun", "a run is allowed at the kick limit")
		local held = run(
			{ air = true, now = 10 + last, wallNormal = out, wish = forth, velocity = forth * 44 },
			first
		).next
		return run(
			{ air = true, now = 10 + last + 0.01, wallNormal = out, buttons = 1, velocity = forth * 44 },
			held
		)
	end
	assert(earned(0.25).next.State == "WallJump", "a quarter second of running earns a kick")
	assert(earned(0.2).next.State ~= "WallJump", "a touch does not")

	-- Grace after the wall ends.
	local ran = run({ air = true, wallNormal = out, wish = forth, velocity = forth * 44 }).next
	local function follow(gap)
		return run(
			{ air = true, now = 10.1, wallNormal = out, wallGap = gap, wish = forth, velocity = forth * 44 },
			ran
		)
	end
	assert(follow(-0.3).accel:Dot(out) > 0 and follow(0.3).accel:Dot(out) < 0, "restore clearance")
	assert(near(follow(0).accel:Dot(out), 0), "no pressure against a flat wall")
	assert(follow(-0.3).next.RunUntil == ran.RunUntil, "trim buys no extra time")
	-- Ride a full-speed bend in both directions. Turning is not sideways drift.
	for _, sign in { -1, 1 } do
		local state = ran
		local velocity = forth * config.WallRunSpeed
		for i = 1, hz do
			local angle = sign * math.rad(72) * i / hz
			local h = out * math.cos(angle) + forth * math.sin(angle)
			local dir = forth * math.cos(angle) - out * math.sin(angle)
			local step = run({
				air = true,
				now = 10 + i / hz,
				wallNormal = h,
				wish = dir,
				look = dir,
				velocity = velocity,
				gaps = { { at = 0, gap = config.WallClear } },
			}, state)
			state = step.next
			velocity += step.kick + (step.accel + gravity) / hz
			assert(state.State == "WallRun" and state.RunUntil == ran.RunUntil, "bend reset the wall timer")
			assert(math.abs(velocity:Dot(h)) < 0.01, "drift on a bend at " .. hz)
			assert(math.abs(velocity:Dot(dir) - config.WallRunSpeed) < 0.02, "lost pace on a bend")
		end
	end
	local approach = forth * 48 + out * 3
	local blocked = run({ air = true, now = 10.1, barrier = -forth, wish = forth, velocity = approach }, ran)
	assert(
		blocked.next.State == "Airborne" and (approach + blocked.kick - out * 3).Magnitude < 0.001,
		"barrier absorbs forward impact, preserves sideways travel"
	)
	assert(run({ air = true, now = 10.21, buttons = 1, velocity = forth * 44 }, ran).next.State == "WallJump")
	assert(run({ air = true, now = 10.23, buttons = 1, velocity = forth * 44 }, ran).next.State ~= "WallJump")

	-- A held jetpack is not stolen. Releasing beside the wall catches it. Slide and low feet refuse.
	local beside =
		{ air = true, wallNormal = out, wish = forth, velocity = forth * 44, buttons = 1, PrevButtons = 1 }
	local flying = run(beside).next
	flying.State = "Jetpack"
	beside.now = 10.05
	assert(run(beside, flying).next.State ~= "WallRun", "jetpack keeps flying")
	assert(
		run({ air = true, now = 10.05, wallNormal = out, wish = forth, velocity = forth * 44 }, flying).next.State
			== "WallRun",
		"release catches the wall"
	)
	local function start(o)
		o.air, o.wallNormal, o.wish, o.velocity = true, out, forth, forth * 44
		return run(o).next.State
	end
	assert(start({ buttons = 2 }) ~= "WallRun", "slide held")
	assert(start({ height = 1.9 }) ~= "WallRun" and start({ height = 2.1 }) == "WallRun", "minimum height")

	-- An inner corner keeps the speed and never adds time.
	local turned = run(
		{ air = true, now = 10.05, wallNormal = -forth, wish = -out + forth * 0.2, velocity = forth * 44 },
		ran
	)
	assert(turned.next.State == "WallRun" and turned.next.RunUntil == ran.RunUntil, "corner inherits time")
	assert((forth * 44 + turned.kick):Dot(-out) >= 0.8 * 44, "corner keeps speed")

	-- Turning the view off the wall mid run aims the kick without dropping the run.
	local function turned(degrees, wishDegrees)
		local a, b = math.rad(degrees), math.rad(wishDegrees or degrees)
		return run({
			air = true,
			now = 10.3,
			wallNormal = out,
			velocity = forth * 44,
			wish = V(math.sin(b), 0, math.cos(b)),
			look = V(math.sin(a), 0, math.cos(a)),
		}, ran).next.State
	end
	assert(turned(45) == "WallRun" and turned(70) == "WallRun", "looking away keeps the run")
	assert(turned(85) ~= "WallRun", "looking straight off lets go")
	assert(turned(0, 90) ~= "WallRun" and turned(0, 45) ~= "WallRun", "strafing away lets go")

	-- Ordinary airtime turns and stops firmly. Earned speed is left alone.
	local hop = run({ buttons = 1 }).next
	local function inAir(velocity, wish, snapshot)
		return run({ air = true, now = 10.3, velocity = velocity, wish = wish }, snapshot).accel
	end
	assert(near(inAir(out * 27, zero, hop).X, -config.AirControlBrake), "letting go brakes a plain jump")
	assert(near(inAir(out * 27, -out, hop).X, -config.AirControlAccel), "reversal is firm")
	assert(inAir(out * 27, forth, hop).X < 0, "turning sheds the old direction")
	assert(inAir(out * 51, zero, hop).Magnitude == 0, "earned speed coasts")
	local kicked = run({ air = true, wallNormal = out, buttons = 1 }).next
	assert(inAir(out * 26, zero, kicked).Magnitude == 0, "a wall jump keeps its momentum")
	-- An end wall: forward held turns onto it, and a bounce never drives the run back.
	local cornered = run(
		{ air = true, now = 10.05, wallNormal = -forth, wish = forth, look = forth, velocity = forth * 44 },
		ran
	)
	local carried = forth * 44 + cornered.kick
	assert(
		cornered.next.State == "WallRun" and carried:Dot(out) >= 0.8 * 44,
		"forward carries round a corner"
	)
	assert(carried:Dot(forth) <= config.WallRunPull + 0.001, "nothing is left heading into the end wall")
	local bounced = run(
		{ air = true, now = 10.1, wallNormal = -forth, wish = forth, look = forth, velocity = out * 15 },
		cornered.next
	)
	assert(bounced.next.State == "WallRun" and bounced.accel.X > 0, "forward into the face keeps the heading")
	local aim = V(math.sin(math.rad(45)), 0, math.cos(math.rad(45)))
	local reversed =
		run({ air = true, now = 10.1, wallNormal = out, wish = aim, look = aim, velocity = -forth * 15 }, ran)
	assert(reversed.accel.Z > 0, "a bounce never reverses an aimed run")
	local about = run(
		{ air = true, now = 10.1, wallNormal = out, wish = -forth, look = -forth, velocity = forth * 44 },
		ran
	)
	assert(about.accel.Z < 0, "turning right round does not carry on the old way")

	-- A hair above the lift still sags.
	local hair = run({
		air = true,
		now = 10.3,
		wallNormal = out,
		wish = forth,
		velocity = V(0, config.WallRunLift + 0.00001, 44),
	}, ran)
	assert(hair.next.State == "WallRun" and hair.accel.Y + gravity.Y < -1, "the sag starts")

	-- Earned speed steers without gaining or losing any.
	local flight = run({ air = true, velocity = forth * 51 }).next
	local velocity = forth * 51
	for i = 1, math.ceil(0.4 * hz) do
		local step = run({ air = true, now = 10 + i / hz, velocity = velocity, wish = aim }, flight)
		flight = step.next
		velocity += step.accel / hz
		assert(velocity.Magnitude <= 51.001, "steering adds no speed")
	end
	assert(velocity.Unit:Dot(aim) > 0.999 and velocity.Magnitude > 50.9, "a 45 degree turn takes under 0.4 s")

	-- A kick landing keeps its speed along the wall.
	local landing = run({ air = true, velocity = forth * 100 }).next
	landing.State, landing.WallChain = "Airborne", 2
	local arriving = -out * 26 + forth * 30
	local caught = run({ air = true, wallNormal = out, wish = forth, velocity = arriving }, landing)
	local after = arriving + caught.kick
	assert(
		caught.next.State == "WallRun" and after.Z >= 0.85 * arriving.Magnitude - 0.001,
		"speed is redirected"
	)
	assert(after.Magnitude <= arriving.Magnitude + 0.001 and after.X >= -config.WallRunPull - 0.001)

	-- A post or the last studs of a wall cannot start a run, though a kick still works.
	local brushed = { air = true, wallNormal = out, wish = forth, velocity = forth * 44, brush = true }
	assert(run(brushed).next.State ~= "WallRun", "no run on a brush")
	brushed.buttons = 1
	assert(run(brushed).next.State == "WallJump", "a brush can be kicked off")

	-- One opening boost per airtime: tapping the jetpack cannot out-climb holding it.
	local function rise(tapped)
		local snapshot = run({ air = true }).next
		local speed, feet, peak = config.JumpSpeed, 0, 0
		for i = 1, 8 * hz do
			local t = i / hz
			local held = t > config.JetDelay and (not tapped or (t * 7) % 1 < 0.7)
			local result = run({
				air = true,
				now = 10 + t,
				velocity = V(0, speed, 0),
				buttons = if held then 1 else 0,
			}, snapshot)
			snapshot = result.next
			speed += (result.accel.Y + gravity.Y) / hz
			feet += speed / hz
			peak = math.max(peak, feet)
		end
		return peak
	end
	assert(rise(true) <= rise(false) + 2, "tapping " .. rise(true) .. " against " .. rise(false))

	-- A plain jump beside a wall is not caught while steering or drifting off it.
	for _, degrees in { 0, 5, 10, 15 } do
		local a = math.rad(degrees)
		local wish = V(math.sin(a), 0, math.cos(a))
		local state = run({ air = true, wallNormal = out, wish = wish, velocity = wish * 41 }).next.State
		assert((state == "WallRun") == (degrees == 0), "first catch steering away " .. degrees)
	end
	assert(
		run({ air = true, wallNormal = out, wish = forth, velocity = V(3, 0, 41) }).next.State ~= "WallRun",
		"drifting off is not caught"
	)

	-- Another face without a kick gets the time left, not a new timer.
	local hopped = run({ air = true, now = 11, wallNormal = -out, wish = forth, velocity = forth * 44 }, {
		State = "Airborne",
		StateAt = 10.9,
		PrevButtons = 0,
		WasGrounded = false,
		JumpAvailable = false,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 100,
		JetReadyAt = 0,
		JetArmed = true,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = out,
		RunUntil = 11.5,
		WallSeenUntil = 10.5,
		MantleTarget = zero,
		MantleReadyAt = 0,
	}).next
	assert(hopped.State == "WallRun" and hopped.RunUntil == 11.5, "no new timer without a kick")
	local spent = table.clone(hopped)
	spent.State, spent.WallSeenUntil = "Airborne", 11.2
	assert(
		run({ air = true, now = 11.6, wallNormal = out, wish = forth, velocity = forth * 44 }, spent).next.State
			~= "WallRun",
		"a spent timer is not renewed by another face"
	)

	-- Turned right round before the kick: fully out, with the run's speed given back.
	for _, degrees in { 120, 135, 180 } do
		local a = math.rad(degrees)
		local mid = table.clone(ran)
		mid.RunUntil, mid.WallSeenUntil = 11, 10.4
		local look = V(math.sin(a), 0, math.cos(a))
		local result = run(
			{ air = true, now = 10.3, wallNormal = out, buttons = 1, velocity = forth * 20, look = look },
			mid
		)
		local v = forth * 20 + result.kick
		assert(v.Magnitude > 50 and near(math.atan2(v.X, v.Z), math.rad(75)), "turned round " .. degrees)
	end

	-- A first contact at 30 degrees keeps most of its speed.
	local angle = math.rad(30)
	local slanted = V(-math.sin(angle), 0, math.cos(angle))
	local first = run({ air = true, wallNormal = out, wish = slanted, velocity = slanted * 49 })
	assert((slanted * 49 + first.kick).Z >= 0.95 * 49 - 0.001, "speed carries onto the wall")

	-- Running off the end of a wall falls at half weight during the grace.
	local ledge = run({ air = true, now = 10.1, wish = forth, velocity = forth * 44 }, ran)
	assert(near(ledge.accel.Y, -gravity.Y * config.WallRunEndSupport), "gentle wall end")

	-- Twenty kicks between two close walls, looking ahead or a little off, never outgrow a chain.
	local limit = math.sqrt(config.WallRunChainMax ^ 2 + config.WallJumpImpulse ^ 2)
	for _, degrees in { 0, 20 } do
		local snapshot = run({ air = true }).next
		local velocity, x, now, kicks, top = forth * 41, -1.9, 10, 0, 0
		local heading, pressed = -1, false
		for _ = 1, 40 * hz do
			now += 1 / hz
			local face = if x <= -1.75 then out elseif x >= 1.75 then -out else nil
			local a = math.rad(degrees)
			local look = V(-heading * math.sin(a), 0, math.cos(a))
			local press = face ~= nil
				and snapshot.State == "WallRun"
				and now - snapshot.StateAt >= 0.3
				and not pressed
			pressed = press
			local result = run({
				air = true,
				now = now,
				wallNormal = face,
				wish = forth,
				look = look,
				velocity = velocity,
				buttons = if press then 1 else 0,
			}, snapshot)
			snapshot = result.next
			velocity += result.kick + V(result.accel.X, 0, result.accel.Z) / hz
			if result.next.State == "WallJump" and result.next.StateAt == now then
				kicks += 1
				heading = if velocity.X > 0 then 1 else -1
			end
			x = math.clamp(x + velocity.X / hz, -3, 3)
			if math.abs(x) >= 3 and result.next.State == "WallRun" then
				velocity = V(0, 0, velocity.Z)
			end
			top = math.max(top, V(velocity.X, 0, velocity.Z).Magnitude)
			if kicks >= 20 then
				break
			end
		end
		assert(kicks >= 20, "alley kicks " .. kicks)
		assert(top <= limit + 0.1, "alley speed " .. top)
	end

	-- A first run builds speed from the entry to the run speed over the ramp.
	local snapshot = run({ air = true, wallNormal = out, wish = forth, velocity = forth * 41 }).next
	local speed, half = 41, 0
	for i = 1, math.ceil(0.7 * hz) do
		local result = run(
			{ air = true, now = 10 + i / hz, wallNormal = out, wish = forth, velocity = forth * speed },
			snapshot
		)
		snapshot = result.next
		speed += result.accel.Z / hz
		if i == math.floor(0.3 * hz) then
			half = speed
		end
		assert(speed <= config.WallRunSpeed + 0.001, "ramp does not overshoot")
	end
	assert(half > 43 and half < 46, "half way up the ramp " .. half)
	assert(near(speed, config.WallRunSpeed), "full ramp " .. speed)

	-- Slide held at touchdown carries the speed into a slide one step later.
	local falling = run({ air = true, velocity = forth * 51, buttons = 2 }).next
	local touch =
		run({ now = 10.1, velocity = forth * 51, buttons = 2, wish = forth, sprint = true }, falling)
	assert(touch.drive == zero and touch.accel == zero and touch.kick == zero, "no braking at touchdown")
	local slid = run({ now = 10.1 + 1 / hz, velocity = forth * 51, buttons = 2 }, touch.next)
	assert(slid.next.State == "Slide" and near(slid.kick.Z, 2), "slide after landing tops up to 53 only")
	local fastSlide = run({ now = 10.1 + 1 / hz, velocity = forth * 58, buttons = 2 }, touch.next)
	assert(fastSlide.next.State == "Slide" and fastSlide.kick == zero, "faster speed is kept, not raised")
	local letGo = run({ now = 10.3, velocity = forth * 51, sprint = true, wish = forth }, falling)
	assert(
		letGo.next.State == "Sprint" and not letGo.next.SlideQueued,
		"a press let go long before is a landing"
	)

	-- A tap just before touchdown slides for a moment. An early one does not.
	local tapped = run({ air = true, velocity = forth * 51 }, falling).next
	local tapLand = run({ now = 10.1, velocity = forth * 51, sprint = true, wish = forth }, tapped)
	assert(tapLand.next.SlideQueued and tapLand.drive == zero, "buffered tap counts")
	local tapSlide =
		run({ now = 10.1 + 1 / hz, velocity = forth * 51, sprint = true, wish = forth }, tapLand.next)
	assert(tapSlide.next.State == "Slide", "tap slides")
	local still = run({ now = 10.3, velocity = forth * 47 }, tapSlide.next)
	assert(still.next.State == "Slide", "tap slide holds")
	local over = run({ now = 10.5 + 1 / hz, velocity = forth * 45 }, still.next)
	assert(over.next.State ~= "Slide", "tap slide ends")
	local early = run({ now = 10.2, velocity = forth * 51, sprint = true, wish = forth }, tapped)
	assert(early.next.State == "Sprint" and not early.next.SlideQueued, "too early a tap does nothing")
	local plain = run({ now = 10.3, velocity = forth * 51, sprint = true, wish = forth }, falling)
	assert(
		plain.next.State == "Sprint" and plain.drive == forth * config.SprintSpeed,
		"plain landing is crisp"
	)
	local cooling = table.clone(falling)
	cooling.SlideReadyAt = 11
	assert(
		not run({ now = 10.1, velocity = forth * 51, buttons = 2 }, cooling).next.SlideQueued,
		"cooldown holds at touchdown"
	)
	assert(
		not run({ velocity = forth * 41, buttons = 2, PrevButtons = 2 }).next.SlideQueued,
		"walking is not a landing"
	)

	-- Backing or strafing past a wall is not a first catch. Looking along it is.
	for degrees, caught in
		{ [0] = true, [60] = true, [80] = false, [90] = false, [-90] = false, [180] = false }
	do
		local a = math.rad(degrees)
		local look = V(math.sin(a), 0, math.cos(a))
		local state =
			run({ air = true, wallNormal = out, wish = forth, velocity = forth * 41, look = look }).next.State
		assert((state == "WallRun") == caught, "first catch looking " .. degrees)
	end

	-- A steep first contact keeps less the steeper it is, without a cliff.
	for _, row in { { 30, 0.95 }, { 45, 0.95 }, { 55, 0.856 }, { 65, 0.75 } } do
		local a = math.rad(row[1])
		local slanted = V(-math.sin(a), 0, math.cos(a))
		local result = run({ air = true, wallNormal = out, wish = slanted, velocity = slanted * 41 })
		local kept = (slanted * 41 + result.kick).Z / 41
		assert(
			result.next.State == "WallRun" and math.abs(kept - row[2]) < 0.015,
			"entry " .. row[1] .. " " .. kept
		)
	end
end
-- On the ground the velocity follows the wish by force alone: a change of direction turns it and keeps
-- its speed, starting, stopping and reversing move it straight.
for _, hz in { 30, 60, 120 } do
	local dt = 1 / hz
	local function ground(s, velocity, wish, now, floorVelocity)
		return Rules.Step(s, {
			now = now,
			dt = dt,
			velocity = velocity,
			wish = wish,
			normal = V(0, 1, 0),
			up = V(0, 1, 0),
			grounded = true,
			buttons = 0,
			sprint = true,
			gravity = gravity,
			passiveTangentAccel = zero,
			floorVelocity = floorVelocity,
		}, config)
	end
	local base = {
		State = "Sprint",
		StateAt = 0,
		PrevButtons = 0,
		WasGrounded = true,
		JumpAvailable = true,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 100,
		JetReadyAt = 0,
		JetArmed = true,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = zero,
		RunUntil = -1,
		WallSeenUntil = -1,
		MantleTarget = zero,
		MantleReadyAt = 0,
	}
	local forth, right, sprint = V(0, 0, 1), V(1, 0, 0), config.SprintSpeed
	local function run(from, wish, time, s, wall)
		local velocity, at = from, 0
		s = s or base
		while at < time - 1e-9 do
			local result = ground(s, velocity, wish, 10 + at)
			s, velocity, at = result.next, velocity + result.accel * dt, at + dt
			if wall then
				velocity = V(velocity.X, 0, math.min(velocity.Z, 0))
			end
		end
		return velocity
	end
	local ran = ground(base, forth * sprint, forth, 10 - dt).next
	local turning, at, s = forth * sprint, 0, ran
	while at < 0.15 - 1e-9 do
		local result = ground(s, turning, right, 10 + at)
		assert(ground(s, turning, right, 10 + at).accel == result.accel, "turn replays the same")
		s, turning, at = result.next, turning + result.accel * dt, at + dt
		assert(math.abs(turning.Magnitude - sprint) < 1e-3, "turn keeps speed " .. turning.Magnitude)
	end
	assert(math.abs(turning.Z) < 1e-3, `90 degree turn left {turning.Z}`)
	assert(math.abs(run(zero, forth, 0.2).Z - sprint) < 1e-3, "starting reaches the sprint")
	assert(run(forth * sprint, zero, 0.1).Magnitude < 1e-3, "letting go stops")
	assert(
		(run(forth * sprint, -forth, 0.2) + forth * sprint).Magnitude < 1e-3,
		"a reversal brakes through zero"
	)
	assert(math.abs(run(forth * sprint, forth, 0.5).Z - sprint) < 1e-3, "holding stays at the sprint")
	local slower = ground(base, forth * 71, forth, 10).accel
	assert(math.abs(slower.Z + config.GroundDecel) < 1e-3, "earned speed brakes at the ground rate")
	-- A wall ahead takes its share: a push at 45 degrees slides at that share, turning or not.
	local angled = V(1, 0, 1).Unit
	for _, before in { base, ran } do
		local slid = run(forth * sprint, angled, 0.6, before, true)
		assert(math.abs(slid.X - sprint * angled.X) < 0.5, "wall slide speed " .. slid.X)
	end
	-- A moving floor carries the body: standing on it asks for no force, walking is measured from it.
	local floor = right * 12
	assert(ground(base, floor, zero, 10, floor).accel.Magnitude < 1e-3, "standing on a moving floor")
	assert(ground(base, floor + forth * sprint, forth, 10, floor).accel.Magnitude < 1e-3, "running on it")
end
for _, hz in { 30, 120 } do
	assert(math.abs(distances[hz] - distances[60]) < 0.1, `run distance differs at {hz} Hz`)
end
-- As in a simulation callback: no GetService once Traversal has loaded.
local function serviceStub(): (any, () -> ())
	local loaded = false
	return {
		GetService = function(_, name)
			assert(not loaded, `GetService("{name}") after the module loaded`)
			if name == "PhysicsService" then
				return {
					IsCollisionGroupRegistered = function()
						return true
					end,
				}
			end
			return { Shared = { Config = { MovementConfig = "config" } } }
		end,
	}, function()
		loaded = true
	end
end
-- The wall probe itself, against one flat wall at x = distance: a face caught with the body at one
-- angle is still held at any other, and a face not being run on gets no extra reach.
do
	local roblox = require("@lune/roblox")
	local fs, luau = require("@lune/fs"), require("@lune/luau")
	local distance = 0
	local world = {
		Raycast = function(_, from, ray)
			local t = if ray.X > 1e-6 then (distance - from.X) / ray.Unit.X else math.huge
			return if t <= ray.Magnitude then { Distance = t, Normal = V(-1, 0, 0) } else nil
		end,
	}
	local services, loadedNow = serviceStub()
	local Traversal = luau.load(fs.readFile("src/simulation/Traversal.luau"), {
		injectGlobals = true,
		environment = {
			Vector3 = roblox.Vector3,
			workspace = world,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Enum = roblox.Enum,
			game = services,
			require = function()
				return config
			end,
		},
	})()
	loadedNow()
	assert(Traversal.ProbeParams({}), "the probe params, inside a step")
	local function probe(degrees: number, runNormal)
		local root = {
			Position = zero,
			Size = V(2, 2, 1),
			CFrame = roblox.CFrame.Angles(0, math.rad(degrees), 0),
		}
		return Traversal.Probe(root, 3, V(0, 0, -1), nil, zero, runNormal, false, nil).normal
	end
	for caught = 0, 90, 5 do
		-- The furthest a first catch reaches with the body at this angle.
		local near_, far = 1, 4
		for _ = 1, 30 do
			distance = (near_ + far) / 2
			if probe(caught, zero) then
				near_ = distance
			else
				far = distance
			end
		end
		distance = near_
		-- A run turns the body along the wall; on the way there it is within 60 degrees of it.
		for turned = 0, 60, 5 do
			assert(probe(turned, V(-1, 0, 0)), `run dropped: caught at {caught}, turned to {turned}`)
		end
	end
	distance = 1.12 + config.WallReach + 0.05
	assert(not probe(0, zero) and not probe(0, V(1, 0, 0)), "extra reach caught a new wall")
	local normal, forward = V(-1, 0, 0), V(0, 0, -1)
	local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
	local function surface(mode)
		world.Raycast = function(_, from, ray)
			if ray.Z < -1 and (mode == "corner" or mode == "barrier" and from.X > -0.5) then
				return { Distance = 1, Normal = -forward }
			end
			if ray.X > 1 then
				if mode == "end" and from.Z <= 0 then
					return nil
				end
				if mode == "seam" and math.abs(from.Z) < 0.18 then
					return nil
				end
				if mode == "chip" and math.abs(from.Z) < 0.18 then
					return { Distance = 1.1, Normal = V(-0.6, 0.8, 0) }
				end
				return { Distance = 1.4, Normal = normal }
			end
			return nil
		end
		return Traversal.Probe(root, 3, forward, nil, zero, normal, false, forward)
	end
	assert(
		surface("seam").normal == normal and surface("chip").normal == normal,
		"short seam and bevel retain wall"
	)
	assert(surface("end").normal == nil, "a real end drops the run")
	assert(surface("corner").normal == -forward, "a full corner turns")
	local found = surface("barrier")
	assert(found.normal == nil and found.barrier == -forward, "a blocking post is not a turn")
	assert(Traversal.Brush(root, forward, normal, nil), "cannot re-grab through a post")
	surface("seam")
	assert(not Traversal.Brush(root, forward, normal, nil), "an unobstructed lane remains usable")
	-- Two flat panels join beside the body. The support direction should
	-- progress through the joint rather than jumping by a whole panel.
	for _, sign in { -1, 1 } do
		local slope = sign * math.tan(math.rad(15))
		local second = V(-1, 0, -slope).Unit
		function world.Raycast(_, from, ray)
			if ray.X < 0.01 then
				return nil
			end
			local dir = ray.Unit
			local t = (1.4 - from.X) / dir.X
			local nextPanel = from.Z + dir.Z * t < 0
			if nextPanel then
				t = (1.4 - from.X - slope * from.Z) / (dir.X + slope * dir.Z)
			end
			if t < 0 or t > ray.Magnitude then
				return nil
			end
			return { Distance = t, Normal = if nextPanel then second else normal }
		end
		local seam = Traversal.Probe(root, 3, forward, nil, zero, normal, false, forward)
		assert(
			seam.normal and seam.normal:Dot((normal + second).Unit) > 0.999,
			"panel seam should bisect the bend"
		)
	end
end
-- The relief helpers of the real probe: a short opening in the run wall is bridged, a long one is not.
do
	local roblox = require("@lune/roblox")
	local fs, luau = require("@lune/fs"), require("@lune/luau")
	local hole = 0
	-- One wall at x = 1.4 whose opening starts at z = 0 and runs `hole` studs toward -z.
	local world = {
		Raycast = function(_, from, ray)
			local t = if ray.X > 1e-6 then (1.4 - from.X) / ray.Unit.X else math.huge
			local z = from.Z + ray.Unit.Z * t
			if t > ray.Magnitude or (z < 0 and z > -hole) then
				return nil
			end
			return { Distance = t, Normal = V(-1, 0, 0) }
		end,
	}
	local services, loadedNow = serviceStub()
	local Traversal = luau.load(fs.readFile("src/simulation/Traversal.luau"), {
		injectGlobals = true,
		environment = {
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			workspace = world,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Enum = roblox.Enum,
			game = services,
			require = function()
				return config
			end,
		},
	})()
	loadedNow()
	assert(Traversal.ProbeParams({}), "the probe params, inside a step")
	local runNormal = V(-1, 0, 0)
	local function held(z: number): boolean
		local root = { Position = V(0, 0, z), Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		local normal =
			Traversal.Probe(root, 3, V(0, 0, -1), nil, zero, runNormal, false, V(0, 0, -1), {}).normal
		return normal ~= nil
	end
	local function crosses(long: number): boolean
		hole = long
		for z = 1, -long - 1, -0.1 do
			if not held(z) then
				return false
			end
		end
		return true
	end
	assert(crosses(4), "a 4 stud opening is run across")
	assert(not crosses(7), "a 7 stud opening ends the run")
	hole = 7
	assert(not held(-0.5), "a real end ends the run at once")
	-- Something ahead that sticks out of the run wall: relief deep is stepped round, deeper is a corner.
	local ahead = 0
	function world.Raycast(_, from, ray)
		if ray.X > 1e-6 then
			local t = (1.4 - from.X) / ray.Unit.X
			return if t <= ray.Magnitude then { Distance = t, Normal = V(-1, 0, 0) } else nil
		end
		local t = from.Z + 1.5
		if ray.Z < -1e-6 and from.X > 1.4 - ahead and t <= ray.Magnitude then
			return { Distance = t, Normal = V(0, 0, 1) }
		end
		return nil
	end
	function world.Blockcast()
		return nil
	end
	local function faces(deep: number): Vector3?
		ahead = deep
		local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		return Traversal.Probe(root, 3, V(0, 0, -1), nil, zero, runNormal, false, V(0, 0, -1), {}).normal
	end
	assert(faces(3) == runNormal, "the side of a 3 deep frame took the run")
	assert(faces(20) == V(0, 0, 1), "a real inner corner must still turn the run")
	-- A narrow solid rib on the run wall, at z = -1.5: never a barrier, mid-run or on entry.
	local deep = 0
	function world.Raycast(_, from, ray)
		local best: any = nil
		if ray.X > 1e-6 then
			local t = (1.4 - from.X) / ray.Unit.X
			best = if t <= ray.Magnitude then { Distance = t, Normal = V(-1, 0, 0) } else nil
		end
		if ray.Z < -1e-6 and from.Z > -1.5 then
			local t = (-1.5 - from.Z) / ray.Unit.Z
			local x = from.X + ray.Unit.X * t
			if t <= ray.Magnitude and x > 1.4 - deep and x < 1.4 and (not best or t < best.Distance) then
				best = { Distance = t, Normal = V(0, 0, 1) }
			end
		end
		return best
	end
	local function meets(depth: number, running: boolean)
		deep = depth
		local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		local travel = if running then V(0, 0, -1) else nil
		local run = if running then runNormal else zero
		return Traversal.Probe(root, 3, V(0, 0, -1), nil, zero, run, false, travel, {})
	end
	local function brushes(depth: number): boolean
		deep = depth
		local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		return Traversal.Brush(root, V(0, 0, -1), runNormal, nil, 0, true)
	end
	for _, depth in { 0.6, 1.5, 3 } do
		local found = meets(depth, true)
		assert(found.normal == runNormal and found.barrier == nil, `a {depth} deep rib stopped the run`)
		assert(meets(depth, false).normal == runNormal, `a {depth} deep rib refused the catch`)
		assert(not brushes(depth), `a {depth} deep rib read as a post`)
	end
	assert(meets(4, true).normal == V(0, 0, 1), "what sticks out further than relief is a face of its own")
	assert(brushes(4), "and is not caught just before")
	-- A wall bent 10 degrees a joint (a curved pad) is followed round, with and without a relief
	-- reading, and a portal in it is passed unless the runner steers in.
	local bent = V(-1, 0, 0)
	function world.Raycast(_, from, ray)
		local t = (1.4 - from.X) / ray.Unit.X
		return if ray.X > 0.5 and t <= ray.Magnitude then { Distance = t, Normal = bent } else nil
	end
	for _, relief in { false, {} } do
		local run = runNormal
		for degrees = 10, 60, 10 do
			bent = V(-math.cos(math.rad(degrees)), 0, math.sin(math.rad(degrees)))
			local travel = bent:Cross(V(0, 1, 0))
			travel = if travel.Z > 0 then -travel else travel
			local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
			local found = Traversal.Probe(root, 3, travel, nil, zero, run, false, travel, relief or nil, nil)
			assert(
				found.normal ~= nil and found.normal:Dot(bent) > 0.9999,
				`the bend at {degrees} degrees dropped the run`
			)
			run = found.normal
		end
	end
	-- A run that rose just over the top of the band it runs on still holds it.
	local top = -0.1
	function world.Raycast(_, from, ray)
		local t = (1.4 - from.X) / ray.Unit.X
		local under = from.Y <= top
		return if under
				and ray.X > 0.5
				and t <= ray.Magnitude
			then { Distance = t, Normal = V(-1, 0, 0) }
			else nil
	end
	local function atTop(): Vector3?
		local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		return Traversal.Probe(root, 3, V(0, 0, -1), nil, zero, runNormal, false, V(0, 0, -1), {}).normal
	end
	assert(atTop() == runNormal, "a band just under the root dropped the run")
	top = -1.5
	assert(atTop() == nil, "a wall well under the body still holds the run")
	function world.Raycast(_, from, ray)
		local t = (1.4 - from.X) / ray.Unit.X
		return if ray.X > 0.5 and t <= ray.Magnitude then { Distance = t, Normal = bent } else nil
	end
	bent = V(-1, 0, 0)
	local function open(wish): Vector3?
		local root = { Position = zero, Size = V(2, 2, 1), CFrame = roblox.CFrame.identity }
		return Traversal.Probe(root, 3, wish, nil, zero, runNormal, false, V(0, 0, -1), {}, function()
			return true
		end).normal
	end
	assert(open(V(0, 0, -1)) == runNormal, "a portal in the run wall ended a passing run")
	assert(open((V(1, 0, -0.5)).Unit) == nil, "steering into the portal holds on to the wall")
end
-- The relief reading: how far the first solid or tagged surface sticks out of the run wall.
do
	local roblox = require("@lune/roblox")
	local fs, luau = require("@lune/fs"), require("@lune/luau")
	local surfaces: { any } = {}
	local world = {
		Blockcast = function(_, _, _, _, params)
			local best = nil
			for _, surface in surfaces do
				-- The cast starts 3.6 out from the wall face with a box 0.1 thick.
				local distance = 3.6 - 0.05 - surface.out
				if not params.excluded[surface] and (not best or distance < best.Distance) then
					best = { Distance = distance, Instance = surface, Position = surface.contact or zero }
				end
			end
			return best
		end,
	}
	local services, loadedNow = serviceStub()
	local Traversal = luau.load(fs.readFile("src/simulation/Traversal.luau"), {
		injectGlobals = true,
		environment = {
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			workspace = world,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Enum = roblox.Enum,
			game = services,
			require = function()
				return config
			end,
		},
	})()
	loadedNow()
	assert(Traversal.ProbeParams({}), "the probe params, inside a step")
	local function surface(out: number, solid: boolean, tagged: boolean)
		return {
			out = out,
			CanCollide = solid,
			CFrame = roblox.CFrame.identity,
			Size = V(1, 1, 1),
			HasTag = function()
				return tagged
			end,
		}
	end
	local function near(list: { any }): number?
		surfaces = list
		local params = {
			excluded = {},
			AddToFilter = function(self, part)
				self.excluded[part] = true
			end,
		}
		local root = { Position = zero }
		local first = Traversal.Gaps(root, 3, V(-1, 0, 0), V(0, 0, -1), 1.4, 0, params)[1]
		return if first then first.gap else nil
	end
	local function is(value: number?, want: number): boolean
		return value ~= nil and math.abs(value - want) < 1e-6
	end
	local wall = surface(0, true, false)
	assert(is(near({ wall }), 1.4), "a flat wall")
	assert(is(near({ wall, surface(1, false, true) }), 0.4), "tagged relief is read")
	assert(is(near({ wall, surface(3, true, false) }), -1.6), "a solid frame is read")
	assert(is(near({ wall, surface(1, false, false) }), 1.4), "other non-solid things are not")
	assert(is(near({ wall, surface(3.4, true, false) }), 1.4), "deeper than relief is an obstacle")
	assert(near({}) == nil, "nothing there")
	local passed = {}
	for i = 1, 10 do
		passed[i] = surface(2 + i / 100, false, false)
	end
	table.insert(passed, surface(1, false, true))
	assert(is(near(passed), 0.4), "ten parts that do not count in front of a tagged board")
	-- A ledge 3 studs over the head is stepped round over the climb, not the moment it is seen.
	local ledge = surface(1, true, false)
	ledge.CFrame = roblox.CFrame.new(0, 5.3, 0)
	surfaces = { ledge }
	loadedNow()
	assert(Traversal.ProbeParams({}), "the probe params, inside a step")
	local root = { Position = zero }
	local first = Traversal.Gaps(root, 3, V(-1, 0, 0), V(0, 0, -1), 1.4, 0, {
		excluded = {},
		AddToFilter = function() end,
	})[1]
	assert(
		first and is(first.at, 3 / config.WallRunLift * config.WallRunSpeed),
		"an overhead ledge is met later"
	)
	-- A panel that rises 0.5 studs over 2.5 studs is a bend. A step
	-- in front of it must still be included in the dodge distance.
	local panel = surface(0.5, true, false)
	panel.contact = V(0.9, 0, -2.5)
	function world.Raycast(_, from)
		return {
			Distance = 3.6 + from.Z * 0.2,
			Normal = V(-1, 0, 0.2).Unit,
			Instance = panel,
		}
	end
	assert(is(near({ panel }), 1.4), "an inside bend is not a ridge")
	local post = surface(1.2, true, false)
	post.contact = V(0.2, 0, -2.5)
	assert(is(near({ panel, post }), 0.2), "a post on a bend still requires clearance")
end
print("Movement rules passed at 30/60/120 Hz")
