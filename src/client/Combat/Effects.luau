--!strict
local weaponAttribute = require(script.Parent.WeaponAttributes)
-- Cosmetics only. Each observer keeps one reusable voice per streamed shooter.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Ballistics = require(ReplicatedStorage.Simulation.Combat.Ballistics)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalShots = require(ReplicatedStorage.Shared.PortalShots)
local Pose = require(ReplicatedStorage.Shared.AvatarPose)
local RemoteBody = require(script.Parent.Parent.RemoteBody)
local SoloView = require(script.Parent.Parent.SoloView)
local WeaponMotion = require(script.Parent.WeaponMotion)
local avatar = require(ReplicatedStorage.Shared.Config.Avatar)
local motionConfig = require(ReplicatedStorage.Shared.Config.WeaponMotion)
local movement = require(ReplicatedStorage.Shared.Config.MovementConfig)
type Weapon = Combat.Weapon
type Projectile = Ballistics.Projectile
local Motion = require(script.Parent.Motion)
local Sculta = require(script.Parent.Sculta)
local Special = require(script.Parent.SpecialEffects)
local TracerPath = require(script.Parent.TracerPath)
local style = require(ReplicatedStorage.Shared.Config.Tracers)
local tuning = Combat.Effects
local Effects = {}

local MAX_DT = 0.25
type Shooter = {
	gait: typeof(WeaponMotion.new()),
	root: BasePart,
	weapon: Weapon,
	container: Folder,
	model: Model?,
	muzzle: Attachment?,
	arms: { IKControl },
	-- Where the hands reach. On the torso, not the gun: the gun moves after the arms are solved, so hands that
	-- aim at it trail a fast body.
	rightTarget: Attachment?,
	leftTarget: Attachment?,
	voice: AudioPlayer,
	shot: number,
	burst: Part?,
	flashLeft: number,
	swingAge: number,
	swingInterval: number,
	combo: number,
	guard: number,
	round: { [BasePart]: CFrame },
	seen: boolean,
}

type Tracer = {
	player: Player,
	root: BasePart,
	weapon: Weapon,
	projectile: Projectile,
	part: Part,
	shot: number,
	offset: Vector3,
	age: number,
	born: number, -- the projectile's age where this leg began: 0, or its last portal
	tail: Attachment,
	beam: Beam,
	glow: Beam,
	wake: Beam?,
	aimed: boolean,
	finishedAt: number?,
}

type Fragment = {
	part: Part,
	origin: Vector3,
	velocity: Vector3,
	age: number,
	lifetime: number,
	hot: boolean,
}

local fragments: { Fragment } = {}
local shooters: { [Player]: Shooter } = {}
local tracers: { Tracer } = {}
local tracerFolder: Folder? = nil
local output: AudioDeviceOutput? = nil
local listener: AudioListener? = nil

local function wire(source: Instance, target: Instance)
	local connection = Instance.new("Wire")
	connection.SourceInstance = source
	connection.TargetInstance = target
	connection.Parent = source
end

local function lookAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAlong(position, direction, up)
end

local function getTracerFolder(): Folder
	local folder = tracerFolder
	if not folder or not folder.Parent then
		local created = Instance.new("Folder")
		created.Name = "CombatTracers"
		created.Parent = workspace
		tracerFolder = created
		return created
	end
	return folder
end

local function audioOutput(camera: Camera): AudioDeviceOutput
	local device = output or Instance.new("AudioDeviceOutput")
	if not output then
		device.Parent = SoundService
		output = device
	end
	-- Isolate these emitters from the default listener, including during camera swaps.
	if not listener or listener.Parent ~= camera then
		if listener then
			listener:Destroy()
		end
		local ears = Instance.new("AudioListener")
		ears.AudioInteractionGroup = "Combat"
		ears.Parent = camera
		wire(ears, device)
		listener = ears
	end
	return device
end

