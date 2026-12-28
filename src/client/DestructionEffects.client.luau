-- What destruction looks like beyond the real chunks: dust, sparks and crumbs that fade. Cosmetic only: every
-- part made here is local, anchored and moved by hand. Also limits how many falling chunks are predicted.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Destruction"))
local Flight = require(Shared:WaitForChild("Destruction"):WaitForChild("Debris"))
local Remotes = require(Shared:WaitForChild("Destruction"):WaitForChild("Remotes"))

type Debris = {
	part: BasePart,
	velocity: Vector3,
	spin: Vector3,
	floor: number,
	age: number,
}

local debris: { Debris } = {}
local spare: { BasePart } = {} -- parts of faded debris, used again

local folder = Instance.new("Folder")
folder.Name = "DestructionEffects"
folder.Parent = workspace

local function colorOf(mat: string): Color3
	local inner = (Config.materials[mat] or Config.defaultMaterial).inner
	if inner then
		return Color3.fromRGB(inner[1], inner[2], inner[3])
	end
	return Color3.fromRGB(120, 124, 136)
end

local function floorBelow(position: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position, Vector3.new(0, -200, 0), params)
	return if hit then hit.Position.Y else position.Y - 40
end

local function retire(index: number)
	local part = (table.remove(debris, index) :: Debris).part
	part.Parent = nil
	table.insert(spare, part)
end

local function chip(
	position: Vector3,
	size: Vector3,
	color: Color3,
	random: Random,
	velocity: Vector3,
	floor: number
)
	while #debris >= Config.maxDebris do
		retire(1)
	end
	local part = table.remove(spare)
	if not part then
		local made = Instance.new("Part")
		made.Anchored, made.CastShadow = true, false
		made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
		made.Material = Enum.Material.Concrete
		part = made
	end
	local new = part :: BasePart
	new.Size, new.Color, new.Transparency = size, color, 0
	new.CFrame = CFrame.new(position)
	new.Parent = folder
	table.insert(debris, {
		part = new,
		velocity = velocity,
		spin = random:NextUnitVector() * random:NextNumber(2, 8),
		floor = floor,
		age = 0,
	})
end

local function burst(random: Random, speed: number): Vector3
	return random:NextUnitVector() * speed * random:NextNumber(0.4, 1) + Vector3.yAxis * speed * 0.6
end

-- Splinters of a landing chunk: flat and uneven, thrown low and outwards from where it hit.
local function splinters(position: Vector3, mat: string, speed: number, volume: number, random: Random)
	local force = math.clamp(speed / Config.shatter.fullSpeed, 0, 1)
	local count = math.ceil(Config.chipsPerLanding * force * math.clamp((volume / 1000) ^ 0.5, 0.15, 1.5))
	local floor = floorBelow(position + Vector3.yAxis)
	local color = colorOf(mat)
	for _ = 1, count do
		local angle = random:NextNumber(0, math.pi * 2)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local size =
			Vector3.new(random:NextNumber(0.3, 1.1), random:NextNumber(0.2, 0.5), random:NextNumber(0.3, 0.9))
		chip(
			position + out * random:NextNumber(0, volume ^ (1 / 3) / 2) + Vector3.yAxis * 0.5,
			size,
			color:Lerp(Color3.new(), random:NextNumber(0, 0.3)),
			random,
			out * random:NextNumber(6, 26) * force + Vector3.yAxis * random:NextNumber(8, 26) * force,
			floor
		)
	end
end

