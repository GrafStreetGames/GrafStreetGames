--!strict
local Traversal = require(script.Parent.Parent.Traversal)
local config = require(game:GetService("ReplicatedStorage").Shared.Config.MovementConfig)
local up = Vector3.yAxis
local flat = Vector3.new(1, 0, 1)
local hull = Vector3.new(2.4, 4.55, 2.4)
local clearance = 2.36
local Motion = {}

function Motion.new(point: Vector3, index: number, now: number)
	return {
		pos = point,
		vel = Vector3.zero,
		normal = Vector3.zero,
		along = Vector3.zero,
		mode = "Idle",
		since = now,
		search = now + 0.45 + (index - 1) * 1.35,
		side = if index == 1 then 1 else -1,
		turn = now + index * 0.72,
		pace = 14,
		range = 25 + index * 5,
		dodge = now + index * 1.5,
		random = Random.new(),
		avoid = Vector3.zero,
		avoidUntil = now,
		approach = false,
		plane = Vector3.zero,
	}
end
type State = typeof(Motion.new(Vector3.zero, 1, 0))

local function change(s: State, name: string, now: number)
	if s.mode ~= name then
		s.since = now
		s.mode = name
	end
end

local function blocked(pos: Vector3, delta: Vector3, walls: RaycastParams)
	return delta.Magnitude > 0.001 and workspace:Blockcast(CFrame.new(pos), hull, delta, walls) ~= nil
end

local function tangentTo(normal: Vector3, previous: Vector3): Vector3
	local tangent = up:Cross(normal)
	return if tangent:Dot(previous) < 0 then -tangent else tangent
end

-- Check the same ten studs of runway in short sweeps along the surface.
local function runway(pos: Vector3, n: Vector3, along: Vector3, walls: RaycastParams): boolean
	for _ = 1, 4 do
		local ahead = pos + along * 2.5
		local face, distance = Traversal.Track(ahead, n, clearance + 0.8, walls)
		if not face or not distance or math.abs(distance - clearance) > 0.75 then
			return false
		end
		local nextPos = ahead + face * (clearance - distance)
		if blocked(pos, nextPos - pos, walls) then
			return false
		end
		pos = nextPos
		n = face
		along = tangentTo(n, along)
	end
	return true
end

-- Seek an unobstructed stretch with room to launch and travel along the face.
local function seek(s: State, forward: Vector3, walls: RaycastParams)
	local best = -math.huge
	for i = 0, 9 do
		local dir = CFrame.Angles(0, i * math.pi / 5, 0):VectorToWorldSpace(forward)
		local hit = workspace:Raycast(s.pos + up * 2.8, dir * 19, walls)
		if not hit or math.abs(hit.Normal.Y) > 0.12 then
			continue
		end
		local n = (hit.Normal * flat).Unit
		local dist = (s.pos - hit.Position):Dot(n)
		if dist < 1.35 then
			continue
		end
		local tangent = up:Cross(n)
		if tangent:Dot(forward) < 0 then
			tangent = -tangent
		end
		local score = tangent:Dot(forward) * 9 - dist
		if score <= best then
			continue
		end
		local launch = s.pos + n * (clearance - dist)
		if
			blocked(s.pos, launch - s.pos, walls)
			or blocked(launch, up * 4, walls)
			or not runway(launch + up * 3, n, tangent, walls)
		then
			continue
		end
		best = score
		s.plane = hit.Position
		s.normal = n
		s.along = tangent
		s.approach = true
	end
end

local function release(s: State, now: number, kick: boolean)
	s.approach = false
	s.search = now + s.random:NextNumber(2.2, 4)
	s.vel = s.along * 18
		+ s.normal * (if kick then config.WallJumpImpulse else 8)
		+ up * (if kick then 16 else 0)
	change(s, "WallJump", now)
end

