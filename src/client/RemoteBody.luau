--!strict
-- A non-physical R15 display rig. Server Authority interpolates the original
-- assembly and can ignore joint transforms written by an observing client.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Avatars = require(game:GetService("ReplicatedStorage").Simulation.Avatars)
local SoloView = require(script.Parent.SoloView)
local Shared = game:GetService("ReplicatedStorage").Shared
local RemoteMotion = require(Shared.RemoteMotion)
local Smoothing = require(Shared.Config.RemoteSmoothing)
local portalState = require(Shared.PortalState)

local RemoteBody = {}
type Link = { parent: BasePart, child: BasePart, from: CFrame, into: CFrame }
type Body = {
	parts: { [BasePart]: BasePart },
	model: Model,
	root: BasePart,
	links: { [string]: Link },
	hidden: { [BasePart]: number },
	dirty: boolean,
	connections: { RBXScriptConnection },
	gear: { Link },
}
local bodies: { [Player]: Body } = {}
type Drawn = { root: BasePart, motion: RemoteMotion.Track }
local tracks: { [Player]: Drawn } = {}
local clock: RemoteMotion.Clock = { time = nil }
local drawn = false -- whether anybody was drawn in the past this frame
local chain = {
	"Root",
	"Waist",
	"Neck",
	"RightHip",
	"RightKnee",
	"RightAnkle",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
}

local function release(player: Player)
	local body = bodies[player]
	if not body then
		return
	end
	for _, connection in body.connections do
		connection:Disconnect()
	end
	for part, alpha in body.hidden do
		if part.Parent then
			part.LocalTransparencyModifier = alpha
		end
	end
	body.model:Destroy()
	bodies[player] = nil
end
Players.PlayerRemoving:Connect(function(player: Player)
	release(player)
	tracks[player] = nil
end)