local function dust(position: Vector3, size: number, count: number)
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * math.max(size, 1)
	anchor.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(1, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(Color3.fromRGB(150, 146, 150))
	emitter.Size = NumberSequence.new(size * 0.4, size)
	-- Thin, so a fight behind the dust still reads.
	emitter.Transparency = NumberSequence.new(0.6, 1)
	emitter.LightInfluence = 1
	emitter.Parent = anchor
	anchor.Parent = folder
	emitter:Emit(count)
	task.delay(2, function()
		anchor:Destroy()
	end)
end

local function crumbs(position: Vector3, size: Vector3, mat: string, random: Random)
	local half = size / 2
	for _ = 1, math.clamp(math.floor(size.Magnitude), 1, 6) do
		local offset = Vector3.new(
			random:NextNumber(-half.X, half.X),
			random:NextNumber(-half.Y, half.Y),
			random:NextNumber(-half.Z, half.Z)
		)
		local side = Vector3.one * random:NextNumber(0.5, 1.2)
		local at = position + offset
		chip(at, side, colorOf(mat), random, burst(random, 10), floorBelow(at))
	end
end

-- Rubble on its way to where the server lays it down: a local block on the same path, gone when it lands.
type Toss = {
	part: BasePart,
	from: Vector3,
	to: Vector3,
	rise: number,
	spin: Vector3,
	yaw: number,
	age: number,
}
local tosses: { Toss } = {}
local function toss(piece: any, random: Random)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Material, part.MaterialVariant, part.Color = piece.material, piece.variant, piece.color
	part.Size = piece.size
	part.CFrame = CFrame.new(piece.from)
	part.Parent = folder
	table.insert(tosses, {
		part = part,
		from = piece.from,
		to = piece.to,
		rise = piece.rise,
		spin = random:NextUnitVector() * random:NextNumber(3, 7),
		yaw = piece.yaw,
		age = 0,
	})
end

local function moveTosses(delta: number)
	for i = #tosses, 1, -1 do
		local t = tosses[i]
		t.age += delta
		local flight = Flight.flight(t.from.Y, t.to.Y, t.rise, Config.gravity)
		local done = t.age / flight.seconds
		if done >= 1 then
			t.part:Destroy()
			table.remove(tosses, i)
			continue
		end
		local at = t.from:Lerp(t.to, done)
		local y = Flight.height(t.from.Y, flight, Config.gravity, t.age)
		-- Tumbles, and lands flat at the angle it will lie at.
		local left = t.spin * (flight.seconds - t.age)
		t.part.CFrame = CFrame.new(at.X, y, at.Z)
			* CFrame.Angles(0, t.yaw, 0)
			* CFrame.Angles(left.X, left.Y, left.Z)
	end
end

-- A lying piece over the limit goes by fading, never popping.
type Fade = { parts: { BasePart }, seconds: number, age: number }
local fades: { Fade } = {}
local function moveFades(delta: number)
	for i = #fades, 1, -1 do
		local f = fades[i]
		f.age += delta
		for _, part in f.parts do
			part.LocalTransparencyModifier = math.clamp(f.age / f.seconds, 0, 1)
		end
		if f.age >= f.seconds + 1 then
			table.remove(fades, i)
		end
	end
end

local event = ReplicatedStorage:WaitForChild(Remotes.folder):WaitForChild(Remotes.event) :: RemoteEvent
event.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "hit" then
		local random = Random.new(data.seed)
		local mats: { string } = data.mats
		if #mats == 0 then
			return
		end
		dust(data.position, data.radius, 10)
		local floor = floorBelow(data.position)
		for i = 1, math.floor(data.radius * 3) do
			local mat = mats[(i - 1) % #mats + 1]
			local size = Vector3.new(
				random:NextNumber(0.3, 1.3),
				random:NextNumber(0.2, 0.7),
				random:NextNumber(0.3, 1)
			)
			chip(data.position, size, colorOf(mat), random, burst(random, 22), floor)
		end
	elseif kind == "deflect" then
		-- Glances off: a few thin pale sparks, no dust and no broken chips.
		local random = Random.new(data.seed)
		local floor = floorBelow(data.position)
		for _ = 1, 5 do
			local size = Vector3.new(0.12, 0.12, random:NextNumber(0.6, 1.2))
			chip(data.position, size, Color3.fromRGB(235, 230, 215), random, burst(random, 34), floor)
		end
	elseif kind == "crumbs" then
		crumbs(data.position, data.size, data.mat, Random.new(data.seed))
	elseif kind == "impact" then
		dust(data.position, math.clamp(data.size, 3, 10), 14)
		if data.volume then
			splinters(data.position, data.mat, data.speed, data.volume, Random.new(data.seed))
		end
	elseif kind == "toss" then
		local random = Random.new(#tosses + 1)
		for _, piece in data.pieces do
			toss(piece, random)
		end
	elseif kind == "fade" then
		local parts = {}
		if data.model then -- nil when it has not streamed in
			for _, part in data.model:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(parts, part)
				end
			end
		end
		table.insert(fades, { parts = parts, seconds = data.seconds, age = 0 })
	elseif kind == "reset" then
		for _, t in tosses do
			t.part:Destroy()
		end
		table.clear(tosses)
		table.clear(fades)
		for i = #debris, 1, -1 do
			retire(i)
		end
	end
end)

-- Predicting a whole collapse is too costly: only the nearest moving chunks are, the rest come from the server.
local turnedOff: { [BasePart]: boolean } = {}
local function limitPrediction()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local moving: { BasePart } = {}
	for _, model in CollectionService:GetTagged("RubbleChunk") do
		local root = if model:IsA("Model") then model.PrimaryPart else nil
		if root and model:GetAttribute("Moving") then
			table.insert(moving, root)
		end
	end
	local at = camera.CFrame.Position
	table.sort(moving, function(a: BasePart, b: BasePart)
		return (a.Position - at).Magnitude < (b.Position - at).Magnitude
	end)
	local off: { [BasePart]: boolean } = {}
	for i = Config.maxPredicted + 1, #moving do
		off[moving[i]] = true
	end
	for part in off do
		-- Only what the engine is predicting can be turned off (it warns otherwise).
		if not turnedOff[part] and RunService:GetPredictionStatus(part) == Enum.PredictionStatus.None then
			off[part] = nil
		elseif not turnedOff[part] then
			pcall(function()
				RunService:SetPredictionMode(part, Enum.PredictionMode.Off)
			end)
		end
	end
	for part in turnedOff do
		if not off[part] and part.Parent then
			pcall(function()
				RunService:SetPredictionMode(part, Enum.PredictionMode.Automatic)
			end)
		end
	end
	turnedOff = off
end

local sincePrediction = 0
RunService.PreRender:Connect(function(delta: number)
	delta = math.min(delta, 0.05)
	sincePrediction += delta
	if sincePrediction >= 0.25 then
		sincePrediction = 0
		limitPrediction()
	end
	moveTosses(delta)
	moveFades(delta)
	for i = #debris, 1, -1 do
		local d = debris[i]
		d.age += delta
		if d.age >= Config.debrisSeconds then
			retire(i)
			continue
		end
		local rest = d.floor + d.part.Size.Y / 2
		if d.velocity ~= Vector3.zero then
			d.velocity -= Vector3.yAxis * Config.gravity * delta
			local position = d.part.Position + d.velocity * delta
			local turn = d.spin * delta
			d.part.CFrame = CFrame.new(position)
				* CFrame.Angles(turn.X, turn.Y, turn.Z)
				* d.part.CFrame.Rotation
			if position.Y <= rest and d.velocity.Y < 0 then
				d.velocity = Vector3.zero
				d.part.Position = Vector3.new(position.X, rest, position.Z)
			end
		end
		local left = Config.debrisSeconds - d.age
		if left < Config.debrisFade then
			d.part.Transparency = 1 - left / Config.debrisFade
		end
	end
end)
