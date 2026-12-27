--!strict
-- What a gadget looks and sounds like: the grenade's trail and fuse, the blast,
-- and a barrier rising. Each client draws its own. The sounds are placeholders
-- made from the engine's built-in files.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local RING_PIECES = 40
local SPREAD = 0.22
local RISE = 0.15
-- The camera jolts within this many blast radii.
local KICK_REACH = 2.5
local KICK_ANGLE = math.rad(2.4)
local KICK_TIME = 0.35

-- Deeper than it looks on screen: neon and bloom push orange towards yellow.
local orange = Color3.fromRGB(255, 92, 14)
local ember = Color3.fromRGB(214, 52, 8)
local hot = Color3.fromRGB(255, 232, 190)
local dim = Color3.fromRGB(90, 40, 16)
local rubble = Color3.fromRGB(58, 52, 50)
local dust = Color3.fromRGB(148, 138, 128)

local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local TICK = "rbxasset://sounds/volume_slider.ogg"
local THUD = "rbxasset://sounds/action_jump_land.mp3"

local random = Random.new()

type Chip = {
	part: Part,
	from: Vector3,
	velocity: Vector3,
	gravity: number,
	drag: number,
	size: number,
	grow: number,
	transparency: number,
	life: number,
	age: number,
	spin: CFrame,
}
type Fuse = { lamp: BasePart, voice: AudioPlayer, since: number, lit: boolean }

local chips: { Chip } = {}
local fuses: { Fuse } = {}

-- Its own listener, so a blast is still heard from the death camera.
local output = Instance.new("AudioDeviceOutput")
output.Parent = SoundService
local listener: AudioListener? = nil

local function wire(source: Instance, target: Instance)
	local connection = Instance.new("Wire")
	connection.SourceInstance = source
	connection.TargetInstance = target
	connection.Parent = source
end

local function listen()
	local camera = workspace.CurrentCamera
	if not camera or (listener and listener.Parent == camera) then
		return
	end
	if listener then
		listener:Destroy()
	end
	local ears = Instance.new("AudioListener")
	ears.AudioInteractionGroup = "Gadgets"
	ears.Parent = camera
	wire(ears, output)
	listener = ears
end

local function voiceOn(parent: Instance, asset: string, volume: number, speed: number): AudioPlayer
	listen()
	local emitter = Instance.new("AudioEmitter")
	emitter.AudioInteractionGroup = "Gadgets"
	emitter.Parent = parent
	local voice = Instance.new("AudioPlayer")
	voice.Asset = asset
	voice.Volume = volume
	voice.PlaybackSpeed = speed
	voice.Parent = emitter
	wire(voice, emitter)
	return voice
end