-- Brings one arm of another player onto the gun. Cosmetic and on this screen only: hit boxes on the server
-- keep the animated pose.
local function reachFor(
	humanoid: Humanoid,
	side: string,
	torso: BasePart,
	grip: BasePart,
	pole: Vector3
): (IKControl?, Attachment?)
	local character = humanoid.Parent :: Instance
	local upper = character:FindFirstChild(side .. "UpperArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if not upper or not hand then
		return nil, nil
	end
	local target = Instance.new("Attachment")
	target.Name = side .. "HoldTarget"
	target.Parent = torso
	local elbow = Instance.new("Attachment")
	elbow.Name = side .. "Elbow"
	elbow.Position = pole
	elbow.Parent = grip
	local control = Instance.new("IKControl")
	control.Name = "Hold" .. side
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = upper
	control.EndEffector = hand
	control.Target = target
	control.Pole = elbow
	control.SmoothTime = 0
	control.Parent = humanoid
	return control, target
end

-- Another player's gun goes inside their character, so that whatever copies or hides the body (the portal
-- views, the break-up on death) takes the gun with it.
local function equip(root: BasePart, weapon: Weapon, device: AudioDeviceOutput, remote: boolean): Shooter?
	local round: { [BasePart]: CFrame } = {}
	local model: Model? = nil
	local muzzle: Attachment? = nil
	local arms: { IKControl } = {}
	local rightTarget: Attachment? = nil
	local leftTarget: Attachment? = nil
	if remote then
		local template = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name .. "_Field")
		if not template or not template:IsA("Model") then
			return nil
		end
		local clone = template:Clone()
		local detail = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name)
		if detail and detail:IsA("Model") then
			-- The viewmodel only prepares meshes for this player. Ask here too, or others may keep the proxy.
			Sculta.prepare(detail)
			if weapon.name == "RPG" then
				Sculta.attach(detail, clone, function()
					Special.mount(clone, round)
				end)
				-- Cached meshes attach synchronously, without the callback.
				Special.mount(clone, round)
			else
				Sculta.attach(detail, clone, nil)
			end
		end
		local grip = clone.PrimaryPart
		local tip = grip and grip:FindFirstChild("Muzzle")
		if not tip or not tip:IsA("Attachment") then
			clone:Destroy()
			return nil
		end
		for _, part in clone:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
			end
		end
		model, muzzle = clone, tip
	end

	local container = Instance.new("Folder")
	container.Name = "CombatEffects"
	if model then
		local character = root.Parent :: Instance
		model.Name = "HeldWeapon"
		local preview = character == Players.LocalPlayer.Character
		model.Parent = if preview then workspace.CurrentCamera else character
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local grip = model.PrimaryPart
		local torso = character:FindFirstChild("UpperTorso")
		if not preview and humanoid and grip and torso and torso:IsA("BasePart") then
			local right, rightHold = reachFor(humanoid, "Right", torso, grip, tuning.hold.rightElbow)
			if right then
				table.insert(arms, right)
				rightTarget = rightHold
			end
			if grip:FindFirstChild("Support") then
				local left, leftHold = reachFor(humanoid, "Left", torso, grip, tuning.hold.leftElbow)
				if left then
					table.insert(arms, left)
					leftTarget = leftHold
				end
			end
		end
	end
	local voice = Instance.new("AudioPlayer")
	voice.Asset = "rbxasset://sounds/impact_explosion_03.mp3"
	voice.PlaybackSpeed = tuning.pitch[weapon.name] or 1
	voice.Volume = tuning.volume
	voice.Parent = container
	if muzzle then
		local emitter = Instance.new("AudioEmitter")
		emitter.AudioInteractionGroup = "Combat"
		emitter.Parent = muzzle
		wire(voice, emitter)
	else
		wire(voice, device)
	end
	container.Parent = workspace
	return {
		root = root,
		weapon = weapon,
		container = container,
		model = model,
		muzzle = muzzle,
		arms = arms,
		gait = WeaponMotion.new(),
		rightTarget = rightTarget,
		leftTarget = leftTarget,
		voice = voice,
		flashLeft = 0,
		swingAge = math.huge,
		swingInterval = math.huge,
		combo = 1,
		guard = 0,
		round = round,
		shot = (weaponAttribute(root, "CombatShot") :: number?) or 0,
		seen = true,
	}
