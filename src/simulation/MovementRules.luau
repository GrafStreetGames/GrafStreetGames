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
}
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
	position: Vector3?,
	wallNormal: Vector3?,
	mantleTarget: Vector3?,
}
export type Result = { next: Snapshot, drive: Vector3, kick: Vector3, accel: Vector3 }
type Config = {
	read WalkSpeed: number,
	read SprintSpeed: number,
	read MoveDeadzone: number,
	read JumpSpeed: number,
	read CoyoteTime: number,
	read JumpBuffer: number,
	read AirAccel: number,
	read AirDecel: number,
	read SlideMinSpeed: number,
	read SlideImpulse: number,
	read SlideExitSpeed: number,
	read SlideFriction: number,
	read SlideSlopeBoost: number,
	read SlideMaxSpeed: number,
	read SlideDuration: number,
	read SlideCooldown: number,
	read FuelCapacity: number,
	read FuelDrain: number,
	read FuelRegen: number,
	read JetDelay: number,
	read JetBoostTime: number,
	read JetBoostRise: number,
	read JetBoostAccel: number,
	read JetRiseSpeed: number,
	read JetAccel: number,
	read WallReach: number,
	read WallRunSpeed: number,
	read WallRunMinSpeed: number,
	read WallRunDuration: number,
	read WallRunGrace: number,
	read WallRunAccel: number,
	read WallRunGravity: number,
	read WallRunFall: number,
	read WallRunPull: number,
	read WallRunIntent: number,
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
	if not face or f.grounded or s.WallCount >= c.MaxWallJumps or f.now < s.WallReadyAt then
		return false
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

local function wallDrive(s: Snapshot, n: Snapshot, f: Frame, wish: Vector3, c: Config): Vector3?
	local face = f.wallNormal
	if
		not face
		or not isFinite(face.Magnitude)
		or face.Magnitude < 1e-4
		or math.abs(face.Unit.Y) > c.WallMaxUpDot
		or s.WallCount >= c.MaxWallJumps
	then
		return nil
	end
	local h = (face - f.up * face.Y).Unit
	if h:Dot(s.LastWallNormal) >= c.SameWallDot or wish:Dot(h) > c.WallRunIntent then
		return nil
	end
	local along = wish - h * wish:Dot(h)
	if along.Magnitude < c.WallRunIntent then
		return nil
	end
	local dir = along.Unit
	local speed = f.velocity:Dot(dir)
	local same = h:Dot(s.RunNormal) >= c.SameWallDot
	if same and f.now >= s.RunUntil then
		return nil
	end
	if speed < c.WallRunMinSpeed and not (same and s.State == "WallRun") then
		return nil
	end
	if not same then
		n.RunUntil = f.now + c.WallRunDuration
	end
	n.RunNormal, n.WallSeenUntil = h, f.now + c.WallRunGrace
	n.State = "WallRun"
	n.JumpAvailable, n.CoyoteUntil, n.BufferUntil = false, -1, -1
	-- Preserve faster approaches. A light inward force keeps the runner against the surface.
	local forward = math.clamp((c.WallRunSpeed - speed) / f.dt, 0, c.WallRunAccel)
	local inward = math.clamp((-c.WallRunPull - f.velocity:Dot(h)) / f.dt, -c.WallRunAccel, c.WallRunAccel)
	local vy = f.velocity.Y
	local vertical = math.max(-c.WallRunGravity, (-c.WallRunFall - vy) / f.dt)
	if vy > 0 then
		vertical = math.max(f.gravity.Y, -vy / f.dt)
	end
	return dir * forward + h * inward + f.up * (math.min(vertical, c.WallRunAccel) - f.gravity.Y)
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
	n.WasGrounded = f.grounded
	if f.grounded then
		n.WallCount, n.LastWallNormal = 0, zero
		n.RunNormal, n.RunUntil, n.WallSeenUntil = zero, -1, -1
		n.MantleTarget = zero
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
	n.State = "Airborne"
	if n.JumpAvailable and n.BufferUntil >= f.now then
		n.JumpAvailable, n.WasGrounded = false, false
		n.CoyoteUntil, n.BufferUntil = -1, -1
		if wasSlide then
			n.SlideReadyAt = f.now + c.SlideCooldown
		end
		kick = up * (c.JumpSpeed - f.velocity.Y)
		n.JetReadyAt = f.now + c.JetDelay
	elseif not f.grounded then
		if wasSlide then
			n.SlideReadyAt = f.now + c.SlideCooldown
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
			kick = h * math.max(0, c.WallJumpImpulse - f.velocity:Dot(h))
				+ up * math.max(0, c.WallJumpUp - f.velocity.Y)
			n.State, n.StateAt = "WallJump", f.now
			n.WallCount, n.LastWallNormal = s.WallCount + 1, h
			n.WallReadyAt = f.now + c.WallCooldown
			n.WallSeenUntil = -1
			n.JumpAvailable, n.JetArmed = false, false
			n.CoyoteUntil, n.BufferUntil = -1, -1
			return { next = n, drive = drive, kick = kick, accel = accel }
		end
		local running = wallDrive(s, n, f, wish, c)
		if running then
			if s.State ~= "WallRun" then
				n.StateAt = f.now
			end
			return { next = n, drive = drive, kick = kick, accel = running }
		end
		local v = f.velocity - up * f.velocity.Y
		local speed = v.Magnitude
		if wish.Magnitude > 0 then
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
		-- Let a tap finish as a normal jump. A separate airborne press engages immediately.
		if jumpHeld and n.JetArmed and (jumpPressed or f.now >= n.JetReadyAt) and n.Fuel > 0 then
			n.State = "Jetpack"
			n.JetReadyAt = 0
			local cost = c.FuelDrain * f.dt
			local fraction = math.min(1, n.Fuel / cost)
			n.Fuel = math.max(0, n.Fuel - cost)
			if n.Fuel < 1e-6 then
				n.Fuel = 0
			end
			-- Scale the last partly fueled tick. Never brake an existing upward launch.
			-- Use the predicted entry time so resimulation produces the same opening thrust.
			local boosting = s.State ~= "Jetpack" or f.now < s.StateAt + c.JetBoostTime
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
		if wasSlide then
			if slideHeld and pSpeed > c.SlideExitSpeed and f.now < s.StateAt + c.SlideDuration then
				staySlide = true
			else
				n.SlideReadyAt = f.now + c.SlideCooldown
			end
		elseif
			s.WasGrounded
			and slidePressed
			and f.now >= s.SlideReadyAt
			and horiz.Magnitude >= c.SlideMinSpeed
			and pSpeed > c.SlideExitSpeed
		then
			enterSlide = true
		end

		if enterSlide then
			n.State = "Slide"
			local room = math.max(0, c.SlideMaxSpeed - pSpeed)
			local kickMag = math.min(c.SlideImpulse, room)
			kick = (p / pSpeed) * kickMag
		elseif staySlide then
			n.State = "Slide"
			accel = Rules.SlideAcceleration(f.velocity, normal, f.gravity, f.passiveTangentAccel, f.dt, c)
		else
			n.State = if wish.Magnitude == 0 then "Idle" elseif f.sprint then "Sprint" else "Walk"
			drive = wish * (if f.sprint then c.SprintSpeed else c.WalkSpeed)
		end
	end
	if n.State ~= s.State then
		n.StateAt = f.now
	end
	return { next = n, drive = drive, kick = kick, accel = accel }
end

return Rules
