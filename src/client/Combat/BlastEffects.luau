--!strict
-- The picture of a rocket or grenade blast: a hot core, a blocky fireball, sparks, chips, a short light and
-- a soft puff of smoke. Cosmetic only. Parts and emitters are pooled.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local style = require(ReplicatedStorage.Shared.Config.Blast)
local colors = style.colors

local BlastEffects = {}

type Kind = "Core" | "Fire" | "Spark" | "Chip"
type Piece = {
	part: Part,
	kind: Kind,
	from: Vector3,
	move: Vector3, -- a velocity, or for the fireball where it ends up from `from`
	turn: CFrame,
	size: number,
	life: number,
	color: Color3,
}
type Smoke = { anchor: Part, emitter: ParticleEmitter, light: PointLight }
type Blast = {
	age: number,
	pieces: { Piece },
	smoke: Smoke,
	puffs: number,
	bright: number,
}

local random = Random.new()
local live: { Blast } = {}
local freeParts: { Part } = {}
local freeSmoke: { Smoke } = {}
-- Particles under the camera are not drawn, so the smoke's anchors live in the world.
local smokeFolder = Instance.new("Folder")
smokeFolder.Name = "BlastSmoke"
smokeFolder.Parent = workspace

local function newPart(): Part
	local part = Instance.new("Part")
	part.Name = "BlastPiece"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function newSmoke(): Smoke
	local anchor = newPart()
	anchor.Name = "BlastSmoke"
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(colors.smoke, colors.soot)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(style.smoke.life * 0.75, style.smoke.life)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.LightInfluence = 0.1
	emitter.LightEmission = 0.05
	emitter.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color = colors.heat[3]
	light.Shadows = false
	light.Parent = anchor
	light.Brightness = 0
	anchor.Parent = smokeFolder
	return { anchor = anchor, emitter = emitter, light = light }
end

local function release(blast: Blast)
	for _, piece in blast.pieces do
		piece.part.Parent = nil
		table.insert(freeParts, piece.part)
	end
	blast.smoke.light.Brightness = 0
	table.insert(freeSmoke, blast.smoke)
end

local function upward(axis: Vector3, least: number): Vector3
	local way = random:NextUnitVector()
	local along = way:Dot(axis)
	if along < least then
		way += axis * (least - along) * 2
	end
	return way.Unit
end

