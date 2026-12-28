--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MovementRules = require(script.Parent.MovementRules)
local MovementSetup = require(script.Parent.MovementSetup)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalState = require(ReplicatedStorage.Shared.PortalState)
local Traversal = require(script.Parent.Traversal)
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)

local INPUT_CONTEXT_NAME = "MovementInput"
local FORCE_NAME = "MovementForce"
local JUMP_BUTTON_BIT = 1
local SLIDE_BUTTON_BIT = 2
local DEFAULT_HIP_HEIGHT = 2
local DEFAULT_GROUND_FRICTION = 2
local DEFAULT_GROUND_FRICTION_WEIGHT = 1
local SLIDE_GROUND_FRICTION_WEIGHT = 100
local SLIDE_DECEL_TIME = 1e6
local STOP_TIME = 0.1
local UP = Vector3.yAxis
local MIN_FLOOR_NORMAL_DOT = math.cos(math.rad(config.MaxSlopeDeg))
local TAKEOFF_SEPARATION_EPSILON = 0.05
local GROUNDED_SEPARATION_EPSILON = 0.5

type Snapshot = MovementRules.Snapshot

local Movement = {}

local function isFiniteNumber(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

local function isFiniteVector3(vector: Vector3): boolean
	return isFiniteNumber(vector.X) and isFiniteNumber(vector.Y) and isFiniteNumber(vector.Z)
end

local function readStringAttr(root: BasePart, name: string, default: string): string
	local value = root:GetAttribute(name)
	if typeof(value) == "string" then
		return value
	end
	return default
end

local function readNumberAttr(root: BasePart, name: string, default: number): number
	local value = root:GetAttribute(name)
	if typeof(value) == "number" and isFiniteNumber(value) then
		return value
	end
	return default
end

local function readBoolAttr(root: BasePart, name: string, default: boolean): boolean
	local value = root:GetAttribute(name)
	if typeof(value) == "boolean" then
		return value
	end
	return default
end

local function readVectorAttr(root: BasePart, name: string): Vector3
	local value = root:GetAttribute(name)
	if typeof(value) == "Vector3" and isFiniteVector3(value) then
		return value
	end
	return Vector3.zero
end

local function writeAttrIfChanged(root: BasePart, name: string, value: any)
	if root:GetAttribute(name) ~= value then
		root:SetAttribute(name, value)
	end
end

-- The root's predicted attribute budget is full, so newer movement state lives on the Humanoid.
local function readSnapshot(root: BasePart, humanoid: Humanoid, now: number): Snapshot
	local chain = humanoid:GetAttribute("MoveWallChain")
	local runDir = humanoid:GetAttribute("MoveRunDir")
	local wishDir = humanoid:GetAttribute("MoveGroundWishDir")
	return {
		State = readStringAttr(root, "MoveState", "Airborne"),
		StateAt = readNumberAttr(root, "MoveStateAt", now),
		PrevButtons = readNumberAttr(root, "MovePrevButtons", 0),
		WasGrounded = readBoolAttr(root, "MoveWasGrounded", false),
		JumpAvailable = readBoolAttr(root, "MoveJumpAvailable", false),
		CoyoteUntil = readNumberAttr(root, "MoveCoyoteUntil", -1),
		BufferUntil = readNumberAttr(root, "MoveBufferUntil", -1),
		SlideReadyAt = readNumberAttr(root, "MoveSlideReadyAt", 0),
		Fuel = readNumberAttr(root, "MoveFuel", config.FuelCapacity),
		JetReadyAt = readNumberAttr(root, "MoveJetReadyAt", 0),
		JetArmed = readBoolAttr(root, "MoveJetArmed", false),
		WallCount = readNumberAttr(root, "MoveWallCount", 0),
		WallReadyAt = readNumberAttr(root, "MoveWallReadyAt", 0),
		LastWallNormal = readVectorAttr(root, "MoveLastWallNormal"),
		RunNormal = readVectorAttr(root, "MoveRunNormal"),
		RunUntil = readNumberAttr(root, "MoveRunUntil", -1),
		WallSeenUntil = readNumberAttr(root, "MoveWallSeenUntil", -1),
		MantleTarget = readVectorAttr(root, "MoveMantleTarget"),
		MantleReadyAt = readNumberAttr(root, "MoveMantleReadyAt", 0),
		WallChain = if type(chain) == "number" then chain else 0,
		Plain = humanoid:GetAttribute("MovePlain") == true,
		RunDir = if typeof(runDir) == "Vector3" then runDir else nil,
		BoostSpent = humanoid:GetAttribute("MoveBoostSpent") == true,
		SlideQueued = humanoid:GetAttribute("MoveSlideQueued") == true,
		SlideBufferUntil = humanoid:GetAttribute("MoveSlideBufferUntil") :: number?,
		SlideTapUntil = humanoid:GetAttribute("MoveSlideTapUntil") :: number?,
		GroundWishDir = if typeof(wishDir) == "Vector3" then wishDir else nil,
		GroundTurnUntil = humanoid:GetAttribute("MoveGroundTurnUntil") :: number?,
	}
end

local function writeSnapshot(root: BasePart, humanoid: Humanoid, snapshot: Snapshot)
	if humanoid:GetAttribute("MoveWallChain") ~= (snapshot.WallChain or 0) then
		humanoid:SetAttribute("MoveWallChain", snapshot.WallChain or 0)
	end
	if humanoid:GetAttribute("MovePlain") ~= (snapshot.Plain == true) then
		humanoid:SetAttribute("MovePlain", snapshot.Plain == true)
	end
	if humanoid:GetAttribute("MoveRunDir") ~= (snapshot.RunDir or Vector3.zero) then
		humanoid:SetAttribute("MoveRunDir", snapshot.RunDir or Vector3.zero)
	end
	if humanoid:GetAttribute("MoveBoostSpent") ~= (snapshot.BoostSpent == true) then
		humanoid:SetAttribute("MoveBoostSpent", snapshot.BoostSpent == true)
	end
	if humanoid:GetAttribute("MoveSlideQueued") ~= (snapshot.SlideQueued == true) then
		humanoid:SetAttribute("MoveSlideQueued", snapshot.SlideQueued == true)
	end
	if humanoid:GetAttribute("MoveSlideBufferUntil") ~= (snapshot.SlideBufferUntil or -1) then
		humanoid:SetAttribute("MoveSlideBufferUntil", snapshot.SlideBufferUntil or -1)
	end
	if humanoid:GetAttribute("MoveSlideTapUntil") ~= (snapshot.SlideTapUntil or -1) then
		humanoid:SetAttribute("MoveSlideTapUntil", snapshot.SlideTapUntil or -1)
	end
	if humanoid:GetAttribute("MoveGroundWishDir") ~= (snapshot.GroundWishDir or Vector3.zero) then
		humanoid:SetAttribute("MoveGroundWishDir", snapshot.GroundWishDir or Vector3.zero)
	end
	if humanoid:GetAttribute("MoveGroundTurnUntil") ~= (snapshot.GroundTurnUntil or -1) then
		humanoid:SetAttribute("MoveGroundTurnUntil", snapshot.GroundTurnUntil or -1)
	end
	writeAttrIfChanged(root, "MoveState", snapshot.State)
	writeAttrIfChanged(root, "MoveStateAt", snapshot.StateAt)
	writeAttrIfChanged(root, "MovePrevButtons", snapshot.PrevButtons)
	writeAttrIfChanged(root, "MoveWasGrounded", snapshot.WasGrounded)
	writeAttrIfChanged(root, "MoveJumpAvailable", snapshot.JumpAvailable)
	writeAttrIfChanged(root, "MoveCoyoteUntil", snapshot.CoyoteUntil)
	writeAttrIfChanged(root, "MoveBufferUntil", snapshot.BufferUntil)
	writeAttrIfChanged(root, "MoveSlideReadyAt", snapshot.SlideReadyAt)
	writeAttrIfChanged(root, "MoveFuel", snapshot.Fuel)
	writeAttrIfChanged(root, "MoveJetReadyAt", snapshot.JetReadyAt)
	writeAttrIfChanged(root, "MoveJetArmed", snapshot.JetArmed)
	writeAttrIfChanged(root, "MoveWallCount", snapshot.WallCount)
	writeAttrIfChanged(root, "MoveWallReadyAt", snapshot.WallReadyAt)
	writeAttrIfChanged(root, "MoveLastWallNormal", snapshot.LastWallNormal)
	writeAttrIfChanged(root, "MoveRunNormal", snapshot.RunNormal)
	writeAttrIfChanged(root, "MoveRunUntil", snapshot.RunUntil)
	writeAttrIfChanged(root, "MoveWallSeenUntil", snapshot.WallSeenUntil)
	writeAttrIfChanged(root, "MoveMantleTarget", snapshot.MantleTarget)
	writeAttrIfChanged(root, "MoveMantleReadyAt", snapshot.MantleReadyAt)
end

local function readInput(player: Player): (Vector3, number, boolean, boolean, number)
	local context = player:FindFirstChild(INPUT_CONTEXT_NAME)
	if not context or not context:IsA("InputContext") then
		return Vector3.zero, 0, false, false, 0
	end

	local wish = Vector3.zero
	local wishYaw = 0 -- how far portals had turned the camera that the wish was read from
	local wishAction = context:FindFirstChild("Wish")
	if wishAction and wishAction:IsA("InputAction") then
		local rawWish = wishAction:GetState()
		if typeof(rawWish) == "Vector3" and isFiniteVector3(rawWish) then
			wishYaw = rawWish.Y
			local planar = Vector3.new(rawWish.X, 0, rawWish.Z)
			local mag = planar.Magnitude
			if mag > 1 then
				wish = planar / mag
			elseif mag > config.MoveDeadzone then
				wish = planar
			end
		end
	end

	-- The context can replicate before its edge-triggered actions.
	local jumpAction = context:FindFirstChild("Jump")
	local slideAction = context:FindFirstChild("Slide")
	if
		not jumpAction
		or not jumpAction:IsA("InputAction")
		or not slideAction
		or not slideAction:IsA("InputAction")
	then
		return Vector3.zero, 0, false, false, 0
	end
	local jump = jumpAction:GetState()
	local slide = slideAction:GetState()
	if typeof(jump) ~= "boolean" or typeof(slide) ~= "boolean" then
		return Vector3.zero, 0, false, false, 0
	end
	local buttons = (if jump then JUMP_BUTTON_BIT else 0) + (if slide then SLIDE_BUTTON_BIT else 0)

	local sprint = false
	local sprintAction = context:FindFirstChild("Sprint")
	if sprintAction and sprintAction:IsA("InputAction") then
		local rawSprint = sprintAction:GetState()
		if typeof(rawSprint) == "boolean" then
			sprint = rawSprint
		end
	end

	return wish, buttons, sprint, true, wishYaw
end

-- The aim the combat context already sends. Movement only needs its heading.
local function readLook(player: Player): Vector3?
	local context = player:FindFirstChild("GameplayContext")
	local action = context and context:FindFirstChild("CombatLook")
	if not action or not action:IsA("InputAction") then
		return nil
	end
	local value = action:GetState()
	if typeof(value) ~= "Vector3" or not isFiniteVector3(value) then
		return nil
	end
	local flat = Vector3.new(value.X, 0, value.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else nil
end

local function getHipHeight(humanoid: Humanoid): number
	if humanoid.HipHeight > 0 and isFiniteNumber(humanoid.HipHeight) then
		return humanoid.HipHeight
	end
	return DEFAULT_HIP_HEIGHT
end

local function makeProbeParams(character: Model): RaycastParams
	local exclude: { Instance } = { character }
	for _, other in Players:GetPlayers() do
		local otherCharacter = other.Character
		if otherCharacter and otherCharacter ~= character then
			table.insert(exclude, otherCharacter)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

local function probeFloor(
	root: BasePart,
	rootToSole: number,
	velocity: Vector3,
	wasGrounded: boolean,
	sliding: boolean,
	params: RaycastParams
): (boolean, Vector3, Vector3)
	local tolerance = if sliding then config.SlideFloorTolerance else config.GroundTolerance
	local castDirection = Vector3.new(0, -(rootToSole + tolerance), 0)
	-- Use the narrower horizontal half-extent so probes stay inside the footprint at every yaw.
	local probeRadius = math.max(0, math.min(root.Size.X, root.Size.Z) * 0.5 - config.ProbeInset)

	local offsets = {
		Vector3.zero,
		Vector3.new(probeRadius, 0, 0),
		Vector3.new(-probeRadius, 0, 0),
		Vector3.new(0, 0, probeRadius),
		Vector3.new(0, 0, -probeRadius),
	}

	local separationLimit = if wasGrounded then GROUNDED_SEPARATION_EPSILON else TAKEOFF_SEPARATION_EPSILON
	if sliding then
		separationLimit = config.SlideSeparationSpeed
	end
	local bestDistance = math.huge
	local bestNormal = UP
	local bestVelocity = Vector3.zero
	local originCenter = root.Position

	-- Strict < preserves fixed center, +X, -X, +Z, -Z tie-breaking order.
	for _, offset in offsets do
		local result = workspace:Raycast(originCenter + offset, castDirection, params)
		if result then
			local normal = result.Normal
			if isFiniteVector3(normal) and normal.Magnitude > 1e-4 then
				local unitNormal = normal.Unit
				if unitNormal:Dot(UP) >= MIN_FLOOR_NORMAL_DOT then
					if velocity:Dot(unitNormal) <= separationLimit and result.Distance < bestDistance then
						bestDistance = result.Distance
						bestNormal = unitNormal
						local part = result.Instance
						bestVelocity = if part:IsA("BasePart")
							then part:GetVelocityAtPosition(result.Position)
							else Vector3.zero
					end
				end
			end
		end
	end

	if bestDistance < math.huge then
		return true, bestNormal, bestVelocity
	end
	return false, UP, Vector3.zero
end

local function clearDrive(character: Model, root: BasePart)
	local manager = character:FindFirstChildOfClass("ControllerManager")
	if manager then
		manager.MovingDirection = Vector3.zero
		-- Without a drive the controller has to stop the body itself.
		local ground = manager:FindFirstChildOfClass("GroundController")
		if ground then
			ground.MoveSpeedFactor = 1
			ground.Friction = DEFAULT_GROUND_FRICTION
			ground.FrictionWeight = DEFAULT_GROUND_FRICTION_WEIGHT
			ground.DecelerationTime = STOP_TIME
		end
	end
	local force = root:FindFirstChild(FORCE_NAME)
	if force and force:IsA("VectorForce") then
		force.Force = Vector3.zero
	end
end

local function stepPlayer(player: Player, now: number, dt: number)
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local manager = character:FindFirstChildOfClass("ControllerManager")
	local groundController = if manager then manager:FindFirstChildOfClass("GroundController") else nil
	local airController = if manager then manager:FindFirstChildOfClass("AirController") else nil
	local force = root:FindFirstChild(FORCE_NAME)
	local vectorForce = if force and force:IsA("VectorForce") then force else nil

	if not humanoid or humanoid.Health <= 0 then
		clearDrive(character, root)
		return
	end
	if not manager or not groundController or not airController or not vectorForce then
		clearDrive(character, root)
		return
	end

	local rawVelocity = root.AssemblyLinearVelocity
	local velocity = if isFiniteVector3(rawVelocity) then rawVelocity else Vector3.zero
	local mass = root.AssemblyMass
	if not (mass > 0 and isFiniteNumber(mass)) then
		clearDrive(character, root)
		return
	end

	local wish, buttons, sprint, hasInput, wishYaw = readInput(player)
	if not hasInput then
		writeAttrIfChanged(root, "MoveInputLatched", false)
		clearDrive(character, root)
		return
	end

	-- The camera these keys were read from can be on the other side of a portal than the body.
	local missing = ((PortalState(root):GetAttribute("PortalYaw") :: number?) or 0) - wishYaw
	if math.abs(missing) > 1e-3 then
		wish = CFrame.Angles(0, missing, 0) * wish
	end

	local previous = readSnapshot(root, humanoid, now)
	local params = makeProbeParams(character)
	local rootToSole = getHipHeight(humanoid) + root.Size.Y * 0.5
	local grounded, normal, floorVelocity =
		probeFloor(root, rootToSole, velocity, previous.WasGrounded, previous.State == "Slide", params)

	-- After spawn or an input gap, suppress held edges without resetting fuel, locks or cooldowns.
	if not readBoolAttr(root, "MoveInputLatched", false) then
		writeAttrIfChanged(root, "MoveInputLatched", true)
		previous.PrevButtons = buttons
		previous.JetArmed = not bit32.btest(buttons, JUMP_BUTTON_BIT)
	end

	local wallNormal: Vector3? = nil
	local wallGap: number? = nil
	local barrier: Vector3? = nil
	local mantleTarget: Vector3? = nil
	local wallDistance: number? = nil
	local relief: RaycastParams? = nil
	local jumpPressed = bit32.btest(buttons, JUMP_BUTTON_BIT)
		and not bit32.btest(previous.PrevButtons, JUMP_BUTTON_BIT)
	local running = previous.State == "WallRun"
	if not grounded and (jumpPressed or running or wish.Magnitude > config.MoveDeadzone) then
		local runNormal = if running then previous.RunNormal else Vector3.zero
		relief = Traversal.ProbeParams(params.FilterDescendantsInstances)
		local found = Traversal.Probe(
			root,
			rootToSole,
			wish,
			params,
			previous.LastWallNormal,
			runNormal,
			jumpPressed,
			if running then previous.RunDir else nil,
			relief,
			function(hit: RaycastResult): boolean
				return PortalRegistry.isWayThrough(hit, root.Position, velocity)
			end
		)
		wallNormal, mantleTarget, wallDistance = found.normal, found.mantle, found.distance
		wallGap, barrier = found.gap, found.barrier
	end

	-- How high the feet are, only for deciding whether a new run may start.
	local height: number? = nil
	if wallNormal and not running then
		local reach = config.WallRunMinHeight + 1
		local floor = workspace:Raycast(root.Position, -UP * (rootToSole + reach), params)
		height = if floor then floor.Distance - rootToSole else reach
	end
	-- A new run wants wall ahead too, so hopping past a post does not grab it.
	local brush = wallNormal ~= nil
		and not running
		and Traversal.Brush(
			root,
			wish,
			wallNormal,
			params,
			if relief and wallDistance and wallDistance > 2.25 then config.WallReliefMax else 0,
			relief ~= nil
		)

	-- Relief ahead, along the way the run goes: the keys, else the run so far.
	local gaps: MovementRules.Gaps? = nil
	if wallNormal and wallDistance and relief then
		local h = wallNormal
		local function along(v: Vector3): Vector3?
			local flat = v - UP * v.Y - h * v:Dot(h)
			return if flat.Magnitude > 0.4 then flat.Unit else nil
		end
		local onward = if h:Dot(previous.RunNormal) >= config.SameWallDot
			then previous.RunDir
			else previous.RunNormal
		local dir = along(wish) or (if running and onward then along(onward) else nil) or along(velocity)
		if dir then
			gaps = Traversal.Gaps(root, rootToSole, h, dir, wallDistance, velocity.Y, relief)
		end
	end

	local gravity = Vector3.new(0, -workspace.Gravity, 0)
	-- Measured in Studio: GroundController with Friction=0, FrictionWeight=100 passes free tangent gravity.
	local passiveTangentAccel = gravity - normal * gravity:Dot(normal)

	local result = MovementRules.Step(previous, {
		now = now,
		dt = dt,
		position = root.Position,
		wallNormal = wallNormal,
		wallGap = wallGap,
		barrier = barrier,
		mantleTarget = mantleTarget,
		look = readLook(player) or (if wish.Magnitude > config.MoveDeadzone then wish else nil),
		height = height,
		brush = brush,
		gaps = gaps,
		velocity = velocity,
		wish = wish,
		normal = normal,
		up = UP,
		grounded = grounded,
		buttons = buttons,
		sprint = sprint,
		gravity = gravity,
		passiveTangentAccel = passiveTangentAccel,
		floorVelocity = floorVelocity,
	}, config)

	writeSnapshot(root, humanoid, result.next)
	-- Camera and projectile origin use the same predicted eye height through slide transitions.
	local drop = readNumberAttr(root, "MoveEyeDrop", 0)
	local target = if result.next.State == "Slide" then config.SlideCameraDrop else 0
	local step = config.SlideCameraDrop * dt / math.max(config.CameraEase, dt)
	writeAttrIfChanged(root, "MoveEyeDrop", drop + math.clamp(target - drop, -step, step))

	-- Keep facing deterministic across client prediction and server authority without CurrentCamera.
	if result.next.State == "WallRun" then
		local tangent = UP:Cross(result.next.RunNormal)
		if tangent.Magnitude > 1e-4 then
			local direction = if wish.Magnitude > config.MoveDeadzone then wish else velocity
			manager.FacingDirection = if tangent:Dot(direction) < 0 then -tangent.Unit else tangent.Unit
		end
	elseif result.next.State ~= "Slide" and wish.Magnitude > config.MoveDeadzone then
		manager.FacingDirection = wish.Unit
	end

	airController.MoveMaxForce = 0
	airController.MoveSpeedFactor = 0

	if result.kick.Magnitude > 0 and result.next.State == "WallRun" then
		-- An inner corner: turn once and keep running.
		manager.ActiveController = airController
		manager.MovingDirection = Vector3.zero
		vectorForce.Force = result.accel * mass
		root:ApplyImpulse(result.kick * mass)
	elseif result.kick.Magnitude > 0 then
		-- One-shot launch: clear continuous drives immediately.
		manager.MovingDirection = Vector3.zero
		vectorForce.Force = Vector3.zero
		if result.next.State == "Slide" then
			manager.ActiveController = groundController
			groundController.MoveSpeedFactor = 0
			groundController.Friction = 0
			groundController.FrictionWeight = SLIDE_GROUND_FRICTION_WEIGHT
			groundController.DecelerationTime = SLIDE_DECEL_TIME
		else
			manager.ActiveController = airController
			groundController.MoveSpeedFactor = 1
			groundController.Friction = DEFAULT_GROUND_FRICTION
			groundController.FrictionWeight = DEFAULT_GROUND_FRICTION_WEIGHT
		end
		root:ApplyImpulse(result.kick * mass)
	elseif
		result.next.State == "Airborne"
		or result.next.State == "Jetpack"
		or result.next.State == "WallJump"
		or result.next.State == "WallRun"
		or result.next.State == "Mantle"
	then
		manager.ActiveController = airController
		manager.MovingDirection = Vector3.zero
		groundController.MoveSpeedFactor = 1
		groundController.Friction = DEFAULT_GROUND_FRICTION
		groundController.FrictionWeight = DEFAULT_GROUND_FRICTION_WEIGHT
		vectorForce.Force = result.accel * mass
	else
		-- On the ground the GroundController only holds the body up, with its propulsion and friction
		-- off. VectorForce owns walking and sliding, so no old direction lingers in the controller.
		manager.ActiveController = groundController
		manager.MovingDirection = Vector3.zero
		groundController.MoveSpeedFactor = 0
		groundController.Friction = 0
		groundController.FrictionWeight = SLIDE_GROUND_FRICTION_WEIGHT
		groundController.DecelerationTime = SLIDE_DECEL_TIME
		vectorForce.Force = result.accel * mass
	end
end

function Movement.Setup()
	MovementSetup.Start()
end

function Movement.Step(dt: number)
	if not (dt > 0 and isFiniteNumber(dt)) then
		return
	end
	local now = time()
	for _, player in Players:GetPlayers() do
		stepPlayer(player, now, dt)
	end
end

return Movement
