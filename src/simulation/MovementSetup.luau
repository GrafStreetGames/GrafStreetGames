--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local config = require(ReplicatedStorage.Shared.Config.MovementConfig)

local INPUT_CONTEXT_NAME = "MovementInput"
local CONTROLLER_NAME = "ControllerManager"
local GROUND_CONTROLLER_NAME = "GroundController"
local AIR_CONTROLLER_NAME = "AirController"
local GROUND_SENSOR_NAME = "GroundSensor"
local ATTACHMENT_NAME = "MovementAttachment"
local FORCE_NAME = "MovementForce"

local DEFAULT_HIP_HEIGHT = 2

local MovementSetup = {}
local started = false

local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local characterConnections: { [Model]: { RBXScriptConnection } } = {}
local clientConnections: { RBXScriptConnection } = {}

local function isFiniteNumber(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

local function isFiniteVector3(vector: Vector3): boolean
	return isFiniteNumber(vector.X) and isFiniteNumber(vector.Y) and isFiniteNumber(vector.Z)
end

local function getHipHeight(humanoid: Humanoid): number
	if humanoid.HipHeight > 0 and isFiniteNumber(humanoid.HipHeight) then
		return humanoid.HipHeight
	end
	return DEFAULT_HIP_HEIGHT
end

local function disconnectList(list: { RBXScriptConnection }?)
	if not list then
		return
	end
	for _, connection in list do
		connection:Disconnect()
	end
end

local function getOrCreateInputAction(
	context: InputContext,
	name: string,
	actionType: Enum.InputActionType
): InputAction
	local existing = context:FindFirstChild(name)
	if existing and existing:IsA("InputAction") then
		existing.Type = actionType
		existing.Enabled = true
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = actionType
	action.Enabled = true
	action.Parent = context
	return action
end

local function ensureDirection2DBinding(
	action: InputAction,
	name: string,
	up: Enum.KeyCode,
	down: Enum.KeyCode,
	left: Enum.KeyCode,
	right: Enum.KeyCode
)
	local existing = action:FindFirstChild(name)
	local binding: InputBinding
	if existing and existing:IsA("InputBinding") then
		binding = existing
	else
		if existing then
			existing:Destroy()
		end
		binding = Instance.new("InputBinding")
		binding.Name = name
		binding.Parent = action
	end
	binding.Up = up
	binding.Down = down
	binding.Left = left
	binding.Right = right
end

local function ensureKeyBinding(action: InputAction, name: string, keyCode: Enum.KeyCode)
	local existing = action:FindFirstChild(name)
	local binding: InputBinding
	if existing and existing:IsA("InputBinding") then
		binding = existing
	else
		if existing then
			existing:Destroy()
		end
		binding = Instance.new("InputBinding")
		binding.Name = name
		binding.Parent = action
	end
	binding.KeyCode = keyCode
end

local function setupInputContext(player: Player): InputContext
	local existing = player:FindFirstChild(INPUT_CONTEXT_NAME)
	local context: InputContext
	if existing and existing:IsA("InputContext") then
		context = existing
	else
		if existing then
			existing:Destroy()
		end
		-- Server Authority requires InputContext to be a descendant of Player so client inputs replicate.
		local created = Instance.new("InputContext")
		created.Name = INPUT_CONTEXT_NAME
		created.Enabled = true
		created.Priority = 1000
		created.Sink = false
		created.Parent = player
		context = created
	end

	local moveAction = getOrCreateInputAction(context, "Move", Enum.InputActionType.Direction2D)
	ensureDirection2DBinding(
		moveAction,
		"Keyboard",
		Enum.KeyCode.W,
		Enum.KeyCode.S,
		Enum.KeyCode.A,
		Enum.KeyCode.D
	)
	ensureKeyBinding(moveAction, "Gamepad", Enum.KeyCode.Thumbstick1)

	local wish = getOrCreateInputAction(context, "Wish", Enum.InputActionType.Direction3D)
	local existingWishBinding = wish:FindFirstChild("CameraRelative")
	local binding: InputBinding
	if existingWishBinding and existingWishBinding:IsA("InputBinding") then
		binding = existingWishBinding
	else
		if existingWishBinding then
			existingWishBinding:Destroy()
		end
		binding = Instance.new("InputBinding")
		binding.Name = "CameraRelative"
		binding.Parent = wish
	end
	binding.Type = Enum.InputBindingType.Scriptable

	local sprintAction = getOrCreateInputAction(context, "Sprint", Enum.InputActionType.Bool)
	ensureKeyBinding(sprintAction, "Keyboard", Enum.KeyCode.LeftShift)
	ensureKeyBinding(sprintAction, "Gamepad", Enum.KeyCode.ButtonL3)

	local jumpAction = getOrCreateInputAction(context, "Jump", Enum.InputActionType.Bool)
	ensureKeyBinding(jumpAction, "Keyboard", Enum.KeyCode.Space)
	ensureKeyBinding(jumpAction, "Gamepad", Enum.KeyCode.ButtonA)

	local slideAction = getOrCreateInputAction(context, "Slide", Enum.InputActionType.Bool)
	ensureKeyBinding(slideAction, "Keyboard", Enum.KeyCode.LeftControl)
	ensureKeyBinding(slideAction, "RightControl", Enum.KeyCode.RightControl)
	ensureKeyBinding(slideAction, "Gamepad", Enum.KeyCode.ButtonB)

	return context
end

local function clearInputContext(player: Player)
	local existing = player:FindFirstChild(INPUT_CONTEXT_NAME)
	if existing then
		existing:Destroy()
	end
end

local function initializeRootAttributes(root: BasePart)
	root:SetAttribute("MoveState", "Airborne")
	root:SetAttribute("MoveStateAt", time())
	root:SetAttribute("MovePrevButtons", 0)
	root:SetAttribute("MoveWasGrounded", false)
	root:SetAttribute("MoveJumpAvailable", false)
	root:SetAttribute("MoveCoyoteUntil", -1)
	root:SetAttribute("MoveBufferUntil", -1)
	root:SetAttribute("MoveSlideReadyAt", 0)
	root:SetAttribute("MoveEyeDrop", 0)
	root:SetAttribute("MoveFuel", config.FuelCapacity)
	root:SetAttribute("MoveJetReadyAt", 0)
	root:SetAttribute("MoveJetArmed", false)
	root:SetAttribute("MoveWallCount", 0)
	root:SetAttribute("MoveWallReadyAt", 0)
	root:SetAttribute("MoveLastWallNormal", Vector3.zero)
	root:SetAttribute("MoveRunNormal", Vector3.zero)
	root:SetAttribute("MoveRunUntil", -1)
	root:SetAttribute("MoveWallSeenUntil", -1)
	root:SetAttribute("MoveMantleTarget", Vector3.zero)
	root:SetAttribute("MoveMantleReadyAt", 0)
	root:SetAttribute("MoveInputLatched", false)
end

local function smooth(part: BasePart, root: BasePart)
	-- Keep the controller's centre of mass on its axis. Animated limbs
	-- otherwise move the root sideways even with zero lateral velocity.
	part.Massless = part ~= root
	local now = part.CurrentPhysicalProperties
	part.CustomPhysicalProperties =
		PhysicalProperties.new(now.Density, 0, now.Elasticity, 100, now.ElasticityWeight)
end

local function setupCharacterActuators(character: Model, root: BasePart, humanoid: Humanoid)
	local hipHeight = getHipHeight(humanoid)
	local rootToSole = hipHeight + root.Size.Y * 0.5

	-- Disable competing stock movement writers before handing control to ControllerManager.
	humanoid.EvaluateStateMachine = false
	humanoid.AutoRotate = false

	-- Reuse an existing CCL ControllerManager if present; otherwise create the direct fallback.
	local existingManager = character:FindFirstChildOfClass("ControllerManager")
	local manager: ControllerManager
	if existingManager then
		manager = existingManager
	else
		local created = Instance.new("ControllerManager")
		created.Name = CONTROLLER_NAME
		created.Parent = character
		manager = created
	end

	manager.RootPart = root
	manager.BaseMoveSpeed = config.WalkSpeed
	manager.MovingDirection = Vector3.zero
	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if flatLook.Magnitude > 1e-4 and isFiniteVector3(flatLook) then
		manager.FacingDirection = flatLook.Unit
	else
		manager.FacingDirection = Vector3.new(0, 0, -1)
	end

	local existingGroundController = manager:FindFirstChildOfClass("GroundController")
	local groundController: GroundController
	if existingGroundController then
		groundController = existingGroundController
	else
		local created = Instance.new("GroundController")
		created.Name = GROUND_CONTROLLER_NAME
		created.Parent = manager
		groundController = created
	end
	groundController.GroundOffset = hipHeight
	groundController.MoveSpeedFactor = 1
	groundController.AccelerationTime = config.WalkSpeed / config.GroundAccel
	groundController.DecelerationTime = config.WalkSpeed / config.GroundDecel
	groundController.BalanceRigidityEnabled = true

	local existingAirController = manager:FindFirstChildOfClass("AirController")
	local airController: AirController
	if existingAirController then
		airController = existingAirController
	else
		local created = Instance.new("AirController")
		created.Name = AIR_CONTROLLER_NAME
		created.Parent = manager
		airController = created
	end
	airController.MoveMaxForce = 0
	airController.MoveSpeedFactor = 0
	airController.MaintainLinearMomentum = true
	airController.BalanceRigidityEnabled = true

	local existingSensor = manager.GroundSensor
	local groundSensor: ControllerPartSensor
	if existingSensor and existingSensor:IsA("ControllerPartSensor") then
		groundSensor = existingSensor
	else
		local childSensor = root:FindFirstChild(GROUND_SENSOR_NAME)
		if childSensor and childSensor:IsA("ControllerPartSensor") then
			groundSensor = childSensor
		else
			local created = Instance.new("ControllerPartSensor")
			created.Name = GROUND_SENSOR_NAME
			created.Parent = root
			groundSensor = created
		end
	end
	groundSensor.SensorMode = Enum.SensorMode.Floor
	groundSensor.SearchDistance = rootToSole + config.GroundTolerance
	manager.GroundSensor = groundSensor
	manager.ActiveController = groundController

	local attachment = root:FindFirstChild(ATTACHMENT_NAME)
	local rootAttachment: Attachment
	if attachment and attachment:IsA("Attachment") then
		rootAttachment = attachment
	else
		if attachment then
			attachment:Destroy()
		end
		local created = Instance.new("Attachment")
		created.Name = ATTACHMENT_NAME
		created.Parent = root
		rootAttachment = created
	end

	local existingForce = root:FindFirstChild(FORCE_NAME)
	local vectorForce: VectorForce
	if existingForce and existingForce:IsA("VectorForce") then
		vectorForce = existingForce
	else
		if existingForce then
			existingForce:Destroy()
		end
		local created = Instance.new("VectorForce")
		created.Name = FORCE_NAME
		created.Parent = root
		vectorForce = created
	end
	vectorForce.Attachment0 = rootAttachment
	vectorForce.RelativeTo = Enum.ActuatorRelativeTo.World
	vectorForce.ApplyAtCenterOfMass = true
	vectorForce.Force = Vector3.zero
end

local function clearCharacterDrive(character: Model)
	local manager = character:FindFirstChildOfClass("ControllerManager")
	if manager then
		manager.MovingDirection = Vector3.zero
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local force = root:FindFirstChild(FORCE_NAME)
		if force and force:IsA("VectorForce") then
			force.Force = Vector3.zero
		end
	end
end

local function cleanupCharacter(character: Model)
	local connections = characterConnections[character]
	characterConnections[character] = nil
	disconnectList(connections)
end

local function setupCharacter(player: Player, character: Model)
	cleanupCharacter(character)

	local connections: { RBXScriptConnection } = {}
	characterConnections[character] = connections

	local configuredRoot: BasePart? = nil
	local function tryConfigure()
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid then
			return
		end
		if configuredRoot == root then
			return
		end
		configuredRoot = root

		setupInputContext(player)
		initializeRootAttributes(root)
		humanoid:SetAttribute("MoveWallChain", 0)
		humanoid:SetAttribute("MovePlain", false)
		humanoid:SetAttribute("MoveRunDir", Vector3.zero)
		humanoid:SetAttribute("MoveBoostSpent", false)
		humanoid:SetAttribute("MoveSlideQueued", false)
		humanoid:SetAttribute("MoveSlideBufferUntil", -1)
		humanoid:SetAttribute("MoveSlideTapUntil", -1)
		humanoid:SetAttribute("MoveGroundWishDir", Vector3.zero)
		humanoid:SetAttribute("MoveGroundTurnUntil", -1)
		setupCharacterActuators(character, root, humanoid)
		-- A wall the body touches must not drag on it. The controllers own walking and sliding.
		if RunService:IsServer() then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					smooth(part, root)
				end
			end
			table.insert(
				connections,
				character.DescendantAdded:Connect(function(part)
					if part:IsA("BasePart") then
						smooth(part, root)
					end
				end)
			)
		end

		table.insert(
			connections,
			humanoid.Died:Connect(function()
				clearCharacterDrive(character)
			end)
		)
		table.insert(
			connections,
			humanoid:GetPropertyChangedSignal("HipHeight"):Connect(function()
				if humanoid.Health <= 0 then
					return
				end
				local manager = character:FindFirstChildOfClass("ControllerManager")
				if not manager then
					return
				end
				local hipHeight = getHipHeight(humanoid)
				local groundController = manager:FindFirstChildOfClass("GroundController")
				if groundController then
					groundController.GroundOffset = hipHeight
				end
				local sensor = manager.GroundSensor
				if sensor and sensor:IsA("ControllerPartSensor") then
					sensor.SearchDistance = hipHeight + root.Size.Y * 0.5 + config.GroundTolerance
				end
			end)
		)
	end

	table.insert(
		connections,
		character.ChildAdded:Connect(function(child: Instance)
			if child.Name == "HumanoidRootPart" or child:IsA("Humanoid") then
				tryConfigure()
			end
		end)
	)
	table.insert(
		connections,
		character.Destroying:Connect(function()
			cleanupCharacter(character)
		end)
	)

	tryConfigure()
end

local function setupPlayerServer(player: Player)
	if playerConnections[player] then
		return
	end

	local connections: { RBXScriptConnection } = {}
	playerConnections[player] = connections

	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character: Model)
			setupCharacter(player, character)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function(character: Model)
			clearCharacterDrive(character)
			cleanupCharacter(character)
		end)
	)

	if player.Character then
		setupCharacter(player, player.Character)
	end
