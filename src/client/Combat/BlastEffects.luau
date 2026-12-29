--!strict
-- The picture of a rocket or grenade blast: a hot core and a blocky fireball for the punch, then soft fire
-- that turns into rising smoke, with sparks, chips and a short light. Cosmetic only. Parts and emitters are
-- pooled.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local style = require(ReplicatedStorage.Shared.Config.Blast)
local colors = style.colors

local BlastEffects = {}

type Kind = "Core" | "Pop" | "Fire" | "Spark" | "Chip"
type Piece = {
	part: Part,
	kind: Kind,
	from: Vector3,
	move: Vector3, -- a velocity, or for the fireball where it ends up from `from`
	turn: CFrame,
	size: number,
	life: number,
	color: Color3,
	tone: { Color3 }?, -- a fireball block's colours as it cools
	shrink: { number }?, -- when a fireball block starts to shrink and when it is gone
	veil: number, -- its least transparency
}
type Smoke = {
	anchor: Part,
	emitter: ParticleEmitter,
	flame: ParticleEmitter,
	blaze: ParticleEmitter,
	lamp: Attachment,
	light: PointLight,
}
type Blast = {
	age: number,
	pieces: { Piece },
	smoke: Smoke,
	puffs: number,
	blazes: number,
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
	-- Thickest just after the fire, then thinning, so it never stands as a screen.
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.2, 0.12),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(style.smoke.life * 0.9, style.smoke.life)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.LightInfluence = 0.15
	emitter.LightEmission = 0
	emitter.Parent = anchor
	local flame = Instance.new("ParticleEmitter")
	flame.Enabled = false
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new(colors.flame)
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	flame.Lifetime = NumberRange.new(style.flame.life * 0.6, style.flame.life)
	flame.Rotation = NumberRange.new(0, 360)
	flame.SpreadAngle = Vector2.new(180, 180)
	flame.Drag = 6
	flame.LightInfluence = 0
	flame.LightEmission = 0.6
	flame.Parent = anchor
	-- The soft fire that takes over from the blocks.
	local blaze = Instance.new("ParticleEmitter")
	blaze.Enabled = false
	blaze.Texture = "rbxasset://textures/particles/smoke_main.dds"
	blaze.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors.flame),
		ColorSequenceKeypoint.new(0.5, colors.ember),
		ColorSequenceKeypoint.new(1, colors.soot),
	})
	blaze.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.25, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	blaze.Lifetime = NumberRange.new(style.blaze.life * 0.75, style.blaze.life)
	blaze.Rotation = NumberRange.new(0, 360)
	blaze.RotSpeed = NumberRange.new(-60, 60)
	blaze.SpreadAngle = Vector2.new(180, 180)
	blaze.Drag = 5
	blaze.LightInfluence = 0
	blaze.LightEmission = 0.5
	blaze.Parent = anchor
	-- The light stands between the fireball and the viewer, so the faces they see are shaded by it.
	local lamp = Instance.new("Attachment")
	lamp.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color = colors.light
	light.Shadows = false
	light.Brightness = 0
	light.Parent = lamp
	anchor.Parent = smokeFolder
	return { anchor = anchor, emitter = emitter, flame = flame, blaze = blaze, lamp = lamp, light = light }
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
		old.smoke.flame:Clear()
		old.smoke.blaze:Clear()
		release(old)
	end
	local look = if kind == "rocket" then style.rocket else style.grenade
	local reach = radius * look.scale
	local near = math.clamp((distance - style.closeFrom) / (radius * style.closeShare), style.closeLeast, 1)
	local share = if distance > style.thinDistance then 0.5 else 1
	local axis = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local center = position + axis * reach * 0.2 * near
	-- The cloud is laid out as this viewer sees it: hot in front, dark round the edge.
	local toward = camera.CFrame.Position - center
	toward = if toward.Magnitude > 0.01 then toward.Unit else axis
	local side = toward:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else camera.CFrame.RightVector
	local rise = side:Cross(toward).Unit
	-- One lean for the whole blast, with a little give per block, so it reads as one mass rather than dice.
	local lean =
		CFrame.Angles(random:NextNumber(-0.7, 0.7), random:NextNumber(-3, 3), random:NextNumber(-0.7, 0.7))
	local close = math.clamp((style.closeVeil - near) / (style.closeVeil - style.closeLeast), 0, 1)
	local veil = style.closeSeeThrough * close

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
			tone = nil,
			shrink = nil,
			veil = 0,
		})
	end

	for index = 1, 3 do
		local spread = (side * (index - 2) + rise * random:NextNumber(-0.6, 0.6)) * reach * 0.07 * near
		add(
			"Core",
			center + toward * reach * 0.14 * near,
			spread,
			reach * style.core.size * near * (if index == 2 then 1 else 0.72),
			style.core.life,
			colors.core
		)
	end
	-- Small orange blocks over the white of the first instant, so it never reads as one flat shape.
	local popTurn = random:NextNumber(0, 2 * math.pi)
	for index = 1, style.pop.count do
		local angle = popTurn + index / style.pop.count * 2 * math.pi
		local way = side * math.cos(angle) + rise * math.sin(angle)
		add(
			"Pop",
			center + (way * style.pop.out + toward * style.pop.front) * reach * near,
			way * reach * near * style.pop.out,
			reach * style.pop.size * near * random:NextNumber(0.7, 1.3),
			style.pop.life,
			if index % 2 == 0 then colors.pop else colors.popDeep
		)
	end
	for layer, ring in style.fire do
		local count = math.ceil(look.blocks[layer] * share)
		local turned = random:NextNumber(0, 2 * math.pi)
		for index = 1, count do
			local angle = turned + (index + random:NextNumber(-0.22, 0.22)) / count * 2 * math.pi
			-- The first hot block sits in the middle.
			local out = if layer == 1 and index == 1 then 0 else ring.out * random:NextNumber(0.82, 1.18)
			local way = (side * math.cos(angle) + rise * math.sin(angle)) * out
				+ toward * (ring.front + random:NextNumber(-0.06, 0.06))
			-- One small glowing block, set back among the lit ones, so their faces break up its outline.
			local glows = ring.glow and index == 1 and near >= 0.35
			if glows then
				way = toward * ring.front * 0.4
			end
			-- Nothing sinks far into what was hit.
			local sunk = way:Dot(axis) + 0.12
			if sunk < 0 then
				way -= axis * sunk
			end
			local tone = ring.tones[(index - 1) % #ring.tones + 1]
			add(
				"Fire",
				center,
				way * reach * near,
				reach * ring.size * near * (if glows then 0.75 else random:NextNumber(0.66, 1.34)),
				ring.life * random:NextNumber(0.85, 1.12),
				tone[1]
			)
			local piece = pieces[#pieces]
			piece.tone = tone
			piece.shrink = ring.shrink
			piece.veil = veil
			piece.turn = lean
				* CFrame.Angles(
					random:NextNumber(-0.22, 0.22),
					random:NextNumber(-0.22, 0.22),
					random:NextNumber(-0.22, 0.22)
				)
			if not glows then
				piece.part.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	for _ = 1, math.ceil(look.sparks * share) do
		add(
			"Spark",
			center,
			upward(axis, 0.05) * reach * near * style.spark.speed * random:NextNumber(0.6, 1.15),
			reach * near * style.spark.length * random:NextNumber(0.6, 1.2),
			style.spark.life * random:NextNumber(0.5, 1),
			colors.spark
		)
	end
	for _ = 1, math.ceil(look.chips * share) do
		add(
			"Chip",
			center,
			upward(axis, 0.3) * reach * near * style.chip.speed * random:NextNumber(0.6, 1.2),
			style.chip.size * look.scale * near * random:NextNumber(0.6, 1.4),
			style.chip.life * random:NextNumber(0.6, 1),
			colors.chip
		)
	end

	local smoke = table.remove(freeSmoke) or newSmoke()
	smoke.anchor.CFrame = CFrame.new(center)
	local size = reach * style.smoke.size * near
	smoke.emitter.Size = NumberSequence.new(size, size * 2.4)
	smoke.emitter.ZOffset = reach * 0.1 * near
	local blaze = reach * style.blaze.size * near
	smoke.blaze.Size = NumberSequence.new(blaze, blaze * 1.7)
	smoke.blaze.Speed = NumberRange.new(reach * style.blaze.speed * 0.3, reach * style.blaze.speed * near)
	smoke.blaze.Acceleration = Vector3.yAxis * reach * 0.6
	smoke.blaze.ZOffset = reach * 0.1 * near
	smoke.emitter.Speed = NumberRange.new(reach * style.smoke.speed * 0.25, reach * style.smoke.speed)
	smoke.emitter.Acceleration = Vector3.yAxis * reach * style.smoke.rise
	local flame = reach * style.flame.size * near
	smoke.flame.Size = NumberSequence.new(flame, flame * 1.5)
	smoke.flame.Speed =
		NumberRange.new(reach * style.flame.speed * 0.4 * near, reach * style.flame.speed * near)
	smoke.flame.ZOffset = reach * 0.12 * near
	smoke.lamp.Position = (toward * 0.5 + rise * 0.25) * reach * near
	smoke.light.Range = math.min(60, reach * style.light.range)
	smoke.light.Brightness = 0
	table.insert(live, {
		age = 0,
		pieces = pieces,
		smoke = smoke,
		puffs = math.ceil(look.puffs * share),
		blazes = math.ceil(look.blazes * share),
		bright = style.light.brightness,
	})
	smoke.flame:Emit(math.ceil(look.flames * share))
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
		part.CFrame = CFrame.new(piece.from + piece.move * ease) * piece.turn
		part.Transparency = t * t
	elseif piece.kind == "Pop" then
		part.Size = Vector3.one * piece.size * (1 - t * t)
		part.CFrame = CFrame.new(piece.from + piece.move * ease) * piece.turn
	elseif piece.kind == "Fire" then
		local tone = piece.tone :: { Color3 }
		-- Out fast and slowing, then quickly shrunk to nothing: the blocks are only the punch.
		local burst = 1 - (1 - t) ^ 4
		local window = piece.shrink :: { number }
		local gone = math.clamp((age - window[1]) / (window[2] - window[1]), 0, 1)
		part.Size = Vector3.one * piece.size * (0.4 + 0.6 * burst) * (1 - gone * gone * (3 - 2 * gone))
		part.CFrame = CFrame.new(piece.from + piece.move * (0.25 + 0.75 * burst)) * piece.turn
		part.Color = if t < 0.45
			then tone[1]:Lerp(tone[2], t / 0.45)
			else tone[2]:Lerp(tone[3], math.min(1, (t - 0.45) / 0.45))
		part.Transparency = if gone >= 1 then 1 else piece.veil
	else
		local spark = piece.kind == "Spark"
		local drag = if spark then style.spark.drag else style.chip.drag
		local gravity = if spark then style.spark.gravity else style.chip.gravity
		local travelled = (1 - math.exp(-drag * age)) / drag
		local position = piece.from + piece.move * travelled - Vector3.yAxis * 0.5 * gravity * age * age
		if spark then
			local way = piece.move * math.exp(-drag * age) - Vector3.yAxis * gravity * age
			local width = math.min(style.spark.width, piece.size * 0.12) * (1 - t)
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
		if blast.blazes > 0 and age >= style.blaze.delay then
			blast.smoke.blaze:Emit(blast.blazes)
			blast.blazes = 0
		end
		if blast.puffs > 0 and age >= style.smoke.delay then
			blast.smoke.emitter:Emit(blast.puffs)
			blast.puffs = 0
		end
		local left = math.max(0, 1 - age / style.light.life)
		local ramp = math.min(1, age / style.light.rise)
		blast.smoke.light.Brightness = blast.bright * ramp * left * left
		if age >= style.smoke.delay + style.smoke.life + 0.05 and age >= style.chip.life then
			table.remove(live, index)
			release(blast)
		end
	end
end)

return BlastEffects
