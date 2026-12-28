--!strict
-- Cosmetic prediction only. A local rocket never breaks terrain or starts a blast.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Simulation.Combat.Ballistics)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local KatanaPose = require(script.Parent.KatanaPose)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalShots = require(ReplicatedStorage.Shared.PortalShots)
local RPGPose = require(script.Parent.RPGPose)

local Special = {}
local hot = Color3.fromRGB(255, 235, 170)
local fire = Color3.fromRGB(255, 107, 32)
local smoke = Color3.fromRGB(103, 103, 111)
local steel = Color3.fromRGB(46, 55, 65)
local edge = Color3.fromRGB(101, 241, 229)
local random = Random.new()

local function along(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAlong(pos, dir, if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
end

local function block(parent: Instance, frame: CFrame, size: Vector3, color: Color3, lit: boolean): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanTouch, p.CanCollide, p.CanQuery, p.CastShadow = false, false, false, false
	p.CFrame, p.Size, p.Color = frame, size, color
	p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function ribbon(
	part: BasePart,
	start: Vector3,
	finish: Vector3,
	tint: Color3,
	duration: number,
	opacity: number
): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = start, finish
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(tint)
	trail.Lifetime = duration
	trail.LightEmission = 0.7
	trail.LightInfluence = 0
	trail.Transparency = NumberSequence.new(1 - opacity, 1)
	trail.WidthScale = NumberSequence.new(1, 0.16)
	trail.MinLength = 0.025
	trail.Parent = part
	return trail
end

type Reaction = { kind: string, started: number, combo: number }
local reactions: { [Instance]: Reaction } = {}
local REACTION_LIFE = 0.45
function Special.reaction(character: Instance?): (string?, number, number)
	local response = character and reactions[character]
	if response then
		local age = os.clock() - response.started
		if age < REACTION_LIFE then
			return response.kind, age, response.combo
		end
	end
	return nil, math.huge, 0
end

-- Only displace the visual rig. RemoteBody rebuilds this pose from FK each
-- frame, so neither the root nor any simulated hit box is affected.
local upper = {
	UpperTorso = true,
	Head = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
} :: { [string]: boolean }
function Special.flinch(body: Instance?, chest: BasePart, combo: number, age: number): CFrame
	if not body or age >= 0.29 then
		return CFrame.identity
	end
	local t = age / 0.29
	local impulse = 6.75 * t * (1 - t) ^ 2
	local side = if combo == 2 then -1 else 1
	local push = if combo == 3 then 1.25 else 1
	local twist = CFrame.Angles(0.112 * impulse * push, side * 0.11 * impulse, side * 0.09 * impulse)
	local waist = chest.CFrame * CFrame.new(0, -0.58, 0)
	local transform = waist * twist * waist:Inverse()
	for _, child in body:GetChildren() do
		if child:IsA("BasePart") and upper[child.Name] then
			child.CFrame = transform * child.CFrame
		elseif child:IsA("Accessory") then
			local handle = child:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChild("AccessoryWeld")
			local mount = if weld and weld:IsA("Weld") then weld.Part1 else nil
			if handle and handle:IsA("BasePart") and mount and upper[mount.Name] then
				handle.CFrame = transform * handle.CFrame
			end
		end
	end
	return transform.Rotation
end

-- Use the same arc as the first-person sword, translated from eye height to the chest.
function Special.hold(
	age: number,
	combo: number,
	drawing: number,
	previousInterval: number,
	guard: number,
	kind: string?,
	since: number
): CFrame
	local grip = KatanaPose.pose(
		age,
		combo,
		0,
		previousInterval,
		guard,
		if kind == "Parry" then since else math.huge,
		if kind == "Landed" then since else math.huge
	)
	local lower = math.clamp(drawing, 0, 1)
	local recoil = if kind == "Deflected" then math.sin(math.pi * math.min(1, since / 0.23)) else 0
	return CFrame.new(-0.18, 0.56 - lower * 0.45, 0.32 + recoil * 0.24)
		* grip
		* CFrame.Angles(0.30 * recoil - 0.76 * lower, 0, 0)
end

-- Ribbons are bound to the blade so their direction follows the actual cut.
local finishingEdge = ColorSequence.new(Color3.fromRGB(237, 255, 241), edge)
local normalEdge = ColorSequence.new(edge)
function Special.cut(model: Instance?, age: number, combo: number)
	if not model then
		return
	end
	local grip = model:FindFirstChild("Grip")
	if not grip or not grip:IsA("BasePart") then
		return
	end
	local tip = grip:FindFirstChild("Muzzle")
	if not tip or not tip:IsA("Attachment") then
		return
	end
	local finisher = combo == 3
	local active = age >= 0.045 and age < (if finisher then 0.275 else 0.235)
	local glint = grip:FindFirstChild("CutEdge") :: Trail?
	local veil = grip:FindFirstChild("CutVeil") :: Trail?
	if not active then
		if glint then
			glint.Enabled = false
		end
		if veil then
			veil.Enabled = false
		end
		return
	end
	if glint and veil and glint.Enabled then
		return
	end
	local point = tip.Position
	local tipTrail = glint or ribbon(grip, point * 0.952, point, edge, 0.084, 0.76)
	local bladeTrail = veil or ribbon(grip, point * 0.51, point * 0.952, edge, 0.067, 0.21)
	tipTrail.Name, bladeTrail.Name = "CutEdge", "CutVeil"
	tipTrail:Clear()
	bladeTrail:Clear()
	tipTrail.Color = if finisher then finishingEdge else normalEdge
	tipTrail.Lifetime = if finisher then 0.112 else 0.084
	bladeTrail.Lifetime = if finisher then 0.082 else 0.067
	tipTrail.MaxLength, bladeTrail.MaxLength = 7, 7
	tipTrail.Enabled, bladeTrail.Enabled = true, true
end

-- Capture grip-local mount points both before and after the proxy is
-- replaced by the streamed Sculta mesh.
function Special.mount(model: Model, parts: { [BasePart]: CFrame })
	local grip = model.PrimaryPart
	if not grip then
		return
	end
	table.clear(parts)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Motion") == "Magazine" then
			parts[part] = grip.CFrame:ToObjectSpace(part.CFrame)
		end
	end
end

function Special.reload(
	grip: BasePart,
	parts: { [BasePart]: CFrame },
	support: Attachment,
	phase: number,
	loaded: boolean
): Vector3
	local pin = grip:FindFirstChild("MagGrip")
	if not pin or not pin:IsA("Attachment") then
		return support.WorldPosition
	end
	local _, round, reach, _, hidden = RPGPose.reload(phase, loaded, pin.CFrame)
	local pose = grip.CFrame * round
	for part, offset in parts do
		part.CFrame = pose * offset
		part.LocalTransparencyModifier = if hidden then 1 else 0
	end
	return support.WorldPosition:Lerp(pose * pin.Position, reach)
end

type Rocket = {
	player: Player,
	root: BasePart,
	shot: number,
	projectile: Ballistics.Projectile,
	weapon: Combat.Weapon,
	model: Model,
	flame: Trail,
	vapor: Trail,
	offset: Vector3,
}
type Flare = {
	part: Part,
	start: Vector3,
	velocity: Vector3,
	age: number,
	life: number,
	size: Vector3,
	smoke: boolean,
	light: PointLight?,
}
local rockets: { Rocket } = {}
local debris: { Flare } = {}
local detonated: { [Player]: { root: Instance?, shot: number } } = {}
local MAX_DEBRIS = 120

local function lamp(part: Part, radius: number, intensity: number): PointLight
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = radius, intensity, fire
	light.Parent = part
	return light
end

-- Confirmed contacts only. A slash fans along the blade path while a parry
-- spits a warm radial burst. Neither effect occludes the full target.
local function contact(kind: string, pos: Vector3, target: Model?, combo: number, attacker: Player?)
	local parry = kind == "Parry"
	if not parry and kind ~= "Slash" then
		return
	end
	local started = os.clock()
	if target then
		reactions[target] = { kind = kind, started = started, combo = combo }
	end
	local character = attacker and attacker.Character
	if character then
		reactions[character] =
			{ kind = if parry then "Deflected" else "Landed", started = started, combo = combo }
	end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - pos).Magnitude > 165 then
		return
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local facing = if root and root:IsA("BasePart") then root.CFrame.LookVector else camera.CFrame.LookVector
	local frame = along(pos, facing)
	local tangent = if combo == 3
		then -frame.RightVector
		else (frame.RightVector + frame.UpVector * 0.68).Unit * (if combo == 2 then 1 else -1)
	local count = if parry then 13 elseif combo == 3 then 10 else 7
	for index = 1, count do
		if #debris >= MAX_DEBRIS then
			break
		end
		local angle = 2 * math.pi * index / count + random:NextNumber(-0.13, 0.13)
		local fan = frame.RightVector * math.cos(angle) + frame.UpVector * math.sin(angle)
		local dir = if parry
			then (fan - facing * random:NextNumber(0.04, 0.4)).Unit
			else (tangent * (if index % 3 == 0 then -1 else 1) + fan * 0.46 - facing * 0.22).Unit
		local size = if index == 1
			then Vector3.new(0.054, 0.054, 1.12)
			else Vector3.new(0.031, 0.031, random:NextNumber(0.16, 0.52))
		local tint = if index == 1
			then Color3.fromRGB(255, 255, 244)
			elseif parry then (if index % 2 == 0 then fire else hot)
			else edge
		local start = pos + dir * 0.12
		local part = block(camera, along(start, dir), size, tint, true)
		part.Name = if parry then "ParrySpark" else "StrikeSpark"
		if index == 1 and parry then
			lamp(part, 4, 1.5)
		end
		table.insert(debris, {
			part = part,
			start = start,
			velocity = dir * random:NextNumber(9, if parry then 29 else 20),
			age = 0,
			life = random:NextNumber(0.11, if parry then 0.24 else 0.18),
			size = size,
			smoke = false,
		})
	end
end

function Special.launch(
	player: Player,
	root: BasePart,
	shot: number,
	weapon: Combat.Weapon,
	p: Ballistics.Projectile,
	muzzle: Vector3,
	folder: Folder,
	launcher: Instance?
)
	local previous = detonated[player]
	if previous and previous.root == root and previous.shot >= shot then
		return
	end
	local model = Instance.new("Model")
	model.Name = "RocketFlight"
	-- The rocket nose is the same geometry the player just inserted.
	local round = launcher and launcher:FindFirstChild("ScultaMagazine")
	if round and round:IsA("MeshPart") then
		local head = round:Clone()
		head.LocalTransparencyModifier = 0
		head.CFrame = CFrame.identity
		head.Parent = model
		model.PrimaryPart = head
		block(model, CFrame.new(0, 0, 0.42), Vector3.new(0.25, 0.25, 0.32), steel, false)
	else
		model.PrimaryPart = block(model, CFrame.identity, Vector3.new(0.27, 0.27, 1.12), steel, false)
		block(model, CFrame.new(0, 0, -0.58), Vector3.new(0.175, 0.175, 0.24), fire, false)
	end
	for i = 0, 3 do
		block(
			model,
			CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 0.17, 0.38),
			Vector3.new(0.045, 0.24, 0.36),
			steel,
			false
		)
	end
	local motor = block(model, CFrame.new(0, 0, 0.69), Vector3.new(0.225, 0.225, 0.34), hot, true)
	lamp(motor, 5, 1.65)
	model:PivotTo(along(muzzle, p.velocity.Unit))
	local flame = ribbon(motor, Vector3.yAxis * 0.17, -Vector3.yAxis * 0.17, fire, 0.064, 0.9)
	flame.FaceCamera = true
	flame.Color = ColorSequence.new(hot, fire)
	local vapor = ribbon(motor, Vector3.yAxis * 0.22, -Vector3.yAxis * 0.22, smoke, 0.20, 0.42)
	vapor.FaceCamera = true
	vapor.LightEmission = 0
	vapor.WidthScale = NumberSequence.new(0.7, 2.25)
	model.Parent = folder
	table.insert(rockets, {
		player = player,
		root = root,
		shot = shot,
		projectile = p,
		weapon = weapon,
		model = model,
		flame = flame,
		vapor = vapor,
		offset = muzzle - p.position,
	})
