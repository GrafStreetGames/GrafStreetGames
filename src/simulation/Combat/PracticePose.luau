--!strict
-- Animate the actual hit parts, so the server, live view and portal agree.
local Storage = game:GetService("ReplicatedStorage")
local Combat = require(Storage.Shared.Config.Combat)
local Pose = require(Storage.Shared.AvatarPose)

local config = require(Storage.Shared.Config.Avatar)
local UP = Vector3.yAxis
local function joint(start: Vector3, goal: Vector3, pole: Vector3, a: number, b: number)
	local line = goal - start
	local dir = if line.Magnitude > 0.001 then line.Unit else -UP
	local d = math.clamp(line.Magnitude, math.abs(a - b) + 0.001, a + b - 0.001)
	local along = (a * a - b * b + d * d) / (2 * d)
	local bend = pole - dir * dir:Dot(pole)
	if bend.Magnitude < 0.001 then
		bend = dir:Cross(if math.abs(dir.Y) < 0.9 then UP else Vector3.xAxis)
	end
	return start + dir * along + bend.Unit * math.sqrt(math.max(0, a * a - along * along)), start + dir * d
end

local function bone(a: Vector3, b: Vector3, right: Vector3)
	local up = (a - b).Unit
	local back = right:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back)
end
local function segment(part: BasePart, a: Vector3, b: Vector3, right: Vector3)
	local up = (a - b).Unit
	local axis = right:Cross(up)
	local back = if axis.Magnitude > 0.001 then axis.Unit else UP:Cross(up).Unit
	part.CFrame = CFrame.fromMatrix((a + b) * 0.5, up:Cross(back), up, back)
end