-- `normal` points away from what was hit; `radius` is the blast's real reach.
function BlastEffects.spawn(kind: "rocket" | "grenade", position: Vector3, normal: Vector3, radius: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance > style.maxDistance then
		return
	end
	while #live >= style.maxBlasts do
		local old = table.remove(live, 1) :: Blast
		old.smoke.emitter:Clear()
		release(old)
	end
	local look = if kind == "rocket" then style.rocket else style.grenade
	local reach = radius * look.scale
	local near = math.clamp(distance / (radius * style.closeShare), style.closeLeast, 1)
	local share = if distance > style.thinDistance then 0.5 else 1
	local axis = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local center = position + axis * reach * 0.14

	local pieces: { Piece } = {}
	local function add(what: Kind, from: Vector3, move: Vector3, size: number, life: number, color: Color3)
		local part = table.remove(freeParts) or newPart()
		part.Material = if what == "Chip" then Enum.Material.SmoothPlastic else Enum.Material.Neon
		part.Color = color
		part.Transparency = 0
		part.Size = Vector3.one * 0.05
		part.CFrame = CFrame.new(from)
		part.Parent = camera
		local turn =
			CFrame.Angles(random:NextNumber(-3, 3), random:NextNumber(-3, 3), random:NextNumber(-3, 3))
		table.insert(pieces, {
			part = part,
			kind = what,
			from = from,
			move = move,
			turn = turn,
			size = size,
			life = life,
			color = color,
		})
	end

	for _ = 1, 2 do
		add("Core", center, Vector3.zero, reach * style.core.size * near, style.core.life, colors.core)
	end
	for index = 1, look.lobes do
		-- One in the middle and the rest round it: a few big shapes.
		local way = if index == 1 then Vector3.zero else upward(axis, 0.15)
		add(
			"Fire",
			center,
			way * reach * style.fire.spread * near,
			reach * style.fire.size * near * (if index == 1 then 1.15 else random:NextNumber(0.6, 0.95)),
			style.fire.life * random:NextNumber(0.8, 1.15),
			colors.heat[(index - 1) % #colors.heat + 1]
		)
	end
	for _ = 1, math.ceil(look.sparks * share) do
		add(
			"Spark",
			center,
			upward(axis, 0.05) * reach * style.spark.speed * random:NextNumber(0.6, 1.15),
			reach * style.spark.length * random:NextNumber(0.6, 1.2),
			style.spark.life * random:NextNumber(0.5, 1),
			colors.spark
		)
	end
	for _ = 1, math.ceil(look.chips * share) do
		add(
			"Chip",
			center,
			upward(axis, 0.3) * reach * style.chip.speed * random:NextNumber(0.6, 1.2),
			style.chip.size * look.scale * random:NextNumber(0.6, 1.4),
			style.chip.life * random:NextNumber(0.6, 1),
			colors.chip
		)
	end

	local smoke = table.remove(freeSmoke) or newSmoke()
	smoke.anchor.CFrame = CFrame.new(center)
	local size = reach * style.smoke.size * near
	smoke.emitter.Size = NumberSequence.new(size * 0.9, size * 1.9)
	smoke.emitter.Speed = NumberRange.new(reach * style.smoke.speed * 0.25, reach * style.smoke.speed)
	smoke.emitter.Acceleration = Vector3.yAxis * reach * 0.4
	smoke.light.Range = math.min(60, reach * style.light.range)
	smoke.light.Brightness = style.light.brightness
	table.insert(live, {
		age = 0,
		pieces = pieces,
		smoke = smoke,
		puffs = math.ceil(look.puffs * share),
		bright = style.light.brightness,
	})
end

local function draw(piece: Piece, age: number)
	local part = piece.part
	local t = age / piece.life
	if t >= 1 then
		part.Transparency = 1
		return
	end
	local ease = 1 - (1 - t) ^ 3
	if piece.kind == "Core" then
		part.Size = Vector3.one * piece.size * (0.7 + 0.6 * ease)
		part.CFrame = CFrame.new(piece.from) * piece.turn
		part.Transparency = t * t
	elseif piece.kind == "Fire" then
		-- Out fast, then the block shrinks to nothing: solid all the way, never a see-through pile.
		local shrink = math.clamp((t - 0.45) / 0.55, 0, 1)
		part.Size = Vector3.one * piece.size * (0.5 + 0.5 * ease) * (1 - shrink * shrink)
		part.CFrame = CFrame.new(piece.from + piece.move * ease) * piece.turn
		part.Color = piece.color:Lerp(colors.char, math.clamp((t - 0.35) / 0.65, 0, 1))
	else
		local spark = piece.kind == "Spark"
		local drag = if spark then style.spark.drag else style.chip.drag
		local gravity = if spark then style.spark.gravity else style.chip.gravity
		local travelled = (1 - math.exp(-drag * age)) / drag
		local position = piece.from + piece.move * travelled - Vector3.yAxis * 0.5 * gravity * age * age
		if spark then
			local way = piece.move * math.exp(-drag * age) - Vector3.yAxis * gravity * age
			local width = style.spark.width * (1 - t)
			part.Size = Vector3.new(width, width, math.max(0.05, piece.size * (1 - t * t)))
			part.CFrame = CFrame.lookAt(position, position + way)
		else
			part.Size = Vector3.one * piece.size * (1 - t * t * t)
			part.CFrame = CFrame.new(position):Lerp(CFrame.new(position) * piece.turn, t)
		end
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	for index = #live, 1, -1 do
		local blast = live[index]
		-- The first frame drawn is the blast's first instant.
		blast.age += dt
		local age = blast.age
		for _, piece in blast.pieces do
			draw(piece, age)
		end
		if blast.puffs > 0 and age >= style.smoke.delay then
			blast.smoke.emitter:Emit(blast.puffs)
			blast.puffs = 0
		end
		local left = math.max(0, 1 - age / style.light.life)
		blast.smoke.light.Brightness = blast.bright * left * left
		if age >= style.smoke.delay + style.smoke.life + 0.05 and age >= style.chip.life then
			table.remove(live, index)
			release(blast)
		end
	end
end)

return BlastEffects
