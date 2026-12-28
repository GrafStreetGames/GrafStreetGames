--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Motion = require(script.Parent.Combat.Motion)
local Traversal = require(ReplicatedStorage.Simulation.Traversal)
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)
local feel = require(ReplicatedStorage.Shared.Config.WallRunEffects)
local weaponAttribute = require(script.Parent.Combat.WeaponAttributes)

local RENDER_STEP_NAME = "MovementCamera"
local GuiService = game:GetService("GuiService")

local localPlayer = Players.LocalPlayer
local trackedCamera: Camera? = nil
local baseFov = 70
local currentOffset = 0
local lastAppliedFov: number? = nil
local currentDrop = 0
local lastAppliedOffset: Vector3? = nil
local baseCameraOffset = Vector3.zero
local trackedHumanoid: Humanoid? = nil
local lastState: string? = nil
local lastStateAt: number? = nil
local sprintAirActive = false

local connections: { RBXScriptConnection } = {}

local function isSprintHeld(): boolean
	local context = localPlayer:FindFirstChild("MovementInput")
	if not context or not context:IsA("InputContext") then
		return false
	end
	local sprintAction = context:FindFirstChild("Sprint")
	if sprintAction and sprintAction:IsA("InputAction") then
		local value = sprintAction:GetState()
		return typeof(value) == "boolean" and value
	end
	return false
end