end

local function drop(state: Shooter)
	for _, control in state.arms do
		control:Destroy()
	end
	if state.rightTarget then
		state.rightTarget:Destroy()
	end
	if state.leftTarget then
		state.leftTarget:Destroy()
	end
	if state.model then
		state.model:Destroy()
	end
	state.container:Destroy()
end

local function makePart(parent: Instance, pose: CFrame, size: Vector3, transparency: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = style.flashColor
	part.Transparency = transparency
	part.Size = size
	part.CFrame = pose
	part.Parent = parent
	return part
end

local function streak(part: Part, start: Attachment, finish: Attachment, color: Color3, width: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = start
	beam.Attachment1 = finish
	beam.FaceCamera = true
	-- Keep some pigment on bright walls while retaining a hot core at night.
	beam.LightEmission = 0.32
	beam.LightInfluence = 0
	beam.Segments = 5
	beam.Color = ColorSequence.new(style.coreColor, color)
	beam.Transparency = NumberSequence.new(0.02, 1)
	beam.Width0 = width
	beam.Width1 = width * 0.06
	beam.Parent = part
	return beam
end

local function fire(state: Shooter, start: Vector3, direction: Vector3, aimed: boolean, camera: Camera)
	local profile = style.profiles[state.weapon.name]
	local scale = profile.flash * (if aimed then style.flashADS else 1)
	if state.burst and state.burst.Parent then
		state.burst:Destroy()
	end
	-- In ADS keep both ports below the sight even when looking straight up or down.
	local pose = if aimed then CFrame.new(start) * camera.CFrame.Rotation else lookAlong(start, direction)
	local flash = makePart(state.container, pose, Vector3.one * 0.05, 1)
	flash.Name = "MuzzleFlash"
	state.burst = flash
	state.flashLeft = style.flashTime
	local base = Instance.new("Attachment")
	base.Parent = flash
	local function jet(reach: Vector3, width: number)
		local tip = Instance.new("Attachment")
		tip.Position = reach * scale
		tip.Parent = flash
		local flame = streak(flash, base, tip, profile.color, width * scale)
		flame.Brightness = style.glowBrightness
	end
	if not aimed then
		jet(-Vector3.zAxis, style.flashWidth)
	end
	local side = if state.shot % 2 == 0 then 1 else -1
	local vent = style.ventReach
	jet(Vector3.new(side * vent.X, vent.Y, vent.Z), style.ventWidth)
	jet(Vector3.new(-side * vent.X, vent.Y, vent.Z) * style.ventShortScale, style.ventWidth)
	local light = Instance.new("PointLight")
	light.Color = style.flashColor
	light.Range = style.flashRange
	light.Brightness = scale
	light.Parent = flash
	state.voice.TimePosition = 0
	state.voice:Play()
end

local function spawnTracer(
	player: Player,
	root: BasePart,
	weapon: Weapon,
	projectile: Projectile,
	visualStart: Vector3,
	shot: number,
	aimed: boolean
): Tracer
	local profile = style.profiles[weapon.name]
	local part = makePart(getTracerFolder(), CFrame.new(visualStart), Vector3.one * 0.05, 1)
	part.Name = "Tracer"
	local tip = Instance.new("Attachment")
	tip.Name = "Head"
	tip.Parent = part
	local tail = Instance.new("Attachment")
	tail.Name = "Tail"
	tail.Parent = part
	local beam = streak(part, tip, tail, profile.color, profile.width)
	beam.Name = "Core"
	beam.LightEmission = 0.47
	beam.Brightness = style.coreBrightness
	beam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, style.coreColor),
		ColorSequenceKeypoint.new(0.35, style.coreColor),
		ColorSequenceKeypoint.new(0.8, style.gold),
		ColorSequenceKeypoint.new(1, profile.color),
	})
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.42, 0.07),
		NumberSequenceKeypoint.new(1, 1),
	})
	local glow = streak(part, tip, tail, profile.color, profile.width * style.glowScale)
	glow.Name = "Afterglow"
	glow.Brightness = style.glowBrightness
	glow.LightEmission = 0.82
	glow.Color = ColorSequence.new(style.gold, profile.color)
	glow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
		NumberSequenceKeypoint.new(0.43, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	local wake: Beam? = nil
	if profile.wake > 0 then
		local vapor = streak(part, tip, tail, style.wakeColor, profile.width)
		vapor.Name = "Wake"
		vapor.Color = ColorSequence.new(style.wakeColor)
		vapor.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.48, 0.84),
			NumberSequenceKeypoint.new(1, 1),
		})
		vapor.Width1 = profile.wake
		vapor.LightEmission = 0
		wake = vapor
	end
	local tracer: Tracer = {
		player = player,
		root = root,
		weapon = weapon,
		projectile = projectile,
		part = part,
		tail = tail,
		beam = beam,
		glow = glow,
		aimed = aimed,
		wake = wake,
		shot = shot,
		offset = visualStart - projectile.position,
		age = 0,
		born = 0,
	}
	table.insert(tracers, tracer)
	return tracer
