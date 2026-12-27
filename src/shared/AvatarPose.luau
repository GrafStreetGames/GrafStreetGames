--!strict
-- Sample from the same simulation timestamp on every machine. No integrated
-- stride counter to drift when a spectator joins or a character streams back.
local Pose = {}
local rotate = CFrame.Angles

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
}

function Pose.body(s: Sample): { [string]: CFrame }
	local look = s.root:VectorToObjectSpace(s.aim)
	local flat = Vector3.new(look.X, 0, look.Z)
	local yaw = if flat.Magnitude > 0.001 then math.atan2(-look.X, -look.Z) else 0
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local facing = rotate(0, yaw, 0)
	local basis = s.root * facing
	local velocity = basis:VectorToObjectSpace(s.velocity)
	local planar = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = planar.Magnitude
	local dir = if speed > 0.01 then planar.Unit else Vector3.zero
	local phase = s.age * s.cycles * 2 * math.pi
	local stride = if s.cycles > 0 then math.min(speed / s.strideSpeed, 1) else 0
	local swing = math.sin(phase) * stride
	local wall = if s.state == "WallRun" then math.sign(s.normal:Dot(basis.RightVector)) else 0
	local bank = wall * s.bank
	local lean = math.clamp(s.lean, -1, 1)
	local sprint = s.state == "Sprint"
	local tuck = if s.state == "Slide"
		then 0.45
		elseif sprint then -0.32
		elseif s.state == "Jetpack" then -0.2
		else 0
	local bob = 0.14 * stride * math.abs(math.sin(phase))
	local twist = swing * (if sprint then 0.24 else 0.13)
	local joints = {
		Root = facing * CFrame.new(lean * 0.35, bob - s.drop, 0) * rotate(0, 0, bank * 0.45),
		Waist = rotate(pitch * 0.52 + tuck, twist, bank * 0.55 - lean * 0.38),
		Neck = rotate(pitch * 0.48 - tuck * 0.7, -twist, lean * 0.18 - bank * 0.6),
	}
	for _, side in { "Left", "Right" } do
		local sign = if side == "Right" then 1 else -1
		local knee = stride * (0.14 + (if sprint then 1.48 else 1.05) * math.max(0, sign * math.cos(phase)))
		local hip = -dir.Z * swing * sign * (if sprint then 1.08 else 0.77) + knee * 0.45
		local spread = sign * (0.06 + math.max(0, dir.X * swing) * 0.38) + dir.X * swing * 0.09
		if s.state == "Slide" then
			hip, knee, spread = if sign > 0 then 1.36 else 1.15, if sign > 0 then 0.26 else 1.94, sign * 0.2
		elseif s.state == "Mantle" then
			hip, knee = if sign > 0 then 1.45 else 0.45, 1.3
		elseif s.state == "Jetpack" then
			hip, knee = 0.12 + sign * 0.18, 0.72 + sign * 0.22
		elseif s.state == "WallJump" or s.state == "Airborne" then
			local lift = math.clamp(velocity.Y / 50, -1, 1)
			hip, knee = 0.42 + sign * 0.36 + lift * 0.26, 0.78 + lift * 0.38
		elseif wall ~= 0 then
			spread -= bank
		end
		joints[side .. "Hip"] = rotate(hip, 0, spread)
		joints[side .. "Knee"] = rotate(-knee, 0, 0)
		joints[side .. "Ankle"] = rotate((knee - hip) * 0.45, 0, -spread * 0.35)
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
