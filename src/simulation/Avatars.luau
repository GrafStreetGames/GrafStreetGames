--!strict
-- Use the same body joints for the server's rewind samples and every observer.
-- Never move the root part or write gameplay state. Arm IK belongs to the held gun.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Pose = require(Storage.Shared.AvatarPose)
local movement = require(Storage.Shared.Config.MovementConfig)
local portalState = require(Storage.Shared.PortalState)
local tuning = require(Storage.Shared.Config.Avatar)
local cycles: { [string]: number } = tuning.cycles

type Rig = {
	root: BasePart,
	rotation: CFrame,
	joints: { [string]: AnimationConstraint },
	previous: { [string]: CFrame },
	trips: number,
	phase: number?,
	connection: RBXScriptConnection,
}
local rigs: { [Player]: Rig } = {}

local function release(player: Player)
	local rig = rigs[player]
	if rig then
		rig.connection:Disconnect()
		for name in rig.previous do
			local joint = rig.joints[name]
			if joint and joint.Parent then
				joint.Transform = CFrame.identity
			end
		end
		rigs[player] = nil
	end
end

local function bind(character: Model, root: BasePart, trips: number): Rig
	local joints: { [string]: AnimationConstraint } = {}
	local function add(child: Instance)
		if child:IsA("AnimationConstraint") then
			joints[child.Name] = child
		end
	end
	for _, child in character:GetDescendants() do
		add(child)
	end
	return {
		root = root,
		rotation = root.CFrame.Rotation,
		joints = joints,
		previous = {},
		trips = trips,
		phase = nil,
		connection = character.DescendantAdded:Connect(add),
	}
end

local function update(player: Player, dt: number, now: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not character:IsDescendantOf(workspace)
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or root:GetAttribute("CombatHealth") == 0
	then
		release(player)
		return
	end
	local state = root:GetAttribute("MoveState")
	if type(state) ~= "string" then
		release(player)
		return
	end
	local trips: number = (portalState(root):GetAttribute("PortalTrips") :: number?) or 0
	local rig = rigs[player]
	if not rig or rig.root ~= root then
		release(player)
		rig = bind(character, root, trips)
		rigs[player] = rig
	end
	-- Interpolated characters can report zero velocity even at full sprint.
	local velocity = root.AssemblyLinearVelocity
	local remote = RunService:IsClient() and player ~= Players.LocalPlayer
	if remote and (cycles[state] or state == "Slide") then
		local wall = state == "WallRun"
		local wish = humanoid:GetAttribute(if wall then "MoveRunDir" else "MoveGroundWishDir")
		local speed = if wall
			then movement.WallRunSpeed
			elseif state == "Sprint" then movement.SprintSpeed
			else movement.WalkSpeed
		if typeof(wish) == "Vector3" and wish.Magnitude > 0.01 then
			velocity = wish.Unit * speed
		elseif velocity.Magnitude < 1 then
			velocity = root.CFrame.LookVector * speed
		end
	end
	local aim = humanoid:GetAttribute("CombatAim")
	local age = math.max(0, now - ((root:GetAttribute("MoveStateAt") :: number?) or now))
	local rate = cycles[state] or 0
	rig.phase = Pose.advance(rig.phase, age, rate, dt)
	local target = Pose.body({
		state = state,
		age = age,
		phase = rig.phase,
		root = root.CFrame,
		velocity = velocity,
		aim = if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 then aim.Unit else root.CFrame.LookVector,
		normal = (root:GetAttribute("MoveRunNormal") :: Vector3?) or Vector3.zero,
		lean = (humanoid:GetAttribute("CombatLean") :: number?) or 0,
		drop = (root:GetAttribute("MoveEyeDrop") :: number?) or 0,
		cycles = rate,
		strideSpeed = tuning.strideSpeed,
		bank = tuning.wallBank,
	})
	-- Absolute poses avoid compounding offsets when the default animator is idle.
	local alpha = if trips ~= rig.trips then 1 else 1 - math.exp(-tuning.response * dt)
	local rotation = root.CFrame.Rotation
	rig.trips = trips
	for name, goal in target do
		local joint = rig.joints[name]
		if remote or (joint and joint.Parent and joint.IsKinematic) then
			local previous = rig.previous[name]
			if name == "Root" and previous then
				previous = Pose.rebaseRoot(previous, rig.rotation, rotation)
			end
			local pose = if previous then previous:Lerp(goal, alpha) else goal
			rig.previous[name] = pose
			if not remote then
				joint.Transform = pose
			end
		end
	end
	rig.rotation = rotation
end

local Avatars = {}

function Avatars.current(player: Player, root: BasePart, dt: number): ({ [string]: CFrame }?, CFrame?)
	if player ~= Players.LocalPlayer then
		local clock = Storage:FindFirstChild("CombatClock")
		local stamp = clock and clock:GetAttribute("Time")
		update(player, dt, if type(stamp) == "number" then stamp else time())
	end
	local rig = rigs[player]
	if rig and rig.root == root and rig.previous.Root then
		return rig.previous, rig.rotation
	end
	return nil, nil
end

function Avatars.start()
	Players.PlayerRemoving:Connect(release)
	RunService.PreSimulation:Connect(function(dt)
		if RunService:IsClient() then
			update(Players.LocalPlayer, dt, time())
		else
			for _, player in Players:GetPlayers() do
				update(player, dt, time())
			end
		end
	end)
end

return Avatars