end

function Special.reject(player: Player, root: BasePart, shot: number)
	for i = #rockets, 1, -1 do
		local r = rockets[i]
		if r.player == player and r.root == root and r.shot > shot then
			r.model:Destroy()
			table.remove(rockets, i)
		end
	end
end

local function blast(pos: Vector3, normal: Vector3, player: Player, shot: number)
	local character = player and player.Character
	if player then
		detonated[player] =
			{ root = if character then character:FindFirstChild("HumanoidRootPart") else nil, shot = shot }
	end
	for i = #rockets, 1, -1 do
		local r = rockets[i]
		if r.player == player and r.shot == shot then
			r.model:Destroy()
			table.remove(rockets, i)
		end
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local distance = (camera.CFrame.Position - pos).Magnitude
	if distance > 600 then
		return
	end
	local axis = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local center = pos + axis * 0.26
	local frame = along(center, axis)
	-- Spray mostly across the impacted surface, with a few rising ash blocks.
	local count = if distance > 180 then 10 else 25
	for i = 1, count do
		if #debris >= MAX_DEBRIS then
			local old = table.remove(debris, 1)
			if old then
				old.part:Destroy()
			end
		end
		local core = i == 1
		local ash = i % 4 == 0
		local theta = i * 2.4
		local side = frame.RightVector * math.cos(theta) + frame.UpVector * math.sin(theta)
		local dir = (axis * random:NextNumber(0.18, 1.2) + side).Unit
		local speed = if core then 0 elseif ash then 14 else random:NextNumber(28, 65)
		local size = if core
			then Vector3.one * 2.1
			elseif ash then Vector3.one * 0.95
			else Vector3.new(0.12, 0.12, random:NextNumber(0.5, 1.55))
		local part =
			block(camera, along(center, dir), size, if core then hot elseif ash then smoke else fire, not ash)
		part.Name = "RocketBurst"
		part.Transparency = if ash then 0.62 else 0.12
		table.insert(debris, {
			part = part,
			start = center,
			velocity = dir * speed,
			age = 0,
			life = if core then 0.135 elseif ash then 0.49 else random:NextNumber(0.18, 0.37),
			size = size,
			smoke = ash,
			light = if core then lamp(part, 18, 4) else nil,
		})
	end
