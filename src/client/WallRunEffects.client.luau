--!strict
-- Chips, sparks and sound where a runner touches a wall. Reads predicted attributes only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Traversal = require(ReplicatedStorage.Simulation.Traversal)
local config = require(ReplicatedStorage.Shared.Config.WallRunEffects)

type Bit = {
	part: Part,
	velocity: Vector3,
	born: number,
	life: number,
	size: number,
	gravity: number,
	group: number,
	-- Share of the camera's own movement this bit keeps up with.
	carry: number,
}
type Runner = {
	root: BasePart,
	state: string,
	stateAt: number,
	normal: Vector3,
	travelled: number,
	group: number,
	startedAt: number,
	loop: AudioPlayer?,
	sounds: { Instance },
}

type Near = { player: Player, root: BasePart, distance: number }

local random = Random.new()
local folder = Instance.new("Folder")
folder.Name = "WallRunEffects"
folder.Parent = workspace

local bits: { Bit } = {}
local nextBit = 0
local groups = 0
local lastEye: Vector3? = nil
local runners: { [Player]: Runner } = {}
local device: AudioDeviceOutput? = nil

local function bit(): Bit
	if #bits < config.Pool then
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		local made: Bit = {
			part = part,
			velocity = Vector3.zero,
			born = 0,
			life = 0,
			size = 0,
			gravity = 0,
			group = 0,
			carry = 0,
		}
		table.insert(bits, made)
		return made
	end
	nextBit = nextBit % config.Pool + 1
	return bits[nextBit]
end

local function spawnBit(
	group: number,
	position: Vector3,
	velocity: Vector3,
	size: number,
	color: Color3,
	neon: boolean,
	life: number,
	gravity: number
): Bit
	local b = bit()
	b.velocity, b.born, b.life = velocity, os.clock(), life
	b.size, b.gravity, b.group, b.carry = size, gravity, group, 0
	b.part.Size = Vector3.one * size
	b.part.CFrame = CFrame.new(position)
	b.part.Color = color
	b.part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	b.part.Transparency = 0
	b.part.Parent = folder
	return b
end

local function burst(
	group: number,
	position: Vector3,
	along: Vector3,
	chips: number,
	sparks: number,
	speed: number
)
	for i = 1, chips + sparks do
		local spark = i > chips
		local scatter = random:NextUnitVector() * speed * (if spark then 1 else 0.6)
		spawnBit(
			group,
			position,
			along * speed * 0.6 + scatter,
			if spark then 0.1 else random:NextNumber(config.ChipSize.Min, config.ChipSize.Max),
			if spark then config.SparkColor else config.ChipColor,
			spark,
			config.Life * random:NextNumber(0.7, 1),
			config.Gravity
		)
	end
end

local function cancel(group: number)
	for _, b in bits do
		if b.group == group then
			b.part.Parent = nil
		end
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function contact(root: BasePart, normal: Vector3): Vector3?
	if normal.Magnitude < 0.5 then
		return nil
	end
	local exclude: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local hit = Traversal.Surface(root.Position, -normal.Unit * config.ContactRay, exclude)
	return if hit then hit.Position + normal.Unit * 0.15 else nil
end

-- The runner's own bits sit low at the side of the view and keep pace, clear of the crosshair.
local function ownSpot(root: BasePart, normal: Vector3, along: Vector3): (Vector3?, Vector3, number)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, Vector3.zero, 1
	end
	local view = camera.CFrame
	local out = normal.Unit
	local eye = view.Position
	local exclude: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local right = view.RightVector:Dot(out) < 0
	local from = Vector3.new(root.Position.X, eye.Y - config.OwnBelowEye, root.Position.Z)
	local hit = Traversal.Surface(from + along * config.OwnAhead, -out * config.ContactRay, exclude)
	-- On the right a wall point low in the view is behind the weapon, so always use the view spot.
	if hit and not right then
		local spot = hit.Position + out * 0.15
		local screen, seen = camera:WorldToViewportPoint(spot)
		local size = camera.ViewportSize
		if
			seen and (math.abs(screen.X / size.X - 0.5) > 0.17 or math.abs(screen.Y / size.Y - 0.5) > 0.17)
		then
			return spot, out, 1
		end
	end
	local side = if right then 1 else -1
	local spot = view:PointToWorldSpace(
		if right
			then Vector3.new(config.OwnRightSide, -config.OwnRightDown, -config.OwnRightAhead)
			else Vector3.new(-config.OwnViewSide, -config.OwnViewDown, -config.OwnViewAhead)
	)
	-- Keep them this side of the wall. Pulled in along the eye's line, they stay at the same place on screen.
	local line = spot - eye
	local blocked = workspace:Raycast(eye, line, params)
	-- Shrunk by as much as they came closer, so they look no bigger.
	local scale = 1
	if blocked then
		local pulled = math.max(0.5, blocked.Distance - 0.4)
		spot = eye + line.Unit * pulled
		scale = math.min(1, pulled / line.Magnitude)
	end
	return spot, view.RightVector * -side, scale
