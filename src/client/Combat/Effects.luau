--!strict
local weaponAttribute = require(script.Parent.WeaponAttributes)
-- Cosmetics only. Each observer keeps one reusable voice per streamed shooter.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Ballistics = require(ReplicatedStorage.Simulation.Combat.Ballistics)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
type Weapon = Combat.Weapon
type Projectile = Ballistics.Projectile
local style = require(ReplicatedStorage.Shared.Config.Tracers)
local tuning = Combat.Effects
local Effects = {}

local MAX_DT = 0.25
type Shooter = {
	root: BasePart,
	weapon: Weapon,
	container: Folder,
	model: Model?,
	muzzle: Attachment?,
	voice: AudioPlayer,
	shot: number,
	burst: Folder?,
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
	tail: Attachment,
	beam: Beam,
	finishedAt: number?,
}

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

local function equip(root: BasePart, weapon: Weapon, device: AudioDeviceOutput, remote: boolean): Shooter?
	local model: Model? = nil
	local muzzle: Attachment? = nil
	if remote then
		local template = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name .. "_greybox")
		if not template or not template:IsA("Model") then
			return nil
		end
		local clone = template:Clone()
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
		model.Parent = container
	end
	local voice = Instance.new("AudioPlayer")
	voice.Asset = "rbxasset://sounds/impact_explosion_03.mp3"
	voice.PlaybackSpeed = tuning.pitch[weapon.name]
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
		voice = voice,
		shot = (weaponAttribute(root, "CombatShot") :: number?) or 0,
		seen = true,
	}
end