local function isFiniteNumber(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

local function getLocalHumanoid(): Humanoid?
	local character = localPlayer.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function bindHumanoid(humanoid: Humanoid?)
	if trackedHumanoid == humanoid then
		return
	end
	local previous = trackedHumanoid
	if previous and lastAppliedOffset and previous.CameraOffset == lastAppliedOffset then
		previous.CameraOffset = baseCameraOffset
	end
	trackedHumanoid = humanoid
	baseCameraOffset = if humanoid then humanoid.CameraOffset else Vector3.zero
	currentDrop = 0
	lastAppliedOffset = nil
end

local bank = 0
local bankRate = 0
-- How far the eye is held out from the run wall, when lag has let it get too close.
local push = 0
local dipAt = -math.huge
local dipState: string? = nil

-- One player setting scales every extra wall-run camera move, from 0 (none) to 1.
local function cameraMotion(): number
	local value = localPlayer:GetAttribute("CameraMotion")
	if type(value) == "number" and value == value then
		return math.clamp(value, 0, 1)
	end
	return if GuiService.ReducedMotionEnabled then feel.ReducedMotionScale else 1
end

local unbanked: CFrame? = nil
local applied: CFrame? = nil

local function removeBank()
	local camera = trackedCamera
	if camera and unbanked and camera.CFrame == applied then
		camera.CFrame = unbanked
	end
	unbanked, applied = nil, nil
end

local function restoreCamera()
	removeBank()
	bank, bankRate, push = 0, 0, 0
	dipAt, dipState = -math.huge, nil
	local camera = trackedCamera
	if camera then
		camera.FieldOfView = baseFov
		lastAppliedFov = baseFov
	end
	bindHumanoid(nil)
	currentOffset = 0
end

local function bindCamera(camera: Camera?)
	if trackedCamera == camera then
		return
	end
	if trackedCamera and lastAppliedFov ~= nil then
		trackedCamera.FieldOfView = baseFov
	end
	removeBank()
	bank = 0
	trackedCamera = camera
	currentOffset = 0
	lastAppliedFov = nil
	if camera and isFiniteNumber(camera.FieldOfView) then
		baseFov = camera.FieldOfView
	end
end

local function resetForCharacter()
	lastState = nil
	lastStateAt = nil
	sprintAirActive = false
	restoreCamera()
end

local function getLocalRoot(): BasePart?
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function updateCamera(dt: number)
	local camera = workspace.CurrentCamera
	if camera ~= trackedCamera then
		bindCamera(camera)
	end
	if not camera then
		return
	end

	-- Re-anchor if an external script adjusted FOV away from our last written value.
	if
		lastAppliedFov ~= nil
		and isFiniteNumber(camera.FieldOfView)
		and math.abs(camera.FieldOfView - lastAppliedFov) > 0.001
	then
		baseFov = camera.FieldOfView
		currentOffset = 0
	end

	local root = getLocalRoot()
	if not root then
		resetForCharacter()
		return
	end

	local rawState = root:GetAttribute("MoveState")
	local rawStateAt = root:GetAttribute("MoveStateAt")
	local state = if typeof(rawState) == "string" then rawState else nil
	local stateAt: number? = nil
	if typeof(rawStateAt) == "number" and isFiniteNumber(rawStateAt) then
		stateAt = rawStateAt
	end

	local rolledBack = false
	if stateAt ~= nil and lastStateAt ~= nil then
		rolledBack = stateAt < lastStateAt or (stateAt == lastStateAt and state ~= lastState)
	end
	lastState = state
	lastStateAt = stateAt

	if rolledBack then
		sprintAirActive = false
	end
	local keepSprintFov = false
	if state == "Sprint" or state == "WallRun" or (state == "WallJump" and sprintAirActive) then
		sprintAirActive = true
		keepSprintFov = true
	elseif state == "Airborne" and sprintAirActive and isSprintHeld() then
		keepSprintFov = true
	else
		sprintAirActive = false
	end

	local targetOffset = if keepSprintFov then config.SprintFovDelta else 0
	if state == "Slide" then
		local speed = root.AssemblyLinearVelocity.Magnitude
		targetOffset = config.SlideFovDelta
			* math.clamp(
				(speed - config.SlideExitSpeed)
					/ (config.SprintSpeed + config.SlideImpulse - config.SlideExitSpeed),
				0,
				1
			)
	end
	local motion = cameraMotion()
	local aiming = weaponAttribute(root, "CombatADS") == true
	local chainValue = weaponAttribute(root, "MoveWallChain")
	local chain = if type(chainValue) == "number" then chainValue else 0
	-- The chain's view stays wide between walls; the count is zero again on landing.
	local between = chain > 0 and (state == "Airborne" or state == "Jetpack")
	if state == "WallRun" or state == "WallJump" or between then
		local extra = math.min(feel.Fov + feel.FovPerChain * chain, feel.FovMax)
		if state == "WallJump" and stateAt and time() - stateAt < feel.KickFovTime then
			extra = math.min(extra + feel.KickFov, feel.FovMax)
		end
		targetOffset = if aiming then 0 else config.SprintFovDelta + (extra - config.SprintFovDelta) * motion
	end
	if rolledBack and targetOffset == 0 then
		currentOffset = 0
	elseif config.CameraEase > 0 and isFiniteNumber(dt) and dt > 0 then
		local step = (config.SprintFovDelta / config.CameraEase) * dt
		if currentOffset < targetOffset then
			currentOffset = math.min(targetOffset, currentOffset + step)
		elseif currentOffset > targetOffset then
			currentOffset = math.max(targetOffset, currentOffset - step)
		end
	else
		currentOffset = targetOffset
	end

	local targetFov = baseFov + currentOffset
	camera.FieldOfView = targetFov
	lastAppliedFov = targetFov

	-- A short dip on contact. It moves the eye only, never where it looks.
	if state == "WallRun" and dipState ~= "WallRun" then
		dipAt = os.clock()
	end
	dipState = state

	local targetBank = 0
	if state == "WallRun" then
		local normal = root:GetAttribute("MoveRunNormal")
		if typeof(normal) == "Vector3" then
			-- The surface normal points away from the wall.
			local untilAt = root:GetAttribute("MoveRunUntil")
			local ending = type(untilAt) == "number" and untilAt - time() <= feel.EndWarnTime
			targetBank = -math.rad(if ending then feel.EndWarnBank else config.WallRunBank)
				* normal:Dot(camera.CFrame.RightVector)
				* motion
				* (if aiming then feel.AimBankScale else 1)
		end
	end
	if rolledBack then
		bank, bankRate = targetBank, 0
	else
		bank, bankRate = Motion.follow(bank, bankRate, targetBank, config.WallBankEase, dt)
	end
	-- Normally nothing: the run itself stays clear of the wall.
	local out = Vector3.zero
	local wanted = 0
	local normal = root:GetAttribute("MoveRunNormal")
	if state == "WallRun" and typeof(normal) == "Vector3" and normal.Magnitude > 0.5 then
		out = normal.Unit
		local eye = camera.CFrame.Position
		local hit =
			Traversal.Surface(eye + out * 0.5, -out * 1.1, { localPlayer.Character :: Instance, camera })
		wanted = if hit then math.clamp(1.1 - hit.Distance, 0, 0.5) else 0
	end
	push += (wanted - push) * (1 - math.exp(-12 * dt))
	if push < 0.001 or out == Vector3.zero then
		push = 0
	end
	if (math.abs(bank) > 0.0001 or push > 0) and camera.CameraType == Enum.CameraType.Custom then
		unbanked = camera.CFrame
		camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, bank) + out * push
		applied = camera.CFrame
	end

	local humanoid = getLocalHumanoid()
	bindHumanoid(humanoid)
	if humanoid then
		if lastAppliedOffset ~= nil and (humanoid.CameraOffset - lastAppliedOffset).Magnitude > 0.001 then
			baseCameraOffset = humanoid.CameraOffset
			currentDrop = 0
		end
		local drop = root:GetAttribute("MoveEyeDrop")
		currentDrop = if typeof(drop) == "number" then drop else 0
		local dip = math.clamp((os.clock() - dipAt) / feel.DipTime, 0, 1)
		currentDrop += feel.Dip * math.sin(math.pi * dip) * motion
		local appliedOffset =
			Vector3.new(baseCameraOffset.X, baseCameraOffset.Y - currentDrop, baseCameraOffset.Z)
		humanoid.CameraOffset = appliedOffset
		lastAppliedOffset = appliedOffset
	end
end

bindCamera(workspace.CurrentCamera)
table.insert(
	connections,
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindCamera(workspace.CurrentCamera)
	end)
)
table.insert(connections, localPlayer.CharacterAdded:Connect(resetForCharacter))
table.insert(connections, localPlayer.CharacterRemoving:Connect(resetForCharacter))

RunService:BindToRenderStep(RENDER_STEP_NAME .. "Reset", Enum.RenderPriority.Camera.Value - 1, removeBank)
RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, updateCamera)

table.insert(
	connections,
	script.Destroying:Connect(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME .. "Reset")
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		restoreCamera()
	end)
)
