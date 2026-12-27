--!strict
-- A non-physical R15 display rig. Server Authority interpolates the original
-- assembly and can ignore joint transforms written by an observing client.
local Players = game:GetService("Players")
local Avatars = require(game:GetService("ReplicatedStorage").Simulation.Avatars)

local RemoteBody = {}
type Link = { parent: BasePart, child: BasePart, from: CFrame, into: CFrame }
type Body = {
	model: Model,
	root: BasePart,
	links: { [string]: Link },
	hidden: { [BasePart]: number },
	dirty: boolean,
	connections: { RBXScriptConnection },
	gear: { Link },
}
local bodies: { [Player]: Body } = {}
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
Players.PlayerRemoving:Connect(release)

local function create(character: Model, root: BasePart): Body?
	local model = Instance.new("Model")
	model.Name = "VisibleAvatar"
	local body: Body =
		{ model = model, root = root, links = {}, hidden = {}, dirty = false, connections = {}, gear = {} }
	local parts: { [BasePart]: BasePart } = { [root] = root }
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
		if part:IsA("BasePart") and part ~= root and part.Archivable then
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
		if parent and child and child ~= root then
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
	for _, item in character:GetChildren() do
		if not item:IsA("Accessory") then
			continue
		end
		local handle = item:FindFirstChild("Handle")
		local weld = handle and handle:FindFirstChild("AccessoryWeld")
		if
			handle
			and handle:IsA("BasePart")
			and handle.Archivable
			and weld
			and weld:IsA("Weld")
			and weld.Part1
			and parts[weld.Part1 :: BasePart]
		then
			table.insert(body.gear, {
				parent = parts[weld.Part1 :: BasePart],
				child = copyPart(handle),
				from = weld.C1,
				into = weld.C0:Inverse(),
			})
		end
	end
	local human = Instance.new("Humanoid")
	human.EvaluateStateMachine = false
	human.RequiresNeck = false
	human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	human.Parent = model
	for part in body.hidden do
		part.LocalTransparencyModifier = 1
	end
	model.Parent = character
	local function changed(item: Instance)
		if
			item:IsA("Accessory")
			or item:IsA("CharacterAppearance")
			or item:IsA("BasePart")
			or item.Name == "AccessoryWeld"
		then
			body.dirty = true
		end
	end
	body.connections = { character.ChildAdded:Connect(changed), character.ChildRemoved:Connect(changed) }
	return body
end

function RemoteBody.update()
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer then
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
		local pose = Avatars.current(player, root)
		if not pose then
			release(player)
			continue
		end
		local body = bodies[player]
		if not body or body.root ~= root or body.dirty or not body.model.Parent then
			release(player)
			local created = create(character, root)
			if not created then
				continue
			end
			body = created
			bodies[player] = body
		end
		for _, name in chain do
			local link = body.links[name]
			link.child.CFrame = link.parent.CFrame * link.from * (pose[name] or CFrame.identity) * link.into
		end
		for _, link in body.gear do
			link.child.CFrame = link.parent.CFrame * link.from * link.into
		end
	end
end

-- Solve the two rigid segments from the actual shoulder and elbow sockets.
local function segment(link: Link, start: Vector3, finish: Vector3, axis: Vector3)
	local up = (start - finish).Unit
	local right = up:Cross(axis)
	if right.Magnitude < 0.001 then
		return
	end
	link.child.CFrame = CFrame.fromMatrix(start, right.Unit, up) * CFrame.new(link.into.Position)
end

function RemoteBody.reach(player: Player, side: string, target: Vector3, grip: CFrame)
	local body = bodies[player]
	if not body then
		return
	end
	local shoulder = body.links[side .. "Shoulder"]
	local elbow = body.links[side .. "Elbow"]
	local wrist = body.links[side .. "Wrist"]
	local start = (shoulder.parent.CFrame * shoulder.from).Position
	local a = (shoulder.into.Position + elbow.from.Position).Magnitude
	local b = (elbow.into.Position + wrist.from.Position).Magnitude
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
	segment(shoulder, start, joint, grip.LookVector)
	segment(elbow, joint, finish, grip.UpVector)
	wrist.child.CFrame = CFrame.new(finish) * grip.Rotation * CFrame.Angles(math.pi / 2, 0, 0) * wrist.into
end
return RemoteBody