end

local function clearPlayerTracersAfter(player: Player, root: BasePart, shot: number)
	for index = #tracers, 1, -1 do
		local tracer = tracers[index]
		if tracer.player == player and tracer.root == root and tracer.shot > shot then
			tracer.part:Destroy()
			table.remove(tracers, index)
		end
	end
end

local random = Random.new()

-- Surface feedback is cosmetic. The HUD waits for server damage confirmation.
local function impact(tracer: Tracer, normal: Vector3, camera: Camera)
	local projectile = tracer.projectile
	local origin = projectile.position + normal * 0.025
	if (camera.CFrame.Position - origin).Magnitude > style.impactDistance then
		return
	end
	local material = projectile.impactMaterial
	local metal = material == Enum.Material.Metal
		or material == Enum.Material.DiamondPlate
		or material == Enum.Material.CorrodedMetal
	local wood = material == Enum.Material.Wood or material == Enum.Material.WoodPlanks
	local stone = material == Enum.Material.Concrete
		or material == Enum.Material.Brick
		or material == Enum.Material.Asphalt
		or material == Enum.Material.Rock
	local glass = material == Enum.Material.Glass
	local color = if wood then style.woodColor elseif glass then style.glassColor else style.chipColor
	local surface = projectile.impactPart
	if surface and (wood or glass or stone) then
		color = color:Lerp(surface.Color, style.surfaceTint)
	end
	local count = if tracer.weapon.pellets > 1 then 2 elseif metal then 7 else 4
	local incident = projectile.velocity.Unit
	local reflection = incident - normal * (2 * incident:Dot(normal))
	local pose = lookAlong(origin, normal)
	-- Spread the fan around the reflection so even two pellet fragments separate immediately.
	local sector = 2 * math.pi / count
	local phase = random:NextNumber(0, 2 * math.pi)
	for i = 1, count do
		if #fragments >= style.maxDebris then
			break
		end
		local hot = metal or (stone and i <= 2)
		local angle = phase + sector * (i + random:NextNumber(-style.impactSpread, style.impactSpread))
		local tangent = pose.RightVector * math.cos(angle) + pose.UpVector * math.sin(angle)
		local spray = reflection * (if hot then 1.25 else 0.4)
			+ normal * 0.35
			+ tangent * random:NextNumber(0.5, 1.5)
		local speed = if hot then random:NextNumber(18, 44) else random:NextNumber(6, 16)
		local width = if hot then style.sparkWidth else random:NextNumber(0.04, 0.095)
		local length = if hot then speed * 0.014 elseif wood then width * 3 else width * 1.4
		local center = origin + spray.Unit * (length * 0.5)
		local chip =
			makePart(getTracerFolder(), lookAlong(center, spray), Vector3.new(width, width, length), 0)
		chip.Name = if hot then "Spark" else "Chip"
		if hot then
			chip.Color = style.coreColor
		else
			chip.Material = Enum.Material.SmoothPlastic
			chip.Color = color
		end
		table.insert(fragments, {
			part = chip,
			origin = center,
			velocity = spray.Unit * speed,
			age = 0,
			lifetime = tuning.impactTime * random:NextNumber(style.minLifeFraction, 1),
			hot = hot,
		})
	end