local function makePart(
	parent: Instance,
	pose: CFrame,
	size: Vector3,
	transparency: number,
	ball: boolean
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = style.flashColor
	part.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
	part.Transparency = transparency
	part.Size = size
	part.CFrame = pose
	part.Parent = parent
	return part
end

local function fire(state: Shooter, start: Vector3, direction: Vector3)
	local burst = Instance.new("Folder")
	burst.Name = "MuzzleFlash"
	burst.Parent = state.container
	state.burst = burst
	Debris:AddItem(burst, tuning.flashTime)
	local scale = style.width[state.weapon.name] * 3
	local pose = lookAlong(start, direction)
	local flash = makePart(burst, pose, Vector3.one * scale, 0.1, true)
	flash.Color = style.coreColor
	local light = Instance.new("PointLight")
	light.Color = style.flashColor
	light.Range = 7
	light.Brightness = 1.2
	light.Parent = flash
	for i = 1, 3 do
		local angle = i * (2 * math.pi / 3) + state.shot
		local axis = pose * CFrame.Angles(0, 0, angle) * CFrame.Angles(0.28, 0, 0)
		makePart(
			burst,
			axis * CFrame.new(0, 0, -scale),
			Vector3.new(scale * 0.25, scale * 0.25, scale * 2),
			0.27,
			false
		)
	end
	state.voice.TimePosition = 0
	state.voice:Play()
end

local function spawnTracer(
	player: Player,
	root: BasePart,
	weapon: Weapon,
	projectile: Projectile,
	visualStart: Vector3,
	shot: number
)
	local width = style.width[weapon.name]
	local part = makePart(getTracerFolder(), CFrame.new(visualStart), Vector3.one * width, 0, true)
	part.Name = "Tracer"
	part.Color = style.coreColor
	local tip = Instance.new("Attachment")
	tip.Parent = part
	local tail = Instance.new("Attachment")
	tail.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = tip
	beam.Attachment1 = tail
	beam.FaceCamera = true
	beam.LightEmission = 0.68
	beam.LightInfluence = 0
	beam.Segments = 4
	beam.Color = ColorSequence.new(style.coreColor, style.tailColor)
	beam.Transparency = NumberSequence.new(0.03, 1)
	beam.Width0 = width
	beam.Width1 = width * 0.4
	beam.Parent = part
	table.insert(tracers, {
		player = player,
		root = root,
		weapon = weapon,
		projectile = projectile,
		part = part,
		tail = tail,
		beam = beam,
		shot = shot,
		offset = visualStart - projectile.position,
		age = 0,
	})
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

-- Client-side sparks indicate a surface crossing. The HUD waits for server damage confirmation.
local function impact(tracer: Tracer, normal: Vector3)
	local pose = lookAlong(tracer.projectile.position, normal)
	local sparks = Instance.new("Folder")
	sparks.Name = "Impact"
	sparks.Parent = getTracerFolder()
	Debris:AddItem(sparks, tuning.impactTime)
	local size = style.width[tracer.weapon.name] * 3
	makePart(sparks, pose, Vector3.one * size, 0.16, true)
	for i = 1, 3 do
		local angle = tracer.shot + i * (2 * math.pi / 3)
		local ray = pose * CFrame.Angles(0, 0, angle) * CFrame.Angles(1.1, 0, 0)
		local length = size * i
		makePart(sparks, ray * CFrame.new(0, 0, -length * 0.5), Vector3.new(0.04, 0.04, length), 0.2, false)
	end
end

local function updateTracers(dt: number, camera: Camera)
	local clamped = if dt == dt and dt > 0 then math.min(dt, MAX_DT) else 0
	if clamped == 0 then
		return
	end
	for index = #tracers, 1, -1 do
		local tracer = tracers[index]
		if not tracer.part.Parent then
			table.remove(tracers, index)
			continue
		end

		local projectile = tracer.projectile
		local finished = tracer.finishedAt
		if finished then
			tracer.age += clamped
			if tracer.age - finished >= style.trailTime then
				tracer.part:Destroy()
				table.remove(tracers, index)
				continue
			end
		else
			local reachedEnd = Ballistics.advance(projectile, tracer.weapon, clamped)
			tracer.age += clamped
			if reachedEnd then
				tracer.finishedAt = tracer.age
			end
			local normal = projectile.impactNormal
			if normal then
				impact(tracer, normal)
			end
		end

		-- Keep an equal duration of flight in view across frame rates. At contact
		-- the head stops on the surface and the remaining tail catches up.
		local elapsed = tracer.finishedAt or tracer.age
		local flightTime = math.min(elapsed, projectile.traveled / math.max(1, projectile.velocity.Magnitude))
		local duration = math.min(flightTime, style.trailTime - (tracer.age - elapsed))
		local blend = if tracer.finishedAt then 0 else math.max(0, 1 - flightTime / style.muzzleBlend)
		local head = projectile.position + tracer.offset * blend
		local tailBlend = math.max(0, 1 - (flightTime - duration) / style.muzzleBlend)
		if tracer.finishedAt then
			tailBlend *= 1 - (tracer.age - elapsed) / style.trailTime
		end
		local delta = projectile.velocity * duration - projectile.acceleration * (0.5 * duration * duration)
		local tail = projectile.position - delta + tracer.offset * tailBlend
		local distance = (head - camera.CFrame.Position).Magnitude
		local width =
			math.clamp(distance * style.widthPerStud, style.width[tracer.weapon.name], style.maxWidth)
		tracer.part.Position = head
		tracer.part.Size = Vector3.one * width
		tracer.tail.Position = tail - head
		tracer.beam.Width0 = width
		tracer.beam.Width1 = width * 0.4
		tracer.part.Transparency = (tracer.age - elapsed) / style.trailTime
	end
end

local function observe(
	player: Player,
	root: BasePart,
	weapon: Weapon,
	hand: BasePart?,
	camera: Camera,
	device: AudioDeviceOutput,
	muzzle: Vector3?
)
	local state = shooters[player]
	if not state or state.root ~= root or state.weapon ~= weapon then
		if state then
			state.container:Destroy()
		end
		state = equip(root, weapon, device, hand ~= nil)
		shooters[player] = state
	end
	if not state then
		return
	end
	state.seen = true
	local shot: number = (weaponAttribute(root, "CombatShot") :: number?) or 0
	local direction: Vector3 = (weaponAttribute(root, "CombatShotDirection") :: Vector3?)
		or root.CFrame.LookVector
	if hand and state.model and state.muzzle then
		-- The shot direction is only replicated on fire. Follow the body between bursts.
		if shot == state.shot and not (state.burst and state.burst.Parent) then
			direction = root.CFrame.LookVector
		end
		state.model:PivotTo(lookAlong(hand.Position, direction))
		muzzle = state.muzzle.WorldPosition
	end
	if shot < state.shot then
		-- Forget rejected shots so the same ID can play after reconciliation.
		state.shot = shot
		clearPlayerTracersAfter(player, root, shot)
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
	local visualStart = if hand and muzzle
		then muzzle
		else muzzle or camera.CFrame:PointToWorldSpace(Vector3.new(0.4, -0.35, -1))
	local character = player.Character
	if not character then
		return
	end
	local replicatedOrigin = weaponAttribute(root, "CombatShotOrigin")
	local head = character:FindFirstChild("Head")
	local origin = if typeof(replicatedOrigin) == "Vector3"
		then replicatedOrigin
		elseif head and head:IsA("BasePart") then head.Position
		elseif hand then root.Position
		else camera.CFrame.Position
	local ads = weaponAttribute(root, "CombatShotADS") == true
	local rawBloom = weaponAttribute(root, "CombatShotBloom")
	local bloom: number? = if typeof(rawBloom) == "number" and rawBloom == rawBloom then rawBloom else nil
	local look = root.CFrame.LookVector
	local unitDirection = if direction.Magnitude > 1e-4
		then direction.Unit
		elseif look.Magnitude > 1e-4 then look.Unit
		else -Vector3.zAxis
	fire(state, visualStart, unitDirection)
	local projectiles = Ballistics.launch(character, origin, unitDirection, weapon, ads, shot, bloom)
	for _, projectile in projectiles do
		spawnTracer(player, root, weapon, projectile, visualStart, shot)
	end
end

function Effects.update(root: BasePart, weapon: Weapon, muzzle: Vector3?, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	updateTracers(dt, camera)
	local device = audioOutput(camera)
	observe(Players.LocalPlayer, root, weapon, nil, camera, device, muzzle)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player == Players.LocalPlayer or not character or not character:IsDescendantOf(workspace) then
			continue
		end
		local other = character:FindFirstChild("HumanoidRootPart")
		local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
		if not other or not other:IsA("BasePart") or not hand or not hand:IsA("BasePart") then
			continue
		end
		local equipped = Combat.Weapons[(weaponAttribute(other, "CombatWeapon") :: number?) or 0]
		if equipped and ((other:GetAttribute("CombatHealth") :: number?) or 0) > 0 then
			observe(player, other, equipped, hand, camera, device, nil)
		end
	end
	for player, state in shooters do
		if not state.seen then
			state.container:Destroy()
			shooters[player] = nil
		end
		state.seen = false
	end
end

function Effects.clear()
	for _, tracer in tracers do
		tracer.part:Destroy()
	end
	table.clear(tracers)
	if tracerFolder then
		tracerFolder:Destroy()
		tracerFolder = nil
	end
	for _, state in shooters do
		state.container:Destroy()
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