end

local function cleanupPlayerServer(player: Player)
	local connections = playerConnections[player]
	playerConnections[player] = nil
	disconnectList(connections)
	if player.Character then
		cleanupCharacter(player.Character)
	end
	clearInputContext(player)
end

local function computePlanarWish(move2D: Vector2, camera: Camera?): Vector3
	if not camera then
		return Vector3.zero
	end
	if not isFiniteNumber(move2D.X) or not isFiniteNumber(move2D.Y) then
		return Vector3.zero
	end
	local cframe = camera.CFrame
	local flatLook = Vector3.new(cframe.LookVector.X, 0, cframe.LookVector.Z)
	local flatRight = Vector3.new(cframe.RightVector.X, 0, cframe.RightVector.Z)
	if flatLook.Magnitude > 1e-4 and isFiniteVector3(flatLook) then
		flatLook = flatLook.Unit
		flatRight = flatLook:Cross(Vector3.yAxis)
	elseif flatRight.Magnitude > 1e-4 and isFiniteVector3(flatRight) then
		flatRight = flatRight.Unit
		flatLook = -flatRight:Cross(Vector3.yAxis)
	else
		return Vector3.zero
	end

	local wish = flatRight * move2D.X + flatLook * move2D.Y
	if not isFiniteVector3(wish) then
		return Vector3.zero
	end
	local mag = wish.Magnitude
	if not (mag > config.MoveDeadzone and mag < math.huge) then
		return Vector3.zero
	end
	if mag > 1 then
		wish = wish / mag
	end
	return wish