end

local function updateFragments(dt: number)
	for index = #fragments, 1, -1 do
		local fragment = fragments[index]
		fragment.age += dt
		local t = fragment.age
		local progress = t / fragment.lifetime
		if progress >= 1 or not fragment.part.Parent then
			fragment.part:Destroy()
			table.remove(fragments, index)
			continue
		end
		local gravity = Vector3.new(0, -workspace.Gravity, 0)
		local position = fragment.origin + fragment.velocity * t + gravity * (0.5 * t * t)
		local velocity = fragment.velocity + gravity * t
		fragment.part.CFrame = lookAlong(position, velocity)
		fragment.part.Transparency = progress * progress
		if fragment.hot then
			fragment.part.Color = style.coreColor:Lerp(style.flashColor, progress)
		end
	end
end

-- Places the streak for this moment. False once it has faded out.
local function draw(tracer: Tracer, camera: Camera, justStopped: boolean): boolean
	local projectile = tracer.projectile
	local profile = style.profiles[tracer.weapon.name]
	-- A short leg can finish and fade between renders. Sample its last visible
	-- segment once without changing the true elapsed time or extending flight.
	local sample = tracer.age
	if justStopped and tracer.finishedAt then
		sample = math.min(sample, tracer.finishedAt + profile.trail * style.firstFadeLimit)
	end
	local head, tail, fade = TracerPath.segment(
		projectile.position,
		projectile.velocity,
		projectile.acceleration,
		tracer.offset,
		sample,
		tracer.finishedAt,
		profile.trail,
		style.muzzleBlend
	)
	if fade <= 0 then
		return false
	end

	-- Keep dimensions in world space. Perspective shortens end-on shots
	-- naturally and the dimmer outer glow disappears before the core.
	local distance = (head - camera.CFrame.Position).Magnitude
	local light = TracerPath.intensity(distance, style.halfDistance)
	local width = profile.width * (if tracer.aimed or tracer.weapon.pellets > 1 then 0.8 else 1)
	tracer.part.Position = head
	tracer.tail.Position = tail - head
	tracer.beam.Width0 = width * fade
	tracer.beam.Width1 = width * 0.06 * fade
	tracer.beam.Brightness = style.coreBrightness * light * fade
	tracer.glow.Width0 = width * style.glowScale * fade * light
	tracer.glow.Width1 = width * 0.25 * fade * light
	tracer.glow.Brightness = style.glowBrightness * light * light * fade
	if tracer.wake then
		tracer.wake.Width0 = width * light * fade
		tracer.wake.Width1 = profile.wake * fade * light
	end
	return true
end

-- The round went through portals this frame. Each leg behind it stays at its opening and fades there, and the live
-- tracer starts again at the exit, so no streak joins the two.
local function hop(tracer: Tracer, first: number, now: number, camera: Camera)
	local projectile = tracer.projectile
	for index = first, #projectile.crossings do
		local crossing = projectile.crossings[index]
		local frozen = table.clone(projectile)
		frozen.position, frozen.velocity = crossing.from, crossing.velocityIn
		local leg = spawnTracer(
			tracer.player,
			tracer.root,
			tracer.weapon,
			frozen,
			crossing.from,
			tracer.shot,
			tracer.aimed
		)
		leg.offset = tracer.offset
		leg.age = now - tracer.born
		leg.finishedAt = crossing.age - tracer.born
		if not draw(leg, camera, true) then
			leg.part:Destroy()
		end
		tracer.offset = Vector3.zero
		tracer.born = crossing.age
	end
	tracer.age = math.max(now - tracer.born, 1e-4)
end