local function create(character: Model, root: BasePart, detached: boolean?): Body?
	local model = Instance.new("Model")
	model.Name = "VisibleAvatar"
	local parts: { [BasePart]: BasePart } = {}
	local body: Body = {
		parts = parts,
		model = model,
		root = root,
		links = {},
		hidden = {},
		dirty = false,
		connections = {},
		gear = {},
	}
	local function copyPart(part: BasePart)
		local copy = part:Clone()
		for _, child in copy:GetChildren() do
			if
				not (
					child:IsA("DataModelMesh")
					or child:IsA("Decal")
					or child:IsA("SurfaceAppearance")
					or child:IsA("WrapTarget")
					or child:IsA("WrapLayer")
					or child:IsA("Bone")
					or child:IsA("Attachment")
					or child:IsA("FaceControls")
				)
			then
				child:Destroy()
			end
		end
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanTouch = false
		copy.CanQuery = false
		copy.LocalTransparencyModifier = 0
		copy.Parent = model
		parts[part] = copy
		body.hidden[part] = part.LocalTransparencyModifier
		return copy
	end
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Archivable then
			copyPart(part)
		elseif part:IsA("CharacterAppearance") then
			part:Clone().Parent = model
		end
	end
	for _, joint in character:GetDescendants() do
		if not joint:IsA("AnimationConstraint") then
			continue
		end
		local a, b = joint.Attachment0, joint.Attachment1
		if not a or not b then
			continue
		end
		local parent, child = parts[a.Parent :: BasePart], parts[b.Parent :: BasePart]
		if parent and child and child ~= parts[root] then
			-- Keep a named R15 skeleton for the clothing deformer. Anchored
			-- parts still receive their final world poses from the FK pass.
			local motor = Instance.new("Motor6D")
			motor.Name = joint.Name
			motor.Part0, motor.Part1 = parent, child
			motor.C0, motor.C1 = a.CFrame, b.CFrame
			motor.Parent = child
			body.links[joint.Name] =
				{ parent = parent, child = child, from = a.CFrame, into = b.CFrame:Inverse() }
		end
	end
	for _, name in chain do
		if not body.links[name] then
			model:Destroy()
			return nil
		end
	end
	local function attach(item: Accessory, handle: BasePart, target: BasePart, c0: CFrame, c1: CFrame)
		local accessory = Instance.new("Accessory")
		accessory.Name = item.Name
		accessory.AccessoryType = item.AccessoryType
		local copy = copyPart(handle)
		copy.Parent = accessory
		local binding = Instance.new("Weld")
		binding.Name = "AccessoryWeld"
		binding.Part0, binding.Part1 = copy, target
		binding.C0, binding.C1 = c0, c1
		binding.Parent = copy
		accessory.Parent = model
		table.insert(body.gear, { parent = target, child = copy, from = c1, into = c0:Inverse() })
	end
	for _, item in character:GetChildren() do
		if not item:IsA("Accessory") then
			continue
		end
		local handle = item:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") or not handle.Archivable then
			continue
		end
		local rigid = handle:FindFirstChildOfClass("RigidConstraint")
		local a = rigid and rigid.Attachment0
		local b = rigid and rigid.Attachment1
		if a and b then
			if b.Parent == handle then
				a, b = b, a
			end
			local target = parts[b.Parent :: BasePart]
			if target and a.Parent == handle then
				attach(item, handle, target, a.CFrame, b.CFrame)
				continue
			end
		end
		local weld = handle:FindFirstChild("AccessoryWeld")
		if weld and weld:IsA("Weld") and weld.Part1 then
			local target = parts[weld.Part1 :: BasePart]
			if target then
				attach(item, handle, target, weld.C0, weld.C1)
			end
		end
	end
	local human = Instance.new("Humanoid")
	model.PrimaryPart = parts[root]
	human.RigType = Enum.HumanoidRigType.R15
	human.EvaluateStateMachine = false
	human.RequiresNeck = false
	human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	human.Parent = model
	if detached then
		return body
	end
	-- Portal views already clone the outer character and sample our poses.
	model.Archivable = false
	for part in body.hidden do
		part.LocalTransparencyModifier = 1
	end
	model.Parent = if character == Players.LocalPlayer.Character then workspace.CurrentCamera else character
	-- Entering Workspace makes the Humanoid enable torso collisions even
	-- with its state machine disabled. Never let the display rig push players.
	for _, copy in parts do
		copy.CanCollide = false
	end
	local function changed(item: Instance)
		if item:IsDescendantOf(model) then
			return
		end
		if
			item:IsA("Accessory")
			or item:IsA("CharacterAppearance")
			or (item:IsA("BasePart") and item.Parent == character)
			or item:FindFirstAncestorOfClass("Accessory") ~= nil
			or item:IsA("WrapTarget")
			or item:IsA("SurfaceAppearance")
		then
			body.dirty = true
		end
	end
	body.connections =
		{ character.DescendantAdded:Connect(changed), character.DescendantRemoving:Connect(changed) }
	return body
end

-- Solve the two rigid segments from the actual shoulder and elbow sockets.
local function segment(link: Link, nextLink: Link, start: Vector3, finish: Vector3, right: Vector3)
	-- The shoulder socket on a block rig is on the inside edge, not the center.
	-- Align the actual socket-to-socket vector with the solved upper/lower arm.
	local socket = link.into:Inverse().Position
	local localUp = (socket - nextLink.from.Position).Unit
	local localBack = -localUp:Cross(Vector3.xAxis)
	local up = (start - finish).Unit
	local back = right:Cross(up)
	if back.Magnitude < 0.001 or localBack.Magnitude < 0.001 then
		return
	end
	local bind = CFrame.fromMatrix(socket, localUp:Cross(localBack.Unit), localUp)
	link.child.CFrame = CFrame.fromMatrix(start, up:Cross(back.Unit), up) * bind:Inverse()
end