end

local function startClientInputAdapter()
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end

	local function updateWish()
		local context = localPlayer:FindFirstChild(INPUT_CONTEXT_NAME)
		if not context or not context:IsA("InputContext") then
			return
		end
		local moveInstance = context:FindFirstChild("Move")
		local wish = context:FindFirstChild("Wish")
		local wishInstance = wish and wish:FindFirstChild("CameraRelative")
		if
			not moveInstance
			or not moveInstance:IsA("InputAction")
			or not wishInstance
			or not wishInstance:IsA("InputBinding")
		then
			return
		end

		local character = localPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not character or not humanoid or humanoid.Health <= 0 then
			wishInstance:Fire(Vector3.zero)
			return
		end

		local rawMove = moveInstance:GetState()
		if typeof(rawMove) ~= "Vector2" then
			wishInstance:Fire(Vector3.zero)
			return
		end

		-- Y says how far portals had turned this camera. The simulation turns the wish by what is missing.
		local camera = workspace.CurrentCamera
		local yaw = camera and camera:GetAttribute("PortalYaw")
		local worldWish = computePlanarWish(rawMove, camera)
		wishInstance:Fire(worldWish + Vector3.yAxis * (if type(yaw) == "number" then yaw else 0))
	end

	-- Sample gameplay input before SoloView moves the camera for drawing.
	RunService:BindToRenderStep("MovementWish", Enum.RenderPriority.Character.Value - 1, updateWish)
	table.insert(
		clientConnections,
		script.Destroying:Connect(function()
			RunService:UnbindFromRenderStep("MovementWish")
			disconnectList(clientConnections)
			table.clear(clientConnections)
		end)
	)
end

function MovementSetup.Start()
	if started then
		return
	end
	started = true

	if RunService:IsServer() then
		for _, player in Players:GetPlayers() do
			setupPlayerServer(player)
		end
		Players.PlayerAdded:Connect(setupPlayerServer)
		Players.PlayerRemoving:Connect(cleanupPlayerServer)
	end

	if RunService:IsClient() then
		startClientInputAdapter()
	end
end

return MovementSetup