local function updateTracers(dt: number, camera: Camera)
	local clamped = if dt == dt and dt > 0 then math.min(dt, MAX_DT) else 0
	if clamped == 0 then
		return
	end
	updateFragments(clamped)
	local placed = if #tracers > 0 then PortalRegistry.getPlaced() else {}
	for index = #tracers, 1, -1 do
		local tracer = tracers[index]
		if not tracer.part.Parent then
			table.remove(tracers, index)
			continue
		end
		local projectile = tracer.projectile
		local hopped = false
		local flying = tracer.finishedAt == nil
		if flying then
			local start = projectile.position
			local velocity = projectile.velocity
			local age, trips = projectile.age, #projectile.crossings
			local portals = PortalShots.open(tracer.player, placed)
			local finished = Ballistics.advance(projectile, tracer.weapon, clamped, portals)
			hopped = #projectile.crossings > trips
			if hopped then
				hop(tracer, trips + 1, age + clamped, camera)
			end
			if finished then
				-- After a trip the flight time comes from the projectile: the jump is not distance flown.
				tracer.finishedAt = if hopped
					then projectile.age - tracer.born
					else tracer.age + TracerPath.lastStep(
						start,
						projectile.position,
						velocity,
						projectile.velocity,
						clamped
					)
				local normal = projectile.impactNormal
				if normal then
					impact(tracer, normal, camera)
				end
			end
		end
		if not hopped then
			tracer.age += clamped
		end
		if not draw(tracer, camera, flying and tracer.finishedAt ~= nil) then
			tracer.part:Destroy()
			table.remove(tracers, index)
		end
	end
end

