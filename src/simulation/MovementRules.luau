--!strict
local Rules = {}

export type Snapshot = {
	State: string,
	StateAt: number,
	PrevButtons: number,
	WasGrounded: boolean,
	JumpAvailable: boolean,
	CoyoteUntil: number,
	BufferUntil: number,
	SlideReadyAt: number,
	Fuel: number,
	JetReadyAt: number,
	JetArmed: boolean,
	WallCount: number,
	WallReadyAt: number,
	LastWallNormal: Vector3,
	RunNormal: Vector3,
	RunUntil: number,
	WallSeenUntil: number,
	MantleTarget: Vector3,
	MantleReadyAt: number,
	-- Wall kicks since landing.
	WallChain: number?,
	-- Airtime with nothing earned: a plain jump or a ledge walk-off.
	Plain: boolean?,
	-- Which way the current run is heading, so forward into a corner keeps going.
	RunDir: Vector3?,
	-- The jetpack's opening boost is used once per airtime.
	BoostSpent: boolean?,
	-- Slide was held at touchdown, so it starts on the next step.
	SlideQueued: boolean?,
	-- A slide pressed in the air counts at a touchdown before this.
	SlideBufferUntil: number?,
	-- A tapped landing slide lasts until this without the key.
	SlideTapUntil: number?,
	-- The last direction wished on the ground, and how long a hard change from it turns.
	GroundWishDir: Vector3?,
	GroundTurnUntil: number?,
}
-- Root centre to the first surface in front of the wall, in the stretches near, mid and far ahead.
-- Root centre to what stands out ahead, per stretch; `at` is the studs ahead where the stretch begins.
export type Gaps = { { at: number, gap: number } }
export type Frame = {
	now: number,
	dt: number,
	velocity: Vector3,
	wish: Vector3?,
	normal: Vector3,
	up: Vector3,
	grounded: boolean,
	buttons: number,
	sprint: boolean,
	gravity: Vector3,
	passiveTangentAccel: Vector3,
	-- How fast the floor under the feet moves.
	floorVelocity: Vector3?,
	position: Vector3?,
	wallNormal: Vector3?,
	wallGap: number?,
	barrier: Vector3?,
	mantleTarget: Vector3?,
	-- Where the player looks, for aiming a wall kick.
	look: Vector3?,
	-- Feet above the floor. Nil when nothing was measured.
	height: number?,
	-- The surface is too short to run on, such as a post. It can still be kicked off.
	brush: boolean?,
	-- Relief ahead on the run wall. Nil when it cannot be measured.
	gaps: Gaps?,
}
export type Result = { next: Snapshot, drive: Vector3, kick: Vector3, accel: Vector3 }
type Config = {
	read WalkSpeed: number,
	read SprintSpeed: number,
	read MoveDeadzone: number,
	read GroundAccel: number,
	read GroundDecel: number,
	read GroundTurnDegPerSec: number,
	read GroundTurnTriggerDeg: number,
	read GroundTurnTime: number,
	read GroundTurnMaxDeg: number,
	read GroundTurnMinSpeed: number,
	read JumpSpeed: number,
	read CoyoteTime: number,
	read JumpBuffer: number,
	read AirAccel: number,
	read AirTurnAccel: number,
	read AirDecel: number,
	read AirControlAccel: number,
	read AirControlBrake: number,
	read SlideMinSpeed: number,
	read SlideImpulse: number,
	read SlideExitSpeed: number,
	read SlideFriction: number,
	read SlideSlopeBoost: number,
	read SlideMaxSpeed: number,
	read SlideDuration: number,
	read SlideCooldown: number,
	read SlideExitEase: number,
	read SlideBuffer: number,
	read SlideTapTime: number,
	read FuelCapacity: number,
	read FuelDrain: number,
	read FuelRegen: number,
	read JetDelay: number,
	read JetBoostTime: number,
	read JetBoostRise: number,
	read JetBoostAccel: number,
	read JetRestartTime: number,
	read JetRiseSpeed: number,
	read JetAccel: number,
	read WallReach: number,
	read WallHoldReach: number,
	read WallRunSpeed: number,
	read WallRunMinSpeed: number,
	read WallRunDuration: number,
	read WallRunGrace: number,
	read WallRunEndSupport: number,
	read WallRunLeaveDot: number,
	read WallRunLeaveSpeed: number,
	read WallRunEntryDot: number,
	read WallRunEntryKeep: number,
	read WallRunSteepDot: number,
	read WallRunSteepKeep: number,
	read WallRunEntryLook: number,
	read WallRunRampTime: number,
	read WallRunAccel: number,
	read WallRunGravity: number,
	read WallRunEndGravity: number,
	read WallRunLift: number,
	read WallRunCatchTime: number,
	read WallRunCatchAccel: number,
	read WallRunMinHeight: number,
	read WallRunEarn: number,
	read WallRunCornerKeep: number,
	read WallRunChainSpeed: number,
	read WallRunChainMax: number,
	read WallChainFade: number,
	read WallChainFloor: number,
	read WallJumpMaxAngle: number,
	read WallRunFall: number,
	read WallRunPull: number,
	read WallClear: number,
	read WallHoverTime: number,
	read WallHoverIn: number,
	read WallHoverOut: number,
	read WallHoverUrgent: number,
	read WallHoverShallow: number,
	read WallHoverSoft: number,
	read WallHoverNear: number,
	read WallHoverLead: number,
	read WallHoverEase: number,
	read WallHoverBrake: number,
	read WallRunResponse: number,
	read WallRunPush: number,
	read WallRunIntent: number,
	read WallRunLookAway: number,
	read WallMaxUpDot: number,
	read SameWallDot: number,
	read WallJumpImpulse: number,
	read WallJumpUp: number,
	read WallCooldown: number,
	read WallDuration: number,
	read MaxWallJumps: number,
	read MantleDuration: number,
	read MantleCooldown: number,
	read MantleMaxHeight: number,
	read MantleMinHeight: number,
	read MantleApproach: number,
	read MantleReach: number,
	read MantleInset: number,
	read MantleLift: number,
	read MantleSpeed: number,
	read MantleAccel: number,
	read MantleResponse: number,
	read MantleArrival: number,
}