return function(model: Model)
	local parts: { [string]: BasePart } = {}
	local trim: { { part: BasePart, parent: BasePart, offset: CFrame } } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			parts[part.Name] = part
			local name = part:GetAttribute("Follow")
			if typeof(name) == "string" then
				local parent = model:FindFirstChild(name) :: BasePart
				table.insert(
					trim,
					{ part = part, parent = parent, offset = parent.CFrame:ToObjectSpace(part.CFrame) }
				)
			end
		end
	end
	local gun = (Storage.Assets.weapons:FindFirstChild("Relay_Field") :: Model):Clone()
	for _, part in gun:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
	local grip = gun.PrimaryPart :: BasePart
	local muzzle = grip:FindFirstChild("Muzzle") :: Attachment
	local support = grip:FindFirstChild("Support") :: Attachment?
	gun.Name = "HeldWeapon"
	gun.Parent = model
	local phase = 0
	local previous: { [string]: CFrame } = {}
	local ads = 0
	local function update(
		frame: CFrame,
		velocity: Vector3,
		aim: Vector3,
		dt: number,
		recoil: number,
		mode: string,
		age: number,
		normal: Vector3,
		aiming: boolean,
		renderPhase: number?
	)
		local horizontal = velocity * Vector3.new(1, 0, 1)
		local speed = horizontal.Magnitude
		local rate = if mode == "WallRun"
			then config.cycles.WallRun
			else math.min(speed / 6.8, config.cycles.Sprint)
		local grounded = mode == "Idle" or mode == "Walk" or mode == "Sprint"
		local alpha = if dt == 0 then 1 else 1 - math.exp(-dt * 21)
		ads += ((if aiming then 1 else 0) - ads) * alpha
		phase = renderPhase or Pose.advance(phase, 0, rate, dt)
		local pose = Pose.body({
			root = frame,
			velocity = velocity,
			aim = aim,
			age = age,
			phase = phase,
			cycles = rate,
			state = mode,
			lean = 0,
			drop = 0,
			normal = normal,
			bank = config.wallBank,
			strideSpeed = config.strideSpeed,
		})
		-- The wide block legs need a narrower stance than the player strafe curve.
		if grounded then
			local amount = math.min(speed / 13, 1)
			local stride = math.sin(phase * 2 * math.pi)
			local sideSpeed = horizontal:Dot(frame.RightVector)
			local yaw = -math.clamp(sideSpeed / 20, -1, 1) * 0.38
			pose.Root = CFrame.new(
				0.045 * stride * amount,
				-0.055 - amount * (0.125 + 0.045 * stride * stride),
				0
			) * CFrame.Angles(0, yaw, 0)
			pose.Waist = CFrame.Angles(0, -yaw, 0)
				* CFrame.Angles(-0.09 * amount + math.asin(math.clamp(aim.Y, -1, 1)) * 0.52, 0, 0)
			for _, side in { "Left", "Right" } do
				local sign = if side == "Left" then -1 else 1
				local offset = sign * stride * amount
				local lift = math.max(0, sign * math.cos(phase * math.pi * 2)) * amount
				local drift = horizontal / (math.max(rate, 0.01) * math.pi * 2)
				local travel = frame:VectorToObjectSpace(drift)
				local hip = pose.Root:PointToWorldSpace(Vector3.new(0.5 * sign, -0.7, 0))
				-- Stagger the opening and gathering steps to avoid a mirrored split.
				local follow = if sideSpeed * sign > 0 then 0 else 0.9
				local out = math.clamp(
					math.abs(travel.X)
						* amount
						* (0.18 + 0.36 * math.sin(phase * math.pi * 2 - follow) * math.sign(sideSpeed)),
					-0.05,
					0.5
				)
				local ankle = Vector3.new(
					(0.55 + out) * sign,
					-2.64 + 0.47 * lift,
					math.clamp(travel.Z * offset, -1, 1)
				)
				local knee, foot = joint(hip, ankle, pose.Root.LookVector, 0.98, 0.96)
				local thigh = bone(hip, knee, pose.Root.RightVector)
				local shin = bone(knee, foot, pose.Root.RightVector)
				pose[side .. "Hip"] = pose.Root.Rotation:ToObjectSpace(thigh)
				pose[side .. "Knee"] = thigh:ToObjectSpace(shin)
				pose[side .. "Ankle"] = shin:ToObjectSpace(CFrame.Angles(-0.2 * lift, yaw * 0.7, 0))
			end
		end
		for name, value in pose do
			pose[name] = (previous[name] or value):Lerp(value, alpha)
		end
		previous = pose
		parts.HumanoidRootPart.CFrame = frame
		local pelvis = frame * pose.Root
		if grounded or mode == "Slide" then
			local bottom = math.huge
			for _, side in { "Left", "Right" } do
				local sign = if side == "Left" then -1 else 1
				local foot = pelvis
					* CFrame.new(0.5 * sign, -0.7, 0)
					* pose[side .. "Hip"]
					* CFrame.new(0, -0.98, 0)
					* pose[side .. "Knee"]
					* CFrame.new(0, -0.96, 0)
					* pose[side .. "Ankle"]
					* CFrame.new(0, -0.18, -0.1)
				local depth = 0.18 * math.abs(foot.UpVector.Y)
					+ 0.63 * math.abs(foot.LookVector.Y)
					+ 0.5 * math.abs(foot.RightVector.Y)
				bottom = math.min(bottom, foot.Y - depth)
			end
			pelvis += UP * math.clamp(frame.Y - 3 - bottom, -0.14, 0.26)
		end
		local chest = pelvis * CFrame.new(0, -0.2, 0) * pose.Waist * CFrame.new(0, 0.61, 0)
		parts.LowerTorso.CFrame = pelvis * CFrame.new(0, -0.45, 0)
		parts.UpperTorso.CFrame = chest
		parts.Head.CFrame = chest * CFrame.new(0, 0.61, 0) * pose.Neck * CFrame.new(0, 0.53, 0)
		local gunFrame = CFrame.lookAlong(chest.Position, aim)
			* CFrame.new(Combat.Effects.hold.grip + Vector3.new(-0.15, 0.08, 0.29))
			* Pose.hold(0, 0, recoil, false):Lerp(Pose.hold(0, 0, recoil, true), ads)
		gun:PivotTo(gunFrame)
		for _, side in { "Left", "Right" } do
			local sign = if side == "Left" then -1 else 1
			local hip = pelvis * CFrame.new(0.5 * sign, -0.7, 0) * pose[side .. "Hip"]
			local knee = hip * CFrame.new(0, -0.98, 0) * pose[side .. "Knee"]
			parts[side .. "UpperLeg"].CFrame = hip * CFrame.new(0, -0.49, 0)
			parts[side .. "LowerLeg"].CFrame = knee * CFrame.new(0, -0.48, 0)
			parts[side .. "Foot"].CFrame = knee
				* CFrame.new(0, -0.96, 0)
				* pose[side .. "Ankle"]
				* CFrame.new(0, -0.18, -0.1)
			local shoulder = chest:PointToWorldSpace(Vector3.new(1.32 * sign, 0.32, 0))
			local hand = grip.Position
			local handle = support
			if handle and side == "Left" then
				-- Grip the rear of the handguard on this shorter block rig.
				hand = handle.WorldPosition - gunFrame.LookVector * 0.32
			end
			local pole = frame.RightVector * (sign * 0.65) - UP
			local elbow, wrist = joint(shoulder, hand - gunFrame.UpVector * 0.14, pole, 0.88, 0.8)
			segment(parts[side .. "UpperArm"], shoulder, elbow, frame.RightVector)
			segment(parts[side .. "LowerArm"], elbow, wrist, frame.RightVector)
			parts[side .. "Hand"].CFrame = CFrame.new(wrist + gunFrame.UpVector * 0.14) * gunFrame.Rotation
		end
		for _, item in trim do
			item.part.CFrame = item.parent.CFrame * item.offset
		end
		return phase
	end
	return update, muzzle
end