local function observe(
	player: Player,
	root: BasePart,
	weapon: Weapon,
	torso: BasePart?,
	camera: Camera,
	device: AudioDeviceOutput,
	muzzle: Vector3?,
	dt: number
)
	local state = shooters[player]
	local parent = if player == Players.LocalPlayer and torso then camera else root.Parent
	if
		not state
		or state.root ~= root
		or state.weapon ~= weapon
		or (state.model ~= nil) ~= (torso ~= nil)
		or (state.model ~= nil and state.model.Parent ~= parent)
		or (state.rightTarget ~= nil and state.rightTarget.Parent ~= torso)
	then
		if state then
			drop(state)
		end
		state = equip(root, weapon, device, torso ~= nil)
		shooters[player] = state
	end
	if not state then
		return
	end
	state.seen = true
	local shot: number = (weaponAttribute(root, "CombatShot") :: number?) or 0
	local direction: Vector3 = (weaponAttribute(root, "CombatShotDirection") :: Vector3?)
		or root.CFrame.LookVector
	if weapon.name == "Katana" then
		local guard = if weaponAttribute(root, "CombatGuard") == true then 1 else 0
		state.guard += math.clamp(guard - state.guard, -dt / 0.14, dt / 0.085)
		if shot > state.shot then
			local combo = weaponAttribute(root, "CombatCombo")
			state.combo = if type(combo) == "number" and combo >= 1 and combo <= 3 then combo else 1
			state.swingInterval = state.swingAge + dt
		end
		state.swingAge = if shot > state.shot
			then 0
			elseif shot < state.shot then math.huge
			else state.swingAge + dt
		Special.cut(state.model or camera:FindFirstChild("CombatViewmodel"), state.swingAge, state.combo)
	end
	if torso and state.model and state.muzzle then
		-- Held at the chest and turned to where they look, whatever the body is doing.
		local aim = weaponAttribute(root, "CombatAim")
		local facing = if typeof(aim) == "Vector3" and aim.Magnitude > 0.5
			then aim
			else root.CFrame.LookVector
		local clock = ReplicatedStorage:FindFirstChild("CombatClock")
		local now: number = if clock then (clock:GetAttribute("Time") :: number?) or time() else time()
		local reload = ((weaponAttribute(root, "CombatReloadUntil") or 0) - now) / weapon.reloadTime
		local drawing = ((weaponAttribute(root, "CombatEquipUntil") or 0) - now) / weapon.equipTime
		local firedAt = (weaponAttribute(root, "CombatNextFire") or 0) - 60 / weapon.rpm
		local kick = if shot > 0 then 1 - (now - firedAt) / avatar.kickDuration else 0
		local hold = Pose.hold(reload, drawing, kick, weaponAttribute(root, "CombatADS") == true)
		local kind, since, hitCombo = Special.reaction(root.Parent)
		local visible = if player == Players.LocalPlayer
			then camera:FindFirstChild("VisibleAvatar")
			else torso.Parent and torso.Parent:FindFirstChild("VisibleAvatar")
		local chest = visible and visible:FindFirstChild("UpperTorso")
		if kind == "Slash" and chest and chest:IsA("BasePart") then
			local rotation = Special.flinch(visible, chest, hitCombo, since)
			facing = rotation:VectorToWorldSpace(facing)
		end
		local origin = if chest and chest:IsA("BasePart") then chest.Position else torso.Position
		local frame = lookAlong(origin, facing)
		local mode = (root:GetAttribute("MoveState") :: string?) or "Idle"
		local normal = (root:GetAttribute("MoveRunNormal") :: Vector3?) or Vector3.zero
		local speed = if mode == "Sprint"
			then movement.SprintSpeed
			elseif mode == "WallRun" then movement.WallRunSpeed
			elseif mode == "Walk" then movement.WalkSpeed
			else 0
		local gait = WeaponMotion.step(
			state.gait,
			motionConfig,
			dt,
			mode,
			speed,
			root.AssemblyLinearVelocity.Y,
			normal:Dot(frame.RightVector),
			if weaponAttribute(root, "CombatADS") then 1 else 0,
			math.clamp(math.max(drawing, reload, kick, state.guard), 0, 1),
			1
		)
		local sway = CFrame.new(gait.x, gait.y, gait.z)
			* CFrame.Angles(math.rad(gait.pitch), math.rad(gait.yaw), math.rad(gait.roll))
		if weapon.name == "Katana" then
			state.model:PivotTo(
				frame
					* sway
					* Special.hold(
						state.swingAge,
						state.combo,
						drawing,
						state.swingInterval,
						Motion.ease(0, 1, state.guard),
						kind,
						since
					)
			)
		else
			state.model:PivotTo(frame * CFrame.new(tuning.hold.grip) * sway * hold)
		end
		muzzle = state.muzzle.WorldPosition
		local grip = state.model.PrimaryPart
		if grip then
			RemoteBody.reach(player, "Right", grip.Position, frame)
			if state.rightTarget then
				state.rightTarget.WorldPosition = grip.Position
			end
			local support = grip:FindFirstChild("Support") :: Attachment?
			local hand = if support then support.WorldPosition else nil
			if support and weapon.name == "RPG" then
				hand = Special.reload(
					grip,
					state.round,
					support,
					1 - math.clamp(reload, 0, 1),
					(weaponAttribute(root, "CombatAmmo") or 0) > 0
				)
			end
			local free = weapon.name ~= "Katana"
				and not weaponAttribute(root, "CombatADS")
				and reload <= 0
				and drawing <= 0
				and kick <= 0
			if free and mode == "Slide" then
				-- Brace the free arm behind the sliding hip until the weapon is needed.
				RemoteBody.reach(
					player,
					"Left",
					frame:PointToWorldSpace(Vector3.new(-1.25, -1.68, 0.52)),
					frame
				)
			elseif free and mode == "WallRun" and normal:Dot(frame.RightVector) > 0.5 then
				RemoteBody.reach(player, "Left", origin - normal * 2.2 + frame.LookVector * 0.85, frame)
			elseif hand then
				RemoteBody.reach(player, "Left", hand, frame)
			end
			if state.leftTarget and hand then
				state.leftTarget.WorldPosition = hand
			end
		end
	end
	-- Age only flashes shown on a previous render. While still lit, keep
	-- the jets on the moving barrel instead of leaving them in world space.
	local flash = state.burst
	if flash and flash.Parent then
		state.flashLeft -= dt
		if
			state.flashLeft <= 0
			or not muzzle
			or (flash.Position - muzzle).Magnitude > style.maxMuzzleOffset
		then
			flash:Destroy()
		else
			flash.Position = muzzle
		end
	end
	if shot < state.shot then
		-- Forget rejected shots so the same ID can play after reconciliation.
		state.shot = shot
		clearPlayerTracersAfter(player, root, shot)
		Special.reject(player, root, shot)
		if state.burst then
			state.burst:Destroy()
			state.burst = nil
			state.voice:Stop()
		end
		return
	elseif shot == state.shot then
		return
	end
	state.shot = shot
	if weapon.name == "Katana" then
		return
	end
	local visualStart = muzzle or camera.CFrame:PointToWorldSpace(Vector3.new(0.4, -0.35, -1))
	local character = player.Character
	if not character then
		return
	end
	local replicatedOrigin = weaponAttribute(root, "CombatShotOrigin")
	local head = character:FindFirstChild("Head")
	local origin = if typeof(replicatedOrigin) == "Vector3"
		then replicatedOrigin
		elseif head and head:IsA("BasePart") then head.Position
		elseif torso then root.Position
		else camera.CFrame.Position
	if (visualStart - origin).Magnitude > style.maxMuzzleOffset then
		visualStart = origin
	end
	local ads = weaponAttribute(root, "CombatShotADS") == true
	local rawBloom = weaponAttribute(root, "CombatShotBloom")
	local bloom: number? = if typeof(rawBloom) == "number" and rawBloom == rawBloom then rawBloom else nil
	local look = root.CFrame.LookVector
	local unitDirection = if direction.Magnitude > 1e-4
		then direction.Unit
		elseif look.Magnitude > 1e-4 then look.Unit
		else -Vector3.zAxis
	if weapon.name ~= "RPG" then
		fire(state, visualStart, unitDirection, ads and torso == nil, camera)
	end
	local projectiles = Ballistics.launch(character, origin, unitDirection, weapon, ads, shot, bloom)
	for _, projectile in projectiles do
		if weapon.name == "RPG" then
			Special.launch(
				player,
				root,
				shot,
				weapon,
				projectile,
				visualStart,
				getTracerFolder(),
				state.model or camera:FindFirstChild("CombatViewmodel")
			)
		else
			spawnTracer(player, root, weapon, projectile, visualStart, shot, ads and torso == nil)
		end
	end