local function isFinite(x: number): boolean
	return x == x and math.abs(x) < math.huge
end

function Rules.shouldBrake(horizVel: Vector3, targetDir: Vector3, groundDecel: number, dt: number): boolean
	-- Skip braking when residual opposing speed clears within one simulation step.
	return horizVel:Dot(targetDir) < -groundDecel * dt
end

-- Acceleration that walks the body: it alone moves the velocity along the floor, so no old
-- direction lingers. Just after a hard change of direction the heading turns and keeps its speed.
-- Otherwise the velocity moves straight to the wished one, so a wall takes its share of a push.
function Rules.GroundDrive(
	velocity: Vector3,
	drive: Vector3,
	up: Vector3,
	turning: boolean,
	dt: number,
	c: Config
): Vector3
	local flat = velocity - up * velocity:Dot(up)
	local speed, wanted = flat.Magnitude, drive.Magnitude
	if turning and wanted > 0 and speed >= c.GroundTurnMinSpeed then
		local ahead, want = flat / speed, drive / wanted
		local cosine = math.clamp(ahead:Dot(want), -1, 1)
		local angle = math.acos(cosine)
		if angle <= math.rad(c.GroundTurnMaxDeg) then
			local heading = ahead
			local across = want - ahead * cosine
			if across.Magnitude > 1e-6 then
				local step = math.min(angle, math.rad(c.GroundTurnDegPerSec) * dt)
				heading = ahead * math.cos(step) + across.Unit * math.sin(step)
			end
			local nextSpeed = if wanted > speed
				then math.min(wanted, speed + c.GroundAccel * dt)
				else math.max(wanted, speed - c.GroundDecel * dt)
			return (heading * nextSpeed - flat) / dt
		end
	end
	local change = drive - flat
	local size = change.Magnitude
	if size <= 1e-6 then
		return up * 0
	end
	local rate = if wanted < speed or drive:Dot(flat) < 0 then c.GroundDecel else c.GroundAccel
	return change / size * math.min(rate, size / dt)
end

function Rules.SlideAcceleration(
	velocity: Vector3,
	normal: Vector3,
	gravity: Vector3,
	passive: Vector3,
	dt: number,
	c: Config
): Vector3
	local zero = velocity * 0
	if not (dt > 0 and isFinite(dt)) then
		return zero
	end
	local nMag = normal.Magnitude
	if not (nMag > 1e-4 and isFinite(nMag)) then
		return zero
	end
	local n = normal / nMag
	local p = velocity - n * velocity:Dot(n)
	local speed = p.Magnitude
	if not (speed > 0 and isFinite(speed)) then
		return zero
	end
	local t = p / speed
	local a = gravity - n * gravity:Dot(n)
	local targetAccel = -c.SlideFriction + c.SlideSlopeBoost * a:Dot(t)
	local maxSpeed = math.max(speed, c.SlideMaxSpeed)
	local nextSpeed = math.clamp(speed + targetAccel * dt, 0, maxSpeed)
	local desiredAccel = t * ((nextSpeed - speed) / dt)
	local passiveTangent = passive - n * passive:Dot(n)
	return desiredAccel - passiveTangent
end

local function runFace(s: Snapshot, f: Frame): Vector3?
	if f.wallNormal then
		return f.wallNormal
	end
	if f.now <= s.WallSeenUntil then
		return s.RunNormal
	end
	return nil
end