end

function Special.update(dt: number)
	local now = os.clock()
	for character, reaction in reactions do
		if not character.Parent or now - reaction.started >= REACTION_LIFE then
			reactions[character] = nil
		end
	end
	local placed = if #rockets > 0 then PortalRegistry.getPlaced() else {}
	for i = #rockets, 1, -1 do
		local r = rockets[i]
		local p = r.projectile
		local trips = #p.crossings
		if
			not r.model.Parent
			or not r.root.Parent
			or Ballistics.advance(p, r.weapon, dt, PortalShots.open(r.player, placed))
		then
			r.model:Destroy()
			table.remove(rockets, i)
		else
			if #p.crossings > trips then
				r.offset = Vector3.zero
				r.flame:Clear()
				r.vapor:Clear()
			end
			-- Only the visual starts at the barrel. Blend onto the simulated path.
			local pos = p.position + r.offset * math.max(0, 1 - p.age / 0.12) ^ 2
			r.model:PivotTo(along(pos, p.velocity.Unit))
		end
	end
	for i = #debris, 1, -1 do
		local f = debris[i]
		f.age += dt
		local t = f.age / f.life
		if t >= 1 or not f.part.Parent then
			f.part:Destroy()
			table.remove(debris, i)
			continue
		end
		local fade = 1 - t
		if f.light then
			f.light.Brightness = 4 * fade ^ 2
			f.part.Size = f.size * (1 + t)
			f.part.Color = hot:Lerp(fire, t)
		else
			local drift = if f.smoke then 10 else -32
			f.part.Position = f.start
				+ f.velocity * f.age * (1 - 0.55 * t)
				+ Vector3.yAxis * drift * f.age ^ 2
			if f.smoke then
				f.part.Size = f.size * (1 + t * 1.6)
			end
		end
		f.part.Transparency = 1 - fade * (if f.smoke then 0.38 else 0.88)
	end
end

function Special.clear()
	for _, r in rockets do
		r.model:Destroy()
	end
	for _, f in debris do
		f.part:Destroy()
	end
	table.clear(rockets)
	table.clear(debris)
	table.clear(detonated)
	table.clear(reactions)
end

local function connect(event: Instance)
	if event.Name == "RocketBlast" and event:IsA("RemoteEvent") then
		event.OnClientEvent:Connect(blast)
	elseif event.Name == "KatanaImpact" and event:IsA("RemoteEvent") then
		event.OnClientEvent:Connect(contact)
	end
end
for _, name in { "RocketBlast", "KatanaImpact" } do
	local remote = ReplicatedStorage:FindFirstChild(name)
	if remote then
		connect(remote)
	end
end
ReplicatedStorage.ChildAdded:Connect(connect)
Players.PlayerRemoving:Connect(function(player)
	detonated[player] = nil
end)
return Special