function Motion.step(
	s: State,
	forward: Vector3,
	distance: number,
	now: number,
	dt: number,
	walls: RaycastParams,
	aiming: boolean
)
	local age = now - s.since
	if s.mode == "WallRun" then
		local n = s.normal
		local speed = math.min(config.WallRunSpeed, 23 + age * 28)
		local step = s.along * speed * dt
		local face, gap = Traversal.Track(s.pos + step, n, clearance + 0.7, walls)
		if
			not face
			or not gap
			or math.abs(gap - clearance) > 0.65
			or age > 1.05
			or forward:Dot(s.along) < -0.32
			or blocked(s.pos, step + s.along * 1.4, walls)
		then
			release(s, now, true)
			return
		end
		s.along = tangentTo(face, s.along)
		s.normal = face
		step += face * (clearance - gap) * math.min(dt * 18, 1) + up * (if age < 0.23
			then 15 - age * 40
			else 3 - age * 6) * dt
		if blocked(s.pos, step, walls) then
			release(s, now, false)
			return
		end
		s.pos += step
		s.vel = step / dt
		return
	end
	if s.mode == "WallJump" or s.mode == "Airborne" then
		local v = s.vel - up * workspace.Gravity * dt
		local step = v * flat * dt
		if blocked(s.pos, step, walls) then
			step = Vector3.zero
			v = up * v.Y
		end
		local nextPos = s.pos + step
		if v.Y > 0 and blocked(nextPos, up * v.Y * dt, walls) then
			v = v * flat
		end
		local floor = workspace:Raycast(nextPos, -up * (3 + math.max(0, -v.Y * dt)), walls)
		if v.Y <= 0 and floor and floor.Normal.Y > 0.65 then
			s.pos = floor.Position + up * 3
			s.vel = v * flat
			change(s, "Walk", now)
		else
			s.pos = nextPos + up * v.Y * dt
			s.vel = v
			if age > 0.12 then
				change(s, "Airborne", now)
			end
		end
		return
	end
	if now >= s.turn and not s.approach then
		s.side = -s.side
		s.turn = now + s.random:NextNumber(1.05, 2.4)
		s.pace = s.random:NextNumber(12, 22)
		s.range = s.random:NextNumber(24, 42)
	end
	if
		now >= s.avoidUntil
		and now >= s.search
		and not aiming
		and distance > 16
		and not s.approach
		and s.mode ~= "Slide"
	then
		s.search = now + 0.65
		seek(s, forward, walls)
	end
	local right = forward:Cross(up)
	local wanted = forward * math.clamp((distance - s.range) * 1.5, -14, config.SprintSpeed * 0.8)
		+ right * s.side * s.pace
	if aiming then
		wanted *= 0.48
	end
	if now < s.avoidUntil then
		wanted = s.avoid
	elseif s.approach then
		local gap = (s.pos - s.plane):Dot(s.normal) - clearance
		if math.abs(gap) < 0.55 then
			local lift = dt * 16
			local delta = s.along * dt * 20 + up * lift - s.normal * gap
			if not blocked(s.pos, delta, walls) and not blocked(s.pos, up * 3, walls) then
				s.approach = false
				s.pos += delta
				s.vel = s.along * 20 + up * 16
				change(s, "WallRun", now)
				return
			end
			s.approach = false
		end
		wanted = s.along * 7 - s.normal * math.clamp(gap * 8, -12, 26)
	elseif s.mode == "Slide" and age < 0.55 then
		wanted = s.along * (32 - 18 * age)
	elseif now > s.dodge and not aiming and distance > 21 then
		s.dodge = now + s.random:NextNumber(3, 5)
		s.along = (forward * 0.62 + right * s.side * 0.78).Unit
		wanted = s.along * 32
		s.vel = wanted
		change(s, "Slide", now)
	end
	local v = (s.vel * flat):Lerp(wanted, 1 - math.exp(-dt * (if s.approach then 18 else 8)))
	local step = v * dt
	if now < s.avoidUntil and s.avoid.Magnitude < 1 then
		return
	end
	local nextPos = s.pos + step
	local floor = workspace:Raycast(nextPos + up, -up * 5, walls)
	if not floor or floor.Normal.Y < 0.72 or floor.Distance < 3.2 or blocked(s.pos, step, walls) then
		s.approach = false
		s.search = now + 0.35
		-- Pick a clear escape once and commit long enough to clear the corner.
		local best = -math.huge
		local escape = Vector3.zero
		for i = 0, 7 do
			local d = CFrame.Angles(0, math.pi * i / 4, 0):VectorToWorldSpace(forward)
			local test = workspace:Raycast(s.pos + d * 4 + up, -up * 5, walls)
			if not test or test.Normal.Y < 0.72 or test.Distance < 3.2 or blocked(s.pos, d * 4, walls) then
				continue
			end
			local score = d:Dot(forward) + d:Dot(right) * s.side * 0.65
			if score > best then
				best = score
				escape = d * 17
			end
		end
		s.avoid = escape
		s.avoidUntil = now + 0.42
		s.turn = now + 0.65
		s.vel = Vector3.zero
		change(s, "Idle", now)
		return
	end
	s.pos = floor.Position + up * 3
	s.vel = v
	if s.mode ~= "Slide" or now - s.since >= 0.55 then
		change(s, if v.Magnitude > 25 then "Sprint" elseif v.Magnitude > 1 then "Walk" else "Idle", now)
	end
end
return Motion
