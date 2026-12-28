--!strict
-- Animate the actual hit parts, so the server, live view and portal agree.
local Storage = game:GetService("ReplicatedStorage")
local Combat = require(Storage.Shared.Config.Combat)
local Pose = require(Storage.Shared.AvatarPose)

local function segment(part: BasePart, a: Vector3, b: Vector3, right: Vector3)
	local up = (a - b).Unit
	local back = right:Cross(up).Unit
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
	local function update(frame: CFrame, velocity: Vector3, aim: Vector3, dt: number, recoil: number)
		local speed = velocity.Magnitude
		local rate = math.clamp(speed / 12, 0, 2.35)
		phase = Pose.advance(phase, 0, rate, dt)
		local pose = Pose.body({
			root = frame,
			velocity = velocity,
			aim = aim,
			age = 0,
			phase = phase,
			cycles = rate,
			state = if speed > 16 then "Sprint" else "Walk",
			lean = 0,
			drop = 0,
			normal = Vector3.zero,
			bank = 0,
			strideSpeed = 18,
		})
		parts.HumanoidRootPart.CFrame = frame
		local pelvis = frame * pose.Root
		local chest = pelvis * CFrame.new(0, -0.2, 0) * pose.Waist * CFrame.new(0, 0.61, 0)
		parts.LowerTorso.CFrame = pelvis * CFrame.new(0, -0.45, 0)
		parts.UpperTorso.CFrame = chest
		parts.Head.CFrame = chest * CFrame.new(0, 0.61, 0) * pose.Neck * CFrame.new(0, 0.53, 0)
		local gunFrame = CFrame.lookAlong(chest.Position, aim)
			* CFrame.new(Combat.Effects.hold.grip)
			* Pose.hold(0, 0, recoil, false)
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
				hand = handle.WorldPosition
			end
			local line = hand - shoulder
			local pole = frame.RightVector * (sign * 0.65) - Vector3.yAxis
			local bend = (pole - line.Unit * pole:Dot(line.Unit)).Unit
			local elbow = shoulder
				+ line * 0.52
				+ bend * math.sqrt(math.max(0.01, 0.87 ^ 2 - line.Magnitude ^ 2 * 0.25))
			segment(parts[side .. "UpperArm"], shoulder, elbow, frame.RightVector)
			segment(parts[side .. "LowerArm"], elbow, hand, frame.RightVector)
			parts[side .. "Hand"].CFrame = CFrame.new(hand) * gunFrame.Rotation
		end
		for _, item in trim do
			item.part.CFrame = item.parent.CFrame * item.offset
		end
	end
	return update, muzzle
end