end

-- `root` and `weapon` are this player's own, and nil while dead: the others are still drawn then.
function Effects.update(root: BasePart?, weapon: Weapon?, muzzle: Vector3?, dt: number)
	RemoteBody.update(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local device = audioOutput(camera)
	if root and weapon then
		local display = SoloView.active() and camera:FindFirstChild("VisibleAvatar")
		local chest = display and display:FindFirstChild("UpperTorso")
		local preview = if chest and chest:IsA("BasePart") then chest else nil
		observe(Players.LocalPlayer, root, weapon, preview, camera, device, muzzle, dt)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player == Players.LocalPlayer or not character or not character:IsDescendantOf(workspace) then
			continue
		end
		local other = character:FindFirstChild("HumanoidRootPart")
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if not other or not other:IsA("BasePart") or not torso or not torso:IsA("BasePart") then
			continue
		end
		local equipped = Combat.Weapons[(weaponAttribute(other, "CombatWeapon") :: number?) or 0]
		if equipped and ((other:GetAttribute("CombatHealth") :: number?) or 0) > 0 then
			observe(player, other, equipped, torso, camera, device, nil, dt)
		end
	end
	updateTracers(dt, camera)
	Special.update(math.clamp(dt, 0, MAX_DT))
	for player, state in shooters do
		if not state.seen then
			drop(state)
			shooters[player] = nil
		end
		state.seen = false
	end
end

function Effects.clear()
	Special.clear()
	for _, tracer in tracers do
		tracer.part:Destroy()
	end
	table.clear(tracers)
	table.clear(fragments)
	if tracerFolder then
		tracerFolder:Destroy()
		tracerFolder = nil
	end
	for _, state in shooters do
		drop(state)
	end
	table.clear(shooters)
	if listener then
		listener:Destroy()
		listener = nil
	end
	if output then
		output:Destroy()
		output = nil
	end
end

return Effects