function Rules.CanKick(s: Snapshot, f: Frame, c: Config): boolean
	local face = runFace(s, f)
	if not face or f.grounded or f.now < s.WallReadyAt then
		return false
	end
	-- At the limit, only a face that was really run on gives one more.
	if s.WallCount >= c.MaxWallJumps then
		local ran = (s.WallSeenUntil - c.WallRunGrace) - (s.RunUntil - c.WallRunDuration)
		local earned = s.RunUntil > 0
			and s.WallSeenUntil > 0
			and face.Magnitude > 1e-4
			and face.Unit:Dot(s.RunNormal) >= c.SameWallDot
			and ran >= c.WallRunEarn - 1e-6
		if not earned then
			return false
		end
	end
	if not bit32.btest(f.buttons, 1) or bit32.btest(s.PrevButtons, 1) then
		return false
	end
	if s.State == "Mantle" or (s.State == "WallJump" and f.now < s.StateAt + c.WallDuration) then
		return false
	end
	if not isFinite(face.Magnitude) or face.Magnitude < 1e-4 or math.abs(face.Unit.Y) > c.WallMaxUpDot then
		return false
	end
	return (face - f.up * face.Y).Unit:Dot(s.LastWallNormal) < c.SameWallDot
end

-- How much lift a chain has left.
local function climb(chain: number, c: Config): number
	return math.clamp(1 - c.WallChainFade * math.max(0, chain - 2), c.WallChainFloor, 1)
end

-- A kick never ends faster than a full chain can, or than it arrived, so kicking between two
-- close walls cannot keep adding speed.
local function capKick(kick: Vector3, velocity: Vector3, up: Vector3, c: Config): Vector3
	local flat = velocity - up * velocity.Y
	local after = flat + kick - up * kick.Y
	local most = math.max(flat.Magnitude, math.sqrt(c.WallRunChainMax ^ 2 + c.WallJumpImpulse ^ 2))
	if after.Magnitude <= most then
		return kick
	end
	return after.Unit * most - flat + up * kick.Y
end

-- The kick turns the run toward the look. It redirects speed and never adds to it, except for
-- the push out from the wall.
local function wallKick(
	velocity: Vector3,
	h: Vector3,
	look: Vector3?,
	lift: number,
	up: Vector3,
	ran: number,
	c: Config
): Vector3
	local rise = up * math.max(0, c.WallJumpUp * lift - velocity.Y)
	local out = math.max(velocity:Dot(h), c.WallJumpImpulse)
	local flat = velocity - up * velocity.Y
	local along = flat - h * flat:Dot(h)
	local plain = h * (out - velocity:Dot(h)) + rise
	if not look or along.Magnitude < 1e-3 then
		return plain
	end
	local l = look - up * look.Y
	if not (l.Magnitude >= 1e-3 and l.Magnitude < math.huge) then
		return plain
	end
	l = l.Unit
	local t = along.Unit
	-- Turned round to jump: kick as far out as allowed, and give back what the turn braked off the run.
	local back = l:Dot(t) < 0 and l:Dot(h) > -0.5
	local carried = along.Magnitude
	if back then
		carried = math.max(carried, ran)
	end
	local speed = math.sqrt(carried ^ 2 + out ^ 2)
	local low = math.atan2(out, carried)
	local most = math.max(low, math.rad(c.WallJumpMaxAngle))
	local want = math.atan2(math.max(l:Dot(h), 0), math.max(l:Dot(t), 0))
	local angle = if back then most else math.clamp(want, low, most)
	return h * (speed * math.sin(angle)) + t * (speed * math.cos(angle)) - flat + rise
end

-- The speed wanted along the wall normal (positive is away from the wall): out fast enough to be
-- WallClear off the relief by the time it is reached, otherwise gently back in. True as well when
-- something deep and close cannot be reached that gently and needs the full run acceleration.
function Rules.Hover(gaps: Gaps, speed: number, c: Config): (number, boolean)
	if #gaps == 0 then
		return 0, false
	end
	local v, urgent = -c.WallHoverIn, false
	for _, stretch in gaps do
		-- The body arrives a little before its middle does.
		local time_ = math.max(c.WallHoverTime, (stretch.at - c.WallHoverLead) / math.max(speed, 1))
		local far = c.WallClear - stretch.gap
		local need = math.min(far / time_, c.WallHoverOut)
		if far > 0 then
			-- The speed that, built up at WallHoverEase, has covered the distance when it is reached.
			local spare = (c.WallHoverEase * time_) ^ 2 - 2 * c.WallHoverEase * far
			local eased = if spare >= 0 then c.WallHoverEase * time_ - math.sqrt(spare) else nil
			if far <= c.WallHoverShallow then
				-- Shallow trim is never dodged hard: the camera has the room to brush past it.
				need = math.min(eased or c.WallHoverSoft, c.WallHoverSoft)
			elseif eased then
				need = math.min(eased, c.WallHoverOut)
			elseif stretch.at < c.WallHoverNear then
				need = math.min(far / time_, c.WallHoverUrgent)
				urgent = true
			end
		end
		v = math.max(v, need)
	end
	return v, urgent
end

-- True when something close ahead sticks out too far to be cleared even at the fastest dodge, and the
-- wall is clear again behind it: a new run waits until it is past, instead of catching and clipping it.
local function tooLate(gaps: Gaps, speed: number, c: Config): boolean
	local caught = false
	for _, stretch in gaps do
		local far = c.WallClear - stretch.gap
		if far <= c.WallHoverShallow then
			if caught then
				return true
			end
		elseif stretch.at < c.WallHoverNear then
			local time_ = math.max(0, stretch.at - c.WallHoverLead) / math.max(speed, 1)
			caught = caught or far > c.WallHoverUrgent * time_
		end
	end
	return false