end

local function ownBurst(
	group: number,
	root: BasePart,
	normal: Vector3,
	along: Vector3,
	chips: number,
	sparks: number,
	color: Color3
)
	local spot, away, scale = ownSpot(root, normal, along)
	if not spot then
		return
	end
	for i = 1, chips + sparks do
		local spark = i > chips
		-- Riding with the camera holds them in view however the run climbs or the kick throws.
		local made = spawnBit(
			group,
			spot + random:NextUnitVector() * 0.3 * scale,
			(away * random:NextNumber(0, 3) + random:NextUnitVector() * (if spark then 4 else 2)) * scale,
			(if spark then 0.14 else random:NextNumber(config.ChipSize.Min, config.ChipSize.Max)) * scale,
			if spark then config.SparkColor else color,
			spark,
			config.OwnLife * random:NextNumber(0.8, 1),
			config.OwnGravity * scale
		)
		-- The same for how far they fall behind the camera, or close ones rush the eye.
		made.carry = 1 - (1 - config.OwnCarry) * scale
	end
end

local function wire(source: Instance, target: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = source
end

local function voice(runner: Runner, asset: string, mine: boolean): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Parent = runner.root
	if mine then
		local output: AudioDeviceOutput = device or Instance.new("AudioDeviceOutput")
		output.Parent = SoundService
		device = output
		wire(player, output)
	else
		local emitter = Instance.new("AudioEmitter")
		emitter.AudioInteractionGroup = "Combat"
		emitter.Parent = runner.root
		wire(player, emitter)
		table.insert(runner.sounds, emitter)
	end
	table.insert(runner.sounds, player)
	return player
end

-- A short sound that cleans up after itself. An empty id is silent.
local function once(runner: Runner, asset: string, mine: boolean, volume: number, chain: number)
	if asset == "" then
		return
	end
	local sound = voice(runner, asset, mine)
	-- Others get an emitter of their own per sound, so it goes with the sound.
	local emitter = if mine then nil else runner.sounds[#runner.sounds - 1]
	sound.Volume = volume
	sound.PlaybackSpeed = 1 + config.KickPitchStep * math.clamp(chain, 0, config.KickPitchSteps)
	sound:Play()
	sound.Ended:Once(function()
		local made: { Instance } = { sound }
		if emitter then
			table.insert(made, emitter)
		end
		for _, part in made do
			local index = table.find(runner.sounds, part)
			if index then
				table.remove(runner.sounds, index)
				part:Destroy()
			end
		end
	end)
end

local function forget(player: Player)
	local runner = runners[player]
	if runner then
		for _, sound in runner.sounds do
			sound:Destroy()
		end
		runners[player] = nil
	end
end

local function follow(player: Player, root: BasePart, mine: boolean, dt: number)
	local state = root:GetAttribute("MoveState")
	local stateAt = root:GetAttribute("MoveStateAt")
	local normal = root:GetAttribute("MoveRunNormal")
	if type(state) ~= "string" or type(stateAt) ~= "number" or typeof(normal) ~= "Vector3" then
		return
	end
	local runner = runners[player]
	if not runner or runner.root ~= root then
		forget(player)
		runners[player] = {
			root = root,
			state = state,
			stateAt = stateAt,
			normal = normal,
			travelled = 0,
			group = 0,
			startedAt = 0,
			loop = nil,
			sounds = {},
		}
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local along = if flat.Magnitude > 1 then flat.Unit else Vector3.zero
	local entered = state ~= runner.state or stateAt ~= runner.stateAt
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local chainValue = humanoid and humanoid:GetAttribute("MoveWallChain")
	local chain = if type(chainValue) == "number" then chainValue else 0

	-- A correction that takes the state back right away takes the effect with it.
	if entered and stateAt < runner.stateAt and os.clock() - runner.startedAt <= config.RollbackWindow then
		cancel(runner.group)
	elseif state == "WallRun" and (entered or normal:Dot(runner.normal) < 0.9) then
		local position = contact(root, normal)
		if position then
			groups += 1
			runner.group, runner.startedAt, runner.travelled = groups, os.clock(), 0
			once(runner, config.ContactAsset, mine, config.ContactVolume, chain)
			if mine then
				ownBurst(
					groups,
					root,
					normal,
					along,
					config.ContactChips,
					config.ContactSparks,
					config.ChipColor
				)
			end
		end
	elseif state == "WallJump" and entered then
		local last = root:GetAttribute("MoveLastWallNormal")
		if typeof(last) == "Vector3" then
			local position = contact(root, last) or (if mine then root.Position else nil)
			if position then
				groups += 1
				runner.group, runner.startedAt = groups, os.clock()
				if mine then
					ownBurst(groups, root, last, along, config.KickChips, 3, config.ChipColor)
				else
					burst(groups, position, -along, config.KickChips, 0, 14)
					spawnBit(
						groups,
						position,
						Vector3.zero,
						config.FlashSize,
						config.SparkColor,
						true,
						config.FlashTime,
						0
					)
				end
				once(runner, config.KickAsset, mine, config.KickVolume, chain - 1)
			end
		end
	elseif state == "WallRun" then
		runner.travelled += flat.Magnitude * dt
		if runner.travelled >= config.PuffSpacing then
			runner.travelled -= config.PuffSpacing
			once(runner, config.StepAsset, mine, config.StepVolume, chain)
			local position = contact(root, normal)
			if mine then
				ownBurst(runner.group, root, normal, along, config.PuffChips, 1, config.DustColor)
			elseif position then
				local foot = position - Vector3.yAxis * 2
				for _ = 1, config.PuffChips do
					spawnBit(
						runner.group,
						foot,
						normal * random:NextNumber(1, 4) - along * 3 + Vector3.yAxis * random:NextNumber(0, 3),
						random:NextNumber(config.ChipSize.Min, config.ChipSize.Max),
						config.DustColor,
						false,
						config.Life,
						config.Gravity * 0.3
					)
				end
			end
		end
	end

	if config.RunLoopAsset ~= "" then
		local loop: AudioPlayer = runner.loop or voice(runner, config.RunLoopAsset, mine)
		if not runner.loop then
			loop.Looping = true
			loop.Volume = 0
			runner.loop = loop
		end
		local running = state == "WallRun"
		local rate = config.LoopVolume / (if running then config.LoopIn else config.LoopOut)
		local goal = if running then config.LoopVolume else 0
		loop.Volume += math.clamp(goal - loop.Volume, -rate * dt, rate * dt)
		loop.PlaybackSpeed = math.clamp(0.9 + 0.25 * (flat.Magnitude - 30) / 22, 0.85, 1.2)
		if running and not loop.IsPlaying then
			loop:Play()
		elseif not running and loop.Volume <= 0 then
			loop:Stop()
		end
	end

	runner.state, runner.stateAt, runner.normal = state, stateAt, normal
end

local function step(dt: number)
	local localPlayer = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	if not localPlayer or not camera then
		return
	end
	local near: { Near } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		if player == localPlayer then
			follow(player, root, true, dt)
		else
			local distance = (root.Position - camera.CFrame.Position).Magnitude
			if distance <= config.OtherRange then
				table.insert(near, { player = player, root = root, distance = distance })
			end
		end
	end
	table.sort(near, function(a: Near, b: Near)
		return a.distance < b.distance
	end)
	for i = 1, math.min(#near, config.OtherCount) do
		follow(near[i].player, near[i].root, false, dt)
	end

	local now = os.clock()
	local eye = camera.CFrame.Position
	local moved = eye - (lastEye or eye)
	lastEye = eye
	for _, b in bits do
		if not b.part.Parent then
			continue
		end
		local age = (now - b.born) / b.life
		if age >= 1 then
			b.part.Parent = nil
			continue
		end
		b.velocity -= Vector3.yAxis * b.gravity * dt
		b.part.Position += b.velocity * dt + moved * b.carry
		b.part.Size = Vector3.one * b.size * (1 - age * age)
		b.part.Transparency = age * age
	end
end

Players.PlayerRemoving:Connect(forget)
local connection = RunService.RenderStepped:Connect(step)
script.Destroying:Connect(function()
	connection:Disconnect()
	for player in table.clone(runners) do
		forget(player)
	end
	folder:Destroy()
end)