local function cube(size: number, position: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = Vector3.one * size
	part.Position = position
	part.Parent = workspace.CurrentCamera
	return part
end

local function chip(part: Part, velocity: Vector3, gravity: number, drag: number, grow: number, life: number)
	table.insert(chips, {
		part = part,
		from = part.Position,
		velocity = velocity,
		gravity = gravity,
		drag = drag,
		size = part.Size.X,
		grow = grow,
		transparency = part.Transparency,
		life = life,
		age = 0,
		spin = CFrame.Angles(random:NextNumber(-3, 3), random:NextNumber(-3, 3), random:NextNumber(-3, 3)),
	})
end

local function upward(low: number): Vector3
	local angle = random:NextNumber(0, math.pi * 2)
	local rise = random:NextNumber(low, 1)
	local flat = math.sqrt(1 - rise * rise)
	return Vector3.new(math.cos(angle) * flat, rise, math.sin(angle) * flat)
end

-- A jolt of the view for anyone close. Undone before the camera next reads itself.
local kickAt = -math.huge
local kickStrength = 0
local before: CFrame? = nil
local after: CFrame? = nil

local function kick(center: Vector3, radius: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local near = 1 - (camera.CFrame.Position - center).Magnitude / (radius * KICK_REACH)
	if near > 0 then
		kickAt, kickStrength = os.clock(), math.min(1, near * 1.4)
	end
end

local function blast(marker: BasePart)
	local radius = marker:GetAttribute("Radius")
	if type(radius) ~= "number" then
		return
	end
	local center = marker.Position

	-- The flash: two crossed cubes, gone almost at once.
	for _, turn in { CFrame.identity, CFrame.Angles(math.pi / 4, math.pi / 4, 0) } do
		local core = cube(1.5, center + Vector3.yAxis, hot, Enum.Material.Neon)
		core.CFrame *= turn
		chip(core, Vector3.zero, 0, 0, radius * 0.3, 0.14)
	end
	for _ = 1, 16 do
		local fire = cube(
			random:NextNumber(0.9, 1.7),
			center,
			if random:NextNumber() < 0.5 then orange else ember,
			Enum.Material.Neon
		)
		chip(fire, upward(0.05) * random:NextNumber(18, 34), 0, 7, 0.4, random:NextNumber(0.2, 0.34))
	end
	for _ = 1, 22 do
		local piece = cube(random:NextNumber(0.25, 0.6), center, rubble, Enum.Material.SmoothPlastic)
		chip(piece, upward(0.25) * random:NextNumber(20, 42), 90, 1.5, 0.6, random:NextNumber(0.45, 0.8))
	end
	for _ = 1, 14 do
		local puff =
			cube(random:NextNumber(1, 1.8), center + Vector3.yAxis * 0.5, dust, Enum.Material.SmoothPlastic)
		puff.Transparency = 0.45
		chip(puff, upward(0.05) * random:NextNumber(12, 26), -4, 4, 2, random:NextNumber(0.6, 1))
	end
	-- The ring runs out to the blast's real reach.
	for index = 1, RING_PIECES do
		local angle = index / RING_PIECES * math.pi * 2
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local mark = cube(0.6, center + way, orange, Enum.Material.Neon)
		-- With this drag a piece covers about `speed / drag` studs.
		chip(mark, way * (radius - 1) / SPREAD, 0, 1 / SPREAD, 0.4, 0.45)
	end

	local anchor = cube(1, center, hot, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = orange
	light.Range = radius * 2
	light.Brightness = 4
	light.Parent = anchor
	voiceOn(anchor, BOOM, 1.6, 0.55):Play()
	task.delay(3, anchor.Destroy, anchor)
	task.spawn(function()
		for step = 1, 12 do
			task.wait(0.03)
			light.Brightness = 4 * (1 - step / 12)
		end
		light:Destroy()
	end)
	kick(center, radius)
end

local function thrown(model: Instance)
	local lamp = model:WaitForChild("Lamp", 1)
	if not lamp or not lamp:IsA("BasePart") then
		return
	end
	local high = Instance.new("Attachment")
	high.Position = Vector3.new(0, 0.1, 0)
	high.Parent = lamp
	local low = Instance.new("Attachment")
	low.Position = Vector3.new(0, -0.9, 0)
	low.Parent = lamp
	local trail = Instance.new("Trail")
	trail.Attachment0 = high
	trail.Attachment1 = low
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(orange, ember)
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.WidthScale = NumberSequence.new(1, 0.1)
	trail.LightEmission = 0.3
	trail.Lifetime = 0.22
	trail.Parent = lamp
	table.insert(
		fuses,
		{ lamp = lamp, voice = voiceOn(lamp, TICK, 0.9, 1.6), since = os.clock(), lit = false }
	)
end

-- The real wall is solid at once. A copy rises in its place for a moment.
local function rise(model: Model)
	if not model.Parent then
		return
	end
	local copy = model:Clone()
	local hidden: { BasePart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
			table.insert(hidden, part)
		end
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local home = model:GetPivot()
	copy:PivotTo(home - Vector3.yAxis * 4)
	copy.Parent = workspace.CurrentCamera
	local anchor = cube(1, home.Position, dust, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	voiceOn(anchor, THUD, 1.2, 0.7):Play()
	task.delay(2, anchor.Destroy, anchor)
	for index = -3, 3 do
		local foot = home:PointToWorldSpace(Vector3.new(index * 1.2, -1.8, 0))
		local puff = cube(0.7, foot, dust, Enum.Material.SmoothPlastic)
		puff.Transparency = 0.4
		chip(puff, home.LookVector * random:NextNumber(-6, 6) + Vector3.yAxis * 3, 8, 4, 1.8, 0.4)
	end
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - began) / RISE)
		copy:PivotTo(home - Vector3.yAxis * 4 * (1 - t) ^ 2)
		if t >= 1 then
			connection:Disconnect()
			copy:Destroy()
			for _, part in hidden do
				part.LocalTransparencyModifier = 0
			end
		end
	end)
end

local function added(child: Instance, fresh: boolean)
	if child.Name == "Blast" and child:IsA("BasePart") then
		-- The attribute and position arrive with the instance.
		blast(child)
	elseif child.Name == "Burst" then
		thrown(child)
	elseif child.Name == "Barrier" and child:IsA("Model") and fresh then
		task.defer(rise, child)
	end
end

local function watch(folder: Instance)
	if folder.Name ~= "Gadgets" or not folder:IsA("Folder") then
		return
	end
	folder.ChildAdded:Connect(function(child)
		added(child, true)
	end)
	for _, child in folder:GetChildren() do
		task.spawn(added, child, false)
	end
end

workspace.ChildAdded:Connect(watch)
for _, child in workspace:GetChildren() do
	watch(child)
end

local function step(dt: number)
	local now = os.clock()
	for index = #fuses, 1, -1 do
		local fuse = fuses[index]
		if not fuse.lamp.Parent then
			table.remove(fuses, index)
			continue
		end
		-- Faster as the fuse runs down.
		local age = now - fuse.since
		-- Just out of the hand it would fill the screen.
		local camera = workspace.CurrentCamera
		local tooClose = age < 0.15
			and camera ~= nil
			and (camera.CFrame.Position - fuse.lamp.Position).Magnitude < 5
		local model = fuse.lamp.Parent
		for _, part in if model then model:GetChildren() else {} do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if tooClose then 1 else 0
			end
		end
		local lit = math.floor(age * (3 + age * 4) * 2) % 2 == 0
		fuse.lamp.Color = if lit then orange else dim
		if lit and not fuse.lit then
			fuse.voice.TimePosition = 0
			fuse.voice:Play()
		end
		fuse.lit = lit
	end
	for index = #chips, 1, -1 do
		local piece = chips[index]
		piece.age += dt
		local t = piece.age / piece.life
		if t >= 1 or not piece.part.Parent then
			piece.part:Destroy()
			table.remove(chips, index)
			continue
		end
		local travelled = if piece.drag > 0
			then (1 - math.exp(-piece.drag * piece.age)) / piece.drag
			else piece.age
		local position = piece.from
			+ piece.velocity * travelled
			- Vector3.yAxis * (0.5 * piece.gravity * piece.age * piece.age)
		piece.part.Size = Vector3.one * piece.size * (1 + (piece.grow - 1) * t)
		piece.part.Transparency = piece.transparency + (1 - piece.transparency) * t * t
		piece.part.CFrame = CFrame.new(position)
			* (if piece.gravity > 0 then CFrame.new():Lerp(piece.spin, t) else CFrame.new())
	end
end

RunService.RenderStepped:Connect(step)

local function restore()
	local camera = workspace.CurrentCamera
	if camera and before and camera.CFrame == after then
		camera.CFrame = before
	end
	before, after = nil, nil
end

local function jolt()
	local camera = workspace.CurrentCamera
	local age = os.clock() - kickAt
	if not camera or age >= KICK_TIME or not Players.LocalPlayer then
		return
	end
	local amount = KICK_ANGLE * kickStrength * (1 - age / KICK_TIME) ^ 2
	before = camera.CFrame
	camera.CFrame *= CFrame.Angles(
		amount * math.cos(age * 55),
		amount * 0.4 * math.sin(age * 47),
		amount * 0.8 * math.sin(age * 38)
	)
	after = camera.CFrame
end

-- Outside the weapon's own unwind and recoil, so neither compounds the other.
RunService:BindToRenderStep("GadgetKickReset", Enum.RenderPriority.Camera.Value - 3, restore)
RunService:BindToRenderStep("GadgetKick", Enum.RenderPriority.Camera.Value + 4, jolt)