end

-- Returns the run force and, at an inner corner, the one-shot turn onto the new face.
local function wallDrive(s: Snapshot, n: Snapshot, f: Frame, wish: Vector3, c: Config): (Vector3?, Vector3?)
	local face = f.wallNormal
	if
		not face
		or not isFinite(face.Magnitude)
		or face.Magnitude < 1e-4
		or math.abs(face.Unit.Y) > c.WallMaxUpDot
		or bit32.btest(f.buttons, 2)
		or (s.State == "Jetpack" and bit32.btest(f.buttons, 1) and s.Fuel > 0)
	then
		return nil, nil
	end
	local h = (face - f.up * face.Y).Unit
	if h:Dot(s.LastWallNormal) >= c.SameWallDot then
		return nil, nil
	end
	-- Forward held with the view turned away is aiming a kick. Strafe keys still steer off.
	local look = if f.look then f.look - f.up * f.look.Y else nil
	local aiming = s.State == "WallRun"
		and h:Dot(s.RunNormal) >= c.SameWallDot
		and look ~= nil
		and look.Magnitude > 1e-3
		and wish.Magnitude > 1e-3
		and wish.Unit:Dot(look.Unit) > 0.9
		and wish.Unit:Dot(h) <= c.WallRunLookAway
		and wish:Dot(h) > c.WallRunIntent
	if wish:Dot(h) > c.WallRunIntent and not aiming then
		return nil, nil
	end
	local same = h:Dot(s.RunNormal) >= c.SameWallDot
	-- Only a kick or a landing buys a new timer, so wall to wall without one cannot climb for ever.
	local unpaid = s.WallSeenUntil > 0
	if (same or unpaid) and f.now >= s.RunUntil then
		return nil, nil
	end
	local fresh = s.State ~= "WallRun"
	-- A new face straight off the last one, without a kick. It inherits the time left.
	local corner = not same and (not fresh or f.now <= s.WallSeenUntil) and f.now < s.RunUntil
	-- A first catch is never taken from someone steering or drifting off the wall.
	if
		fresh
		and not corner
		and (s.WallChain or 0) == 0
		and (wish:Dot(h) > c.WallRunLeaveDot or f.velocity:Dot(h) > c.WallRunLeaveSpeed)
	then
		return nil, nil
	end
	if fresh and (f.brush or (not corner and f.height and f.height < c.WallRunMinHeight)) then
		return nil, nil
	end
	-- The direction comes from the keys, never from a velocity that a collision may have reversed.
	local along = wish - h * wish:Dot(h)
	if aiming and along.Magnitude > 1e-3 then
		along = along.Unit
	end
	-- Forward held into the face it just turned onto carries on the way the run was going.
	if wish:Dot(h) < -c.WallRunIntent then
		local onward: Vector3? = nil
		if corner and (along.Magnitude < c.WallRunIntent or along:Dot(s.RunNormal) < 0) then
			onward = s.RunNormal
		elseif same and not fresh and along.Magnitude < c.WallRunIntent then
			onward = s.RunDir
		end
		if onward then
			local flat = onward - h * onward:Dot(h)
			if flat.Magnitude > 1e-3 then
				along = flat.Unit
			end
		end
	end
	if along.Magnitude < c.WallRunIntent then
		return nil, nil
	end
	local dir = along.Unit
	local speed = f.velocity:Dot(dir)
	if not corner and speed < c.WallRunMinSpeed and not (same and not fresh) then
		return nil, nil
	end
	local chain = s.WallChain or 0
	-- A first catch is for someone looking the way they run. Backing or strafing past is a jump.
	if
		fresh
		and not corner
		and chain == 0
		and look
		and look.Magnitude > 1e-3
		and look.Unit:Dot(dir) < c.WallRunEntryLook
	then
		return nil, nil
	end
	if fresh and not corner and f.gaps and tooLate(f.gaps, speed, c) then
		return nil, nil
	end
	local goal = math.min(c.WallRunSpeed + c.WallRunChainSpeed * chain, c.WallRunChainMax)
	local velocity = f.velocity
	local flat = velocity - f.up * velocity.Y
	local turn: Vector3? = nil
	-- Speed wanted along the normal. Without a relief reading the runner presses on the wall.
	local function side(along_: number): (number, boolean)
		if f.gaps then
			return Rules.Hover(f.gaps, along_, c)
		end
		return -c.WallRunPull, false
	end
	if corner then
		-- Turn before contact, so the new face neither stops the run nor bounces it back.
		local keep = math.max(c.WallRunCornerKeep * flat.Magnitude, speed)
		local out = side(keep)
		turn = dir * keep - flat + h * out
	elseif fresh then
		-- The speed goes along the wall instead of being lost against it: after a kick,
		-- and on a first contact, less of it the steeper the approach.
		local heading = if flat.Magnitude > 1e-3 then speed / flat.Magnitude else 1
		local steep =
			math.clamp((c.WallRunEntryDot - heading) / (c.WallRunEntryDot - c.WallRunSteepDot), 0, 1)
		local keep = c.WallRunEntryKeep + (c.WallRunSteepKeep - c.WallRunEntryKeep) * steep
		local want = if chain > 0
			then math.min(c.WallRunCornerKeep * flat.Magnitude, math.max(speed, goal))
			else math.min(keep * flat.Magnitude, c.WallRunChainMax)
		local out = side(want)
		turn = dir * math.max(0, want - speed) + h * math.max(0, out - velocity:Dot(h))
	elseif same and s.RunDir and dir:Dot(s.RunDir) >= c.SameWallDot and speed > 0 then
		-- Carry both components around a bend. Re-projecting the old world
		-- velocity loses pace and makes the hover controller fight the turn.
		local alongSpeed = flat:Dot(s.RunDir)
		if alongSpeed > 0 and (h - s.RunNormal).Magnitude > 1e-5 then
			turn = dir * alongSpeed + h * flat:Dot(s.RunNormal) - flat
		end
	end
	if turn then
		velocity += turn
		speed = velocity:Dot(dir)
		if turn.Magnitude < 1e-3 then
			turn = nil
		end
	end
	if not same and not corner and not unpaid then
		n.RunUntil = f.now + c.WallRunDuration
	end
	n.RunNormal, n.WallSeenUntil = h, f.now + c.WallRunGrace
	n.RunDir = dir
	n.State = "WallRun"
	n.Plain = false
	n.JumpAvailable, n.CoyoteUntil, n.BufferUntil = false, -1, -1
	-- Preserve faster approaches. Along the normal the runner follows the wall and its relief.
	local age = f.now - (n.RunUntil - c.WallRunDuration)
	-- Spread what is left to gain over what is left of the ramp, so the speed is felt building.
	local forward = math.clamp((goal - speed) / math.max(c.WallRunRampTime - age, f.dt), 0, c.WallRunAccel)
	-- Sideways it eases in and out, unless something is about to be hit. With no relief read, the gap
	-- to the solid face is matched without teleporting or cancelling the solver's forward contacts.
	local read = f.gaps ~= nil and #f.gaps > 0
	local out, urgent = side(speed)
	if not read and f.wallGap then
		out = math.clamp(-f.wallGap * c.WallRunResponse, -c.WallRunPull, c.WallRunPush)
	end
	local most = if urgent or not read then c.WallRunAccel else c.WallHoverEase
	-- A quick dodge holds its speed until it is nearly there and then stops at once: easing off early
	-- would leave the body short, and late would throw the run off the wall.
	local drift = velocity:Dot(h)
	if drift > 0 and out < drift then
		most = c.WallRunAccel -- stopping an outward move is never left to the easing
	end
	if drift > c.WallHoverOut / 2 and out < drift then
		most = c.WallHoverBrake
		if out > 0 then
			-- `out` asks to arrive in WallHoverTime: this is the speed that can still stop in that distance.
			out = math.min(drift, math.sqrt(c.WallHoverBrake * out * c.WallHoverTime))
		end
	end
	local inward = math.clamp((out - velocity:Dot(h)) / f.dt, -most, most)
	local vy = f.velocity.Y
	local lift = c.WallRunLift * climb(chain, c)
	local g = c.WallRunGravity
		+ (c.WallRunEndGravity - c.WallRunGravity) * math.clamp(age / c.WallRunDuration, 0, 1)
	local vertical = math.max(-g, (-c.WallRunFall - vy) / f.dt)
	-- The margin matters: a hair above the lift must still sag, or the run floats level to its end.
	if vy > lift + 0.5 then
		vertical = math.max(f.gravity.Y, (lift - vy) / f.dt)
	elseif not fresh and age < c.WallRunCatchTime then
		vertical = math.min((lift - vy) / f.dt, c.WallRunCatchAccel)
	elseif vy < -c.WallRunFall then
		vertical = math.min((-c.WallRunFall - vy) / f.dt, c.WallRunCatchAccel)
	end
	local up = f.up * (math.min(vertical, c.WallRunCatchAccel) - f.gravity.Y)
	return dir * forward + h * inward + up, turn
