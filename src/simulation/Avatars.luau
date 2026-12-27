--!strict
-- Use the same body joints for the server's rewind samples and every observer.
-- Never move the root part or write gameplay state. Arm IK belongs to the held gun.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Pose = require(Storage.Shared.AvatarPose)
local portalState = require(Storage.Shared.PortalState)
local tuning = require(Storage.Shared.Config.Avatar)
local cycles: { [string]: number } = tuning.cycles

type Rig = {
	root: BasePart,
	joints: { [string]: AnimationConstraint },
	previous: { [string]: CFrame },
	trips: number,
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
		joints = joints,
		previous = {},
		trips = trips,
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
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator and animator.EvaluationThrottled and RunService:IsClient() then
		return
	end
	local aim = humanoid:GetAttribute("CombatAim")
	local target = Pose.body({
		state = state,
		age = math.max(0, now - ((root:GetAttribute("MoveStateAt") :: number?) or now)),
		root = root.CFrame,
		velocity = root.AssemblyLinearVelocity,
		aim = if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 then aim.Unit else root.CFrame.LookVector,
		normal = (root:GetAttribute("MoveRunNormal") :: Vector3?) or Vector3.zero,
		lean = (humanoid:GetAttribute("CombatLean") :: number?) or 0,
		drop = (root:GetAttribute("MoveEyeDrop") :: number?) or 0,
		cycles = cycles[state] or 0,
		strideSpeed = tuning.strideSpeed,
		bank = tuning.wallBank,
	})
	-- Absolute poses avoid compounding offsets when the default animator is idle.
	local alpha = if trips ~= rig.trips then 1 else 1 - math.exp(-tuning.response * dt)
	rig.trips = trips
	for name, goal in target do
		local joint = rig.joints[name]
		if joint and joint.Parent and joint.IsKinematic then
			local previous = rig.previous[name]
			local pose = if previous then previous:Lerp(goal, alpha) else goal
			rig.previous[name] = pose
			joint.Transform = pose
		end
	end
end

return function()
	Players.PlayerRemoving:Connect(release)
	RunService.PreSimulation:Connect(function(dt)
		local clock = Storage:FindFirstChild("CombatClock")
		local stamp = clock and clock:GetAttribute("Time")
		local remoteTime = if type(stamp) == "number" then stamp else time()
		for _, player in Players:GetPlayers() do
			update(player, dt, if player == Players.LocalPlayer then time() else remoteTime)
		end
	end)
end
