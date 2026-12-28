--!strict
-- R15 pose curves. The stride clock is continuous across direction and speed changes.
local Pose = {}
local rotate = CFrame.Angles
local rad = math.rad
export type Sample = {
	state: string,
	age: number,
	root: CFrame,
	velocity: Vector3,
	aim: Vector3,
	normal: Vector3,
	lean: number,
	drop: number,
	cycles: number,
	strideSpeed: number,
	bank: number,
	phase: number?,
}

-- Thigh lift, knee flexion, foot pitch in degrees. Beginning at the passing
-- pose, drive the knee, reach, accept weight, push off and fold the heel.
local run = {
	Vector3.new(56, 112, -30),
	Vector3.new(83, 87, -10),
	Vector3.new(60, 25, 7),
	Vector3.new(35, 32, 2),
	Vector3.new(14, 30, 0),
	Vector3.new(-15, 24, -16),
	Vector3.new(-40, 42, -57),
	Vector3.new(-4, 104, -78),
}
local walk = {
	Vector3.new(36, 74, -21),
	Vector3.new(51, 53, -6),
	Vector3.new(40, 14, 5),
	Vector3.new(27, 21, 1),
	Vector3.new(10, 21, 0),
	Vector3.new(-9, 17, -7),
	Vector3.new(-24, 26, -34),
	Vector3.new(-3, 67, -53),
}
local function curve(keys: { Vector3 }, t: number): Vector3
	local at = (t % 1) * #keys
	local i = math.floor(at)
	local u = at - i
	local a, b, c, d =
		keys[(i - 1) % #keys + 1], keys[i + 1], keys[(i + 1) % #keys + 1], keys[(i + 2) % #keys + 1]
	return b + ((c - a) + ((2 * a - 5 * b + 4 * c - d) + (3 * (b - c) + d - a) * u) * u) * (u * 0.5)
end

function Pose.advance(phase: number?, age: number, cycles: number, dt: number): number
	if not phase then
		return (age * cycles) % 1
	end
	-- Render smoothly between network snapshots. Never restart the stride on
	-- a Walk/Sprint transition, a direction change or a stale server clock.
	return (phase + math.min(dt, 0.1) * cycles) % 1
end

-- Blend in one coordinate frame even when the controller turns under a steady aim.
function Pose.rebaseRoot(pose: CFrame, from: CFrame, to: CFrame): CFrame
	return to.Rotation:ToObjectSpace(from.Rotation) * pose
end

function Pose.body(s: Sample): { [string]: CFrame }
	local look = s.root:VectorToObjectSpace(s.aim)
	local yaw = if math.abs(look.X) + math.abs(look.Z) > 0.001 then math.atan2(-look.X, -look.Z) else 0
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local facing = rotate(0, yaw, 0)
	local basis = s.root * facing
	local vel = basis:VectorToObjectSpace(s.velocity)
	local planar = Vector3.new(vel.X, 0, vel.Z)
	local speed = planar.Magnitude
	local dir = if speed > 0.01 then planar.Unit else Vector3.zero
	local slide = s.state == "Slide"
	local wall = s.state == "WallRun"
	local sprint = s.state == "Sprint" or wall
	local stride = if s.cycles > 0 and not slide then math.min(speed / s.strideSpeed, 1) else 0
	local phase = s.phase or s.age * s.cycles
	local swing = math.sin(phase * 2 * math.pi) * stride
	local lateral = math.abs(dir.X)
	local strafe = if wall or slide then 0 else math.clamp((lateral - 0.55) / 0.43, 0, 1)
	local backward = dir.Z > 0
	-- Lead with the pelvis, counter-rotate the shoulders to retain the aim ray.
	local travel = math.atan2(-dir.X, -dir.Z)
	local turn = if wall or slide
		then travel
		else (
			(if backward then math.atan2(dir.X, dir.Z) else travel) * (1 - strafe) - dir.X * 0.22 * strafe
		) * stride
	if speed < 0.01 then
		turn = 0
	end
	local side = if wall then math.clamp(s.normal:Dot((basis * rotate(0, turn, 0)).RightVector), -1, 1) else 0
	local bank = -side * s.bank
	local lean = math.clamp(s.lean, -1, 1)
	local twist = swing * (if sprint then 0.24 else 0.13)
	local compression = math.cos(phase * 4 * math.pi)
	local height = stride * (-0.09 - 0.045 * compression)
	local roll = bank - 0.06 * swing + 0.07 * dir.X * strafe
	local tilt = if sprint then -0.33 elseif s.state == "Jetpack" then -0.23 else -0.08 * stride
	local hipPitch = 0
	local shift = 0.08 * swing + 0.14 * dir.X * strafe
	local trail = 0
	if slide then
		local hit = math.exp(-10 * s.age)
		height = -1.42 - 0.1 * hit
		hipPitch = 0.35
		tilt = 0.25 + 0.12 * hit
		roll = -0.17
		shift = 0.18
		trail = 0.18
	elseif wall then
		height = 0.28
		shift = side * 0.42
		tilt = -0.24
	else
		height -= s.drop
	end
	local joints: { [string]: CFrame } = {
		Root = facing * rotate(0, turn, 0) * CFrame.new(shift + lean * 0.35, height, trail) * rotate(
			0,
			0,
			roll
		) * rotate(hipPitch, 0, 0),
		Waist = rotate(0, -turn + twist, 0) * rotate(pitch * 0.52 + tilt, 0, -bank * 0.32 - lean * 0.38),
		Neck = rotate(pitch * 0.48 - tilt - hipPitch, -twist, lean * 0.18 - bank * 0.43),
	}
	for _, name in { "Left", "Right" } do
		local sign = if name == "Right" then 1 else -1
		local t = phase + (if sign < 0 then 0.5 else 0)
		local key = curve(if sprint then run else walk, if backward and not wall then 0.5 - t else t)
		local step = stride * (1 - 0.25 * lateral)
		local hip = rad(key.X) * step + 0.06 * (1 - step)
		local knee = rad(key.Y) * step + 0.12 * (1 - step)
		local ankle = rad(key.Z) * step - hip + knee
		local spread = sign * 0.05
		if slide then
			hip = if sign > 0 then 1.22 else 1.58
			knee = if sign > 0 then 0.17 else 2.36
			spread = if sign > 0 then 0.21 else -0.41
			ankle = if sign > 0 then -0.35 else 0.43
		elseif wall then
			spread = bank * 0.36 + sign * 0.06
			ankle += 0.2
		elseif s.state == "Mantle" then
			hip, knee, ankle = if sign > 0 then 1.45 else 0.45, 1.3, 0
		elseif s.state == "Jetpack" then
			hip, knee, ankle = 0.12 + sign * 0.27, 0.84 + sign * 0.27, -0.25
		elseif s.state == "WallJump" or s.state == "Airborne" then
			local lift = math.clamp(vel.Y / 50, -1, 1)
			hip, knee, ankle = 0.42 + sign * 0.36 + lift * 0.26, 0.78 + lift * 0.38, -0.13
		else
			-- Lead foot opens first; the trailing leg then gathers under the hips.
			local lead = sign * dir.X > 0
			local opening = 0.5 + 0.5 * math.sin(2 * math.pi * (phase - (if lead then 0 else 0.16)))
			local lift = math.max(0, math.cos(2 * math.pi * (phase - (if lead then 0.06 else 0.59))))
			local bend = 0.39 + 0.8 * lift
			local thigh = 0.5 * bend + (if lead then 0.15 else -0.12)
			knee += (bend - knee) * strafe
			hip += (thigh - hip) * strafe
			ankle += (bend - thigh - 0.18 * lift - ankle) * strafe
			spread += sign * strafe * stride * 0.39 * opening
		end
		joints[name .. "Hip"] = rotate(0, 0, spread) * rotate(hip, 0, 0)
		joints[name .. "Knee"] = rotate(-knee, 0, 0)
		joints[name .. "Ankle"] = rotate(ankle, 0, -spread * 0.55)
	end
	return joints
end

function Pose.hold(reload: number, draw: number, kick: number, ads: boolean): CFrame
	local tilt = math.sin(math.pi * math.clamp(reload, 0, 1))
	local lower = math.clamp(draw, 0, 1)
	local recoil = math.clamp(kick, 0, 1) ^ 2
	local sight = if ads then 1 - tilt else 0
	return CFrame.new(-0.18 * sight, 0.18 * sight - 0.22 * tilt - 0.35 * lower, 0.2 * tilt + 0.12 * recoil)
		* rotate(0.32 * tilt - 0.72 * lower + 0.13 * recoil, -0.28 * tilt, 0.72 * tilt)
end
return Pose