-- Bring the soles to the actual wall plane, without stretching either bone.
local function plant(body: Body, side: string, normal: Vector3, point: Vector3, along: Vector3)
	local hip = body.links[side .. "Hip"]
	local knee = body.links[side .. "Knee"]
	local ankle = body.links[side .. "Ankle"]
	local start = (hip.parent.CFrame * hip.from).Position
	local goal = (ankle.parent.CFrame * ankle.from).Position
	local clear = (goal - point):Dot(normal) - ankle.child.Size.Y * 0.5 + ankle.into.Position.Y
	if clear > 0.16 then
		return
	end
	local delta = goal - normal * clear - start
	local a = (knee.from.Position - hip.into:Inverse().Position).Magnitude
	local b = (ankle.from.Position - knee.into:Inverse().Position).Magnitude
	if delta.Magnitude < 0.01 or math.min(a, b) < 0.01 then
		return
	end
	local dir = delta.Unit
	local d = math.clamp(delta.Magnitude, math.abs(a - b) + 0.001, a + b - 0.001)
	local projection = (a * a - b * b + d * d) / (2 * d)
	local pole = along - dir * along:Dot(dir)
	if pole.Magnitude < 0.01 then
		return
	end
	local joint = start
		+ dir * projection
		+ pole.Unit * math.sqrt(math.max(0, a * a - projection * projection))
	local finish = start + dir * d
	local right = along:Cross(normal)
	segment(hip, knee, start, joint, right)
	segment(knee, ankle, joint, finish, right)
	ankle.child.CFrame = CFrame.lookAlong(finish, along, normal) * ankle.into
end