end

local function mantleDrive(delta: Vector3, f: Frame, c: Config): Vector3
	-- Lift the soles clear before moving over the lip. Let gravity settle the last few inches.
	local horizontal = delta - f.up * delta.Y
	local crossing = delta.Y <= 0
	local goal = if crossing then horizontal else f.up * 0
	if not crossing or horizontal.Magnitude > c.MantleArrival then
		goal += f.up * (delta.Y + c.MantleLift)
	end
	local desired = goal * c.MantleResponse
	if desired.Magnitude > c.MantleSpeed then
		desired = desired.Unit * c.MantleSpeed
	end
	local correction = (desired - f.velocity) / f.dt
	if correction.Magnitude > c.MantleAccel then
		correction = correction.Unit * c.MantleAccel
	end
	return correction - f.gravity
end

function Rules.Step(s: Snapshot, f: Frame, c: Config): Result
	local n = table.clone(s)
	local up = f.up
	-- Vector construction uses the input vector type in Studio and in Lune.
	local zero = f.velocity * 0
	local wish = f.wish or zero
	wish = wish - up * wish.Y
	local mag = wish.Magnitude
	if not (mag > (f.up * c.MoveDeadzone).Magnitude and mag < math.huge) then
		wish = zero
	elseif mag > 1 then
		wish = wish.Unit
	end
	local drive, kick, accel = zero, zero, zero
	local jumpHeld = bit32.btest(f.buttons, 1)
	local jumpPressed = jumpHeld and not bit32.btest(s.PrevButtons, 1)
	local slideHeld = bit32.btest(f.buttons, 2)
	local slidePressed = slideHeld and not bit32.btest(s.PrevButtons, 2)
	local wasSlide = s.State == "Slide"
	n.Fuel = math.clamp(s.Fuel + (if f.grounded then c.FuelRegen * f.dt else 0), 0, c.FuelCapacity)
	if not jumpHeld then
		n.JetArmed = true
		n.JetReadyAt = 0
	end
	n.PrevButtons = f.buttons
	-- Letting go ends the opening boost for this airtime.
	if s.State == "Jetpack" and not jumpHeld then
		n.BoostSpent = true
	end
	n.WasGrounded = f.grounded
	n.SlideQueued = false
	if f.grounded then
		n.WallCount, n.LastWallNormal = 0, zero
		n.RunNormal, n.RunUntil, n.WallSeenUntil = zero, -1, -1
		n.MantleTarget = zero
		n.WallChain = 0
		n.BoostSpent = false
		n.Plain = true
		n.JumpAvailable = true
		n.CoyoteUntil = -1
	elseif s.WasGrounded and s.JumpAvailable then
		n.CoyoteUntil = f.now + c.CoyoteTime
	elseif f.now > s.CoyoteUntil then
		n.JumpAvailable = false
	end
	if jumpPressed then
		n.BufferUntil = f.now + c.JumpBuffer
	elseif f.now > s.BufferUntil then
		n.BufferUntil = -1
	end
	if not f.grounded then
		n.SlideTapUntil = -1
		n.GroundWishDir, n.GroundTurnUntil = zero, -1
		if slidePressed then
			n.SlideBufferUntil = f.now + c.SlideBuffer
		end
	end
	local buffered = f.now <= (s.SlideBufferUntil or -1)
	n.State = "Airborne"
	if n.JumpAvailable and n.BufferUntil >= f.now then
		n.JumpAvailable, n.WasGrounded = false, false
		n.CoyoteUntil, n.BufferUntil = -1, -1
		if wasSlide then
			n.SlideReadyAt = f.now + c.SlideCooldown
			n.Plain = false
		end
		kick = up * (c.JumpSpeed - f.velocity.Y)
		n.JetReadyAt = f.now + c.JetDelay
	elseif not f.grounded then
		if wasSlide then
			n.SlideReadyAt = f.now + c.SlideCooldown
			n.Plain = false
		end
		if s.State == "WallJump" and f.now < s.StateAt + c.WallDuration then
			n.State = "WallJump"
			return { next = n, drive = drive, kick = kick, accel = accel }
		end
		local position, target = f.position, f.mantleTarget
		if s.State == "Mantle" then
			n.BufferUntil = -1
			if position and f.now < s.StateAt + c.MantleDuration then
				n.State = "Mantle"
				accel = mantleDrive(s.MantleTarget - position, f, c)
			else
				n.StateAt, n.MantleTarget = f.now, zero
			end
			return { next = n, drive = drive, kick = kick, accel = accel }
		end
		if jumpPressed and position and target and f.now >= s.MantleReadyAt then
			local delta = target - position
			local across = delta - up * delta.Y
			if
				delta.Y >= c.MantleMinHeight
				and delta.Y <= c.MantleMaxHeight
				and across.Magnitude > 0
				and isFinite(across.Magnitude)
				and wish:Dot(across.Unit) >= c.MantleApproach
			then
				n.State, n.StateAt = "Mantle", f.now
				n.MantleTarget, n.MantleReadyAt = target, f.now + c.MantleCooldown
				n.JumpAvailable, n.JetArmed = false, false
				n.CoyoteUntil, n.BufferUntil = -1, -1
				accel = mantleDrive(delta, f, c)
				return { next = n, drive = drive, kick = kick, accel = accel }
			end
		end
		local face = runFace(s, f)
		if face and Rules.CanKick(s, f, c) then
			local h = (face - up * face.Y).Unit
			-- The speed a real run had reached. A touch has none to give back.
			local ran = (s.WallSeenUntil - c.WallRunGrace) - (s.RunUntil - c.WallRunDuration)
			local had = 0
			if s.WallSeenUntil > 0 and ran >= c.WallRunEarn then
				local goal =
					math.min(c.WallRunSpeed + c.WallRunChainSpeed * (s.WallChain or 0), c.WallRunChainMax)
				-- A short run had not finished building its speed.
				local built = math.clamp(ran / c.WallRunRampTime, 0, 1)
				had = c.SprintSpeed + (goal - c.SprintSpeed) * built
			end
			kick = capKick(
				wallKick(f.velocity, h, f.look, climb(s.WallChain or 0, c), up, had, c),
				f.velocity,
				up,
				c
			)
			n.State, n.StateAt = "WallJump", f.now
			n.WallCount, n.LastWallNormal = math.min(s.WallCount + 1, c.MaxWallJumps), h
			n.WallChain = (s.WallChain or 0) + 1
			n.Plain = false
			n.WallReadyAt = f.now + c.WallCooldown
			n.WallSeenUntil = -1
			n.JumpAvailable, n.JetArmed = false, false
			n.CoyoteUntil, n.BufferUntil = -1, -1
			return { next = n, drive = drive, kick = kick, accel = accel }
		end
		-- Kill the incoming component just before a blocking post, keeping
		-- any glancing motion. A deliberate jump above still takes priority.
		if f.barrier and s.State == "WallRun" then
			kick = f.barrier * math.max(0, -f.velocity:Dot(f.barrier))
			n.StateAt = f.now
			return { next = n, drive = drive, kick = kick, accel = accel }
		end
		local running, turn = wallDrive(s, n, f, wish, c)
		if running then
			if s.State ~= "WallRun" then
				n.StateAt = f.now
			end
			return { next = n, drive = drive, kick = turn or kick, accel = running }
		end
		local v = f.velocity - up * f.velocity.Y
		local speed = v.Magnitude
		-- Let a tap finish as a normal jump. A separate airborne press engages immediately.
		local jetting = jumpHeld and n.JetArmed and (jumpPressed or f.now >= n.JetReadyAt) and n.Fuel > 0
		-- Speed above a sprint was earned somewhere: a slide, a kick, a portal.
		if jetting or speed > c.SprintSpeed + 1 then
			n.Plain = false
		end
		if n.Plain then
			-- Head straight for the wished velocity, so nothing drifts and letting go stops.
			local goal = zero
			if wish.Magnitude > 0 then
				goal = wish.Unit * math.max(c.WalkSpeed * wish.Magnitude, speed)
			end
			local change = goal - v
			local rate = if wish.Magnitude > 0 then c.AirControlAccel else c.AirControlBrake
			local size = change.Magnitude
			if size > 1e-6 then
				accel = change / size * math.min(rate, size / f.dt)
			end
		elseif
			s.Plain == false
			and wish.Magnitude > 0
			and speed > c.WalkSpeed
			and v:Dot(wish.Unit) > -0.25 * speed
		then
			-- Earned speed steers: the heading turns toward the wish and the speed stays the same.
			local d = wish.Unit
			local ahead = v / speed
			local cosine = math.clamp(ahead:Dot(d), -1, 1)
			local side = d - ahead * cosine
			if side.Magnitude > 1e-4 then
				local step = math.min(math.acos(cosine), c.AirTurnAccel / speed * f.dt)
				local turned = (ahead * math.cos(step) + side.Unit * math.sin(step)) * speed
				accel = (turned - v) / f.dt
			end
		elseif wish.Magnitude > 0 then
			local d = wish.Unit
			local gain = math.clamp(c.WalkSpeed * wish.Magnitude - v:Dot(d), 0, c.AirAccel * f.dt)
			local candidate = v + d * gain
			local cap = math.max(c.WalkSpeed, speed)
			if candidate.Magnitude > cap then
				candidate = candidate.Unit * cap
			end
			accel = (candidate - v) / f.dt
		elseif speed > 0 then
			accel = -v.Unit * math.min(c.AirDecel, speed / f.dt)
		end
		-- A wall that simply ran out lets the runner down gently for as long as a late kick counts.
		if
			not jetting
			and not slideHeld
			and not f.wallNormal
			and f.now <= s.WallSeenUntil
			and f.now < s.RunUntil
			and wish.Magnitude > 0
			and wish:Dot(s.RunNormal) <= c.WallRunIntent
		then
			accel -= f.gravity * c.WallRunEndSupport
		end
		if jetting then
			n.State = "Jetpack"
			-- Fuel pays for height, so the next wall may start a timer of its own.
			if f.now > s.WallSeenUntil then
				n.WallSeenUntil = -1
			end
			n.JetReadyAt = 0
			-- Relighting burns a little extra, so tapping cannot stretch a tank by coasting between taps.
			if s.BoostSpent and s.State ~= "Jetpack" then
				n.Fuel = math.max(0, n.Fuel - c.FuelDrain * c.JetRestartTime)
			end
			local cost = c.FuelDrain * f.dt
			local fraction = math.min(1, n.Fuel / cost)
			n.Fuel = math.max(0, n.Fuel - cost)
			if n.Fuel < 1e-6 then
				n.Fuel = 0
			end
			-- Scale the last partly fueled tick. Never brake an existing upward launch.
			-- Use the predicted entry time so resimulation produces the same opening thrust.
			local boosting = not s.BoostSpent and (s.State ~= "Jetpack" or f.now < s.StateAt + c.JetBoostTime)
			if not boosting then
				n.BoostSpent = true
			end
			local rise = if boosting then c.JetBoostRise else c.JetRiseSpeed
			local limit = if boosting then c.JetBoostAccel else c.JetAccel
			local gain = math.min(limit, (rise - f.velocity.Y) / f.dt)
			local thrust = math.max(0, gain - f.gravity:Dot(up))
			accel += up * (thrust * fraction)
		end
	else
		local normalMag = f.normal.Magnitude
		local normal = if normalMag > 1e-4 and isFinite(normalMag) then f.normal / normalMag else up
		local p = f.velocity - normal * f.velocity:Dot(normal)
		local pSpeed = p.Magnitude
		local horiz = f.velocity - up * f.velocity:Dot(up)
		local enterSlide = false
		local staySlide = false
		local fast = horiz.Magnitude >= c.SlideMinSpeed and pSpeed > c.SlideExitSpeed
		local landed = not s.WasGrounded and (slideHeld or buffered) and fast and f.now >= s.SlideReadyAt
		-- Ctrl slightly before reaching speed still counts while held. A
		-- released tap is reserved for the existing landing queue.
		if slidePressed and f.sprint and not fast and f.now >= s.SlideReadyAt then
			n.SlideBufferUntil = f.now + c.SlideBuffer
		elseif not slideHeld and not s.SlideQueued then
			n.SlideBufferUntil = -1
		end
		local asked = slidePressed
			or (slideHeld and buffered)
			or (s.SlideQueued == true and (slideHeld or buffered))
		if wasSlide then
			if
				(slideHeld or f.now < (s.SlideTapUntil or -1))
				and pSpeed > c.SlideExitSpeed
				and f.now < s.StateAt + c.SlideDuration
			then
				staySlide = true
			else
				n.SlideReadyAt = f.now + c.SlideCooldown
			end
		elseif s.WasGrounded and asked and f.now >= s.SlideReadyAt and fast then
			enterSlide = true
		end

		if landed then
			-- Slide held at touchdown: coast this one step without braking, then slide.
			n.SlideQueued = true
			n.SlideBufferUntil = f.now + c.SlideBuffer
			n.State = "Airborne"
		elseif enterSlide then
			n.State = "Slide"
			n.SlideTapUntil = if s.SlideQueued and not slideHeld then f.now + c.SlideTapTime else -1
			n.SlideBufferUntil = -1
			-- A slide off a landing only tops up to what a sprint slide gives, so hops cannot pump it.
			local most = if s.SlideQueued then c.SprintSpeed + c.SlideImpulse else c.SlideMaxSpeed
			local room = math.max(0, most - pSpeed)
			local kickMag = math.min(c.SlideImpulse, room)
			kick = (p / pSpeed) * kickMag
		elseif staySlide then
			n.State = "Slide"
			accel = Rules.SlideAcceleration(f.velocity, normal, f.gravity, f.passiveTangentAccel, f.dt, c)
			-- A small lip can launch the ground controller upward. Only
			-- damp separation while there is still walkable support below.
			local separation = (f.velocity - (f.floorVelocity or zero)):Dot(normal)
			if separation > 0 then
				accel -= normal * (separation / f.dt)
			end
		else
			n.State = if wish.Magnitude == 0 then "Idle" elseif f.sprint then "Sprint" else "Walk"
			drive = wish * (if f.sprint then c.SprintSpeed else c.WalkSpeed)
			if wish.Magnitude > 0 then
				local last, dir = s.GroundWishDir, wish.Unit
				if
					last
					and last.Magnitude > 0.5
					and dir:Dot(last) < math.cos(math.rad(c.GroundTurnTriggerDeg))
				then
					n.GroundTurnUntil = f.now + c.GroundTurnTime
				end
				n.GroundWishDir = dir
			end
			local turning = f.now < (n.GroundTurnUntil or -1)
			local relative = f.velocity - (f.floorVelocity or zero)
			-- Ease back to running speed only while continuing in the slide direction.
			-- Braking, reversals and genuine impacts retain normal ground control.
			local easeLeft = n.SlideReadyAt - c.SlideCooldown + c.SlideExitEase - f.now
			if easeLeft > f.dt and drive.Magnitude > 0 then
				local extra = relative:Dot(drive.Unit) - drive.Magnitude
				if relative:Dot(drive.Unit) > c.SlideExitSpeed and relative.Unit:Dot(drive.Unit) > 0.97 then
					drive += drive.Unit * extra * (1 - f.dt / easeLeft)
				end
			end
			accel = Rules.GroundDrive(relative, drive, up, turning, f.dt, c) - f.passiveTangentAccel
		end
	end
	if n.State ~= s.State then
		n.StateAt = f.now
	end
	return { next = n, drive = drive, kick = kick, accel = accel }
end

return Rules