local function skid(foot: BasePart): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position = Vector3.new(0, -foot.Size.Y * 0.45, foot.Size.Z * 0.34)
	b.Position = a.Position + Vector3.new(0, 0.12, 0)
	a.Parent, b.Parent = foot, foot
	local trail = Instance.new("Trail")
	trail.Name = "HeelSkid"
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 202, 117), Color3.fromRGB(251, 89, 32))
	trail.LightEmission = 0.85
	trail.Transparency = NumberSequence.new(0.14, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.115
	trail.MinLength = 0.09
	trail.MaxLength = 5
	trail.Parent = foot
	return trail
end

local function contact(body: Body, character: Model, root: BasePart, at: Vector3)
	local mode = root:GetAttribute("MoveState")
	local foot = body.links.RightAnkle.child
	local trail = foot:FindFirstChild("HeelSkid") :: Trail?
	if mode == "Slide" then
		local mark = trail or skid(foot)
		if not mark.Enabled then
			mark:Clear()
		end
		mark.Enabled = true
	elseif trail then
		trail.Enabled = false
	end
	if mode ~= "WallRun" then
		return
	end
	local normal = root:GetAttribute("MoveRunNormal")
	if typeof(normal) ~= "Vector3" or normal.Magnitude < 0.9 then
		return
	end
	local params = RaycastParams.new()
	params.ExcludeInstances = { character }
	params.RespectCanCollide = true
	local wall = workspace:Raycast(at, -normal * 3.5, params)
	if not wall or wall.Normal:Dot(normal) < 0.95 then
		return
	end
	local tangent = normal:Cross(Vector3.yAxis)
	if tangent.Magnitude < 0.01 then
		return
	end
	local forward = if tangent:Dot(body.links.Root.child.CFrame.LookVector) > 0
		then tangent.Unit
		else -tangent.Unit
	plant(body, "Left", normal, wall.Position, forward)
	plant(body, "Right", normal, wall.Position, forward)
end

local function animate(
	body: Body,
	character: Model,
	root: BasePart,
	pose: { [string]: CFrame },
	rotation: CFrame,
	at: Vector3
)
	body.links.Root.parent.CFrame = CFrame.new(at) * rotation
	for _, name in chain do
		local link = body.links[name]
		link.child.CFrame = link.parent.CFrame * link.from * (pose[name] or CFrame.identity) * link.into
	end
	contact(body, character, root, at)
	for _, link in body.gear do
		link.child.CFrame = link.parent.CFrame * link.from * link.into
	end
end

local function reach(body: Body, side: string, target: Vector3, grip: CFrame)
	local shoulder = body.links[side .. "Shoulder"]
	local elbow = body.links[side .. "Elbow"]
	local wrist = body.links[side .. "Wrist"]
	local start = (shoulder.parent.CFrame * shoulder.from).Position
	local a = (elbow.from.Position - shoulder.into:Inverse().Position).Magnitude
	local b = (wrist.from.Position - elbow.into:Inverse().Position).Magnitude
	local goal = target + grip.UpVector * 0.12
	local delta = goal - start
	if delta.Magnitude < 0.001 or math.min(a, b) < 0.01 then
		return
	end
	local dir = delta.Unit
	local d = math.clamp(delta.Magnitude, math.abs(a - b) + 0.001, a + b - 0.001)
	local along = (a * a - b * b + d * d) / (2 * d)
	local pole = grip.RightVector * (if side == "Right" then 0.65 else -0.65) - grip.UpVector
	local bend = pole - dir * pole:Dot(dir)
	if bend.Magnitude < 0.001 then
		return
	end
	local joint = start + dir * along + bend.Unit * math.sqrt(math.max(0, a * a - along * along))
	local finish = start + dir * d
	segment(shoulder, elbow, start, joint, grip.RightVector)
	segment(elbow, wrist, joint, finish, grip.RightVector)
	wrist.child.CFrame = CFrame.new(finish) * grip.Rotation * CFrame.Angles(math.pi / 2, 0, 0) * wrist.into
end

local Storage = game:GetService("ReplicatedStorage")
local Combat = require(Storage.Shared.Config.Combat)
local holdPose = require(script.Parent.Combat.HoldPose)
local weaponAttribute = require(script.Parent.Combat.WeaponAttributes)

local function portalWeapon(view: Model, body: Body, preview: boolean)
	local root = body.root
	local weapon = Combat.Weapons[weaponAttribute(root, "CombatWeapon") or 0]
	local old = view:FindFirstChild("PortalWeapon")
	if old and (not weapon or old:GetAttribute("Weapon") ~= weapon.name) then
		old:Destroy()
		old = nil
	end
	if not weapon then
		return
	end
	local gun: Model
	if old and old:IsA("Model") then
		gun = old
	else
		local template = Storage.Assets.weapons:FindFirstChild(weapon.name .. "_Field")
		if not template or not template:IsA("Model") then
			return
		end
		local clone = template:Clone()
		clone.Name = "PortalWeapon"
		clone:SetAttribute("Weapon", weapon.name)
		clone.Parent = view
		gun = clone
	end
	local camera = workspace.CurrentCamera
	local held = preview and camera and camera:FindFirstChild("HeldWeapon")
	if held and held:IsA("Model") then
		gun:PivotTo(held:GetPivot())
		return
	end
	local aim = weaponAttribute(root, "CombatAim")
	local facing = if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 then aim else root.CFrame.LookVector
	local frame = CFrame.lookAlong(body.links.Waist.child.Position, facing)
	local hold, free = holdPose(root, weapon)
	gun:PivotTo(frame * CFrame.new(Combat.Effects.hold.grip) * hold)
	local grip = gun.PrimaryPart
	if not grip then
		return
	end
	reach(body, "Right", grip.Position, frame)
	local support = grip:FindFirstChild("Support")
	local normal = root:GetAttribute("MoveRunNormal")
	local mode = root:GetAttribute("MoveState")
	if free and mode == "Slide" then
		reach(body, "Left", frame:PointToWorldSpace(Vector3.new(-1.25, -1.68, 0.52)), frame)
	elseif
		free
		and mode == "WallRun"
		and typeof(normal) == "Vector3"
		and normal:Dot(frame.RightVector) > 0.5
	then
		reach(body, "Left", frame.Position - normal * 2.2 + frame.LookVector * 0.85, frame)
	elseif support and support:IsA("Attachment") then
		reach(body, "Left", support.WorldPosition, frame)
	end
end

-- A first-person player has no world display rig. Keep one off-scene
-- for visible portal views, without changing the real character's visibility.
function RemoteBody.portalSource(player: Player, character: Model)
	local localRig: Body? = nil
	local function sample(view: Model): { [BasePart]: BasePart }?
		local displayed = bodies[player]
		if displayed and displayed.root.Parent == character then
			if player == Players.LocalPlayer then
				portalWeapon(view, displayed, true)
			end
			return displayed.parts
		end
		if player ~= Players.LocalPlayer then
			return nil
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or root:GetAttribute("CombatHealth") == 0 then
			return nil
		end
		local pose, rotation = Avatars.current(player, root, 0)
		if not pose or not rotation then
			return nil
		end
		local rig = localRig or create(character, root, true)
		if not rig then
			return nil
		end
		localRig = rig
		animate(rig, character, root, pose, rotation, root.Position)
		portalWeapon(view, rig, false)
		return rig.parts
	end
	return sample, function()
		if localRig then
			localRig.model:Destroy()
		end
		localRig = nil
	end
end

-- Where to draw another player this frame: between the positions that arrived, at the playback clock's moment.
local function place(player: Player, root: BasePart, now: number?): Vector3
	local stamp = root:GetAttribute("StateTime")
	-- A predicted body (a lift car shared with mine) already moves every frame, in the present.
	if
		not now
		or type(stamp) ~= "number"
		or player == Players.LocalPlayer
		or RunService:GetPredictionStatus(root) ~= Enum.PredictionStatus.None
	then
		tracks[player] = nil
		return root.Position
	end
	local track = tracks[player]
	if not track or track.root ~= root then
		track = { root = root, motion = RemoteMotion.track() }
		tracks[player] = track
	end
	local trips = portalState(root):GetAttribute("PortalTrips")
	RemoteMotion.push(track.motion, stamp, root.Position, trips, Smoothing)
	local position = RemoteMotion.sample(track.motion, now) or root.Position
	drawn = true
	-- A lift car is drawn from the newest state: keep its riders' height on its floor.
	local character = root.Parent
	if character and character:GetAttribute("InLiftCar") then
		return Vector3.new(position.X, root.Position.Y, position.Z)
	end
	return position
end

-- The server time others are drawn at, or nil while nobody is smoothed. A shot reports it as what was seen.
function RemoteBody.viewTime(): number?
	return if drawn then clock.time else nil
end

function RemoteBody.update(dt: number)
	local newest: number? = nil
	for _, player in Players:GetPlayers() do
		local character = player ~= Players.LocalPlayer and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local stamp = root and root:GetAttribute("StateTime")
		if type(stamp) == "number" and (not newest or stamp > newest) then
			newest = stamp
		end
	end
	local now: number? = nil
	if Smoothing.Enabled and newest then
		now = RemoteMotion.advance(clock, newest, dt, Smoothing)
	end
	drawn = false
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer and not SoloView.active() then
			release(player)
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not character
			or not root
			or not root:IsA("BasePart")
			or not root:IsDescendantOf(workspace)
			or root:GetAttribute("CombatHealth") == 0
		then
			release(player)
			continue
		end
		local pose, rotation = Avatars.current(player, root, dt)
		if not pose or not rotation then
			release(player)
			continue
		end
		local body = bodies[player]
		if
			not body
			or body.root ~= root
			or body.dirty
			or not body.model.Parent
			or (player == Players.LocalPlayer and body.model.Parent ~= workspace.CurrentCamera)
		then
			release(player)
			local created = create(character, root)
			if not created then
				continue
			end
			body = created
			bodies[player] = body
		end
		-- Physics may have turned the root since the pose was sampled.
		animate(body, character, root, pose, rotation, place(player, root, now))
	end
end

function RemoteBody.reach(player: Player, side: string, target: Vector3, grip: CFrame)
	local body = bodies[player]
	if body then
		reach(body, side, target, grip)
	end
end
return RemoteBody
