--!strict
-- The gadget slot. The key, the cooldown and the placement test are predicted.
-- Grenade flight and damage run on the server's simulation step, and the parts
-- everyone sees are made and removed after it, never inside it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local Health = require(script.Parent.Health)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalSettings = require(ReplicatedStorage.Shared.Config.Portals)

local burst = Config.Gadgets.Burst
local barrier = Config.Gadgets.Barrier

local Gadgets = {}

type Grenade = {
	player: Player,
	root: BasePart,
	position: Vector3,
	velocity: Vector3,
	explodeAt: number,
	part: Part?,
	done: boolean,
}
type Wall = { player: Player, cframe: CFrame, expires: number, model: Model? }

-- Server only. The server never resimulates, so plain tables are safe.
local grenades: { Grenade } = {}
local walls: { [Player]: Wall } = {}
local removed: { Instance } = {}
local flashes: { Vector3 } = {}

local function container(): Folder
	local existing = workspace:FindFirstChild("Gadgets")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gadgets"
	folder.Parent = workspace
	return folder
end

local function characterOf(part: BasePart): Model?
	local model = part.Parent
	while model and model ~= workspace do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model.Parent
	end
	return nil
end

-- Where a barrier would stand, or nil if it may not.
function Gadgets.placement(character: Model, root: BasePart, direction: Vector3): CFrame?
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		return nil
	end
	flat = flat.Unit
	local params = RaycastParams.new()
	params.ExcludeInstances = { character }
	params.RespectCanCollide = true
	local ahead = flat * barrier.ahead
	-- No placing through a wall.
	if workspace:Raycast(root.Position, ahead, params) then
		return nil
	end
	local ground = workspace:Raycast(root.Position + ahead, Vector3.yAxis * -8, params)
	if not ground or ground.Normal.Y < 0.8 then
		return nil
	end
	local size = barrier.size
	local cframe = CFrame.lookAlong(ground.Position + Vector3.yAxis * (size.Y / 2), flat)
	local overlap = OverlapParams.new()
	overlap.ExcludeInstances = { ground.Instance }
	for _, part in
		workspace:GetPartBoundsInBox(cframe + Vector3.yAxis * 0.1, size - Vector3.yAxis * 0.2, overlap)
	do
		if characterOf(part) or CollectionService:HasTag(part, PortalSettings.WallTag) then
			return nil
		end
	end
	for _, portal in PortalRegistry.getPlaced() do
		if (portal.cframe.Position - cframe.Position).Magnitude < barrier.portalClearance then
			return nil
		end
	end
	return cframe
end

function Gadgets.step(
	player: Player,
	character: Model,
	root: BasePart,
	head: BasePart,
	pressed: boolean,
	direction: Vector3?,
	now: number
)
	local held = character:GetAttribute("GadgetHeld") == true
	if pressed ~= held then
		character:SetAttribute("GadgetHeld", pressed)
	end
	if not pressed or held or not direction then
		return
	end
	local name = character:GetAttribute("LoadoutGadget")
	local readyAt = character:GetAttribute("GadgetReadyAt")
	if type(name) ~= "string" or (type(readyAt) == "number" and now < readyAt) then
		return
	end
	local cooldown: number
	if name == "Burst" then
		cooldown = burst.cooldown
		if RunService:IsServer() then
			table.insert(grenades, {
				player = player,
				root = root,
				position = head.Position,
				velocity = direction * burst.speed,
				explodeAt = now + burst.fuse,
				done = false,
			})
		end
	elseif name == "Barrier" then
		local cframe = Gadgets.placement(character, root, direction)
		if not cframe then
			return
		end
		cooldown = barrier.cooldown
		if RunService:IsServer() then
			local old = walls[player]
			if old and old.model then
				table.insert(removed, old.model)
			end
			walls[player] = { player = player, cframe = cframe, expires = now + barrier.life }
		end
	else
		return
	end
	character:SetAttribute("GadgetReadyAt", now + cooldown)
	local uses = character:GetAttribute("GadgetUses")
	character:SetAttribute("GadgetUses", (if type(uses) == "number" then uses else 0) + 1)
end

local function explode(grenade: Grenade, now: number)
	local point = grenade.position
	local seen: { [Model]: boolean } = {}
	local victims: { Model } = {}
	for _, part in workspace:GetPartBoundsInRadius(point, burst.radius) do
		local model = characterOf(part)
		if model and not seen[model] then
			seen[model] = true
			table.insert(victims, model)
		end
	end
	local ignore: { Instance } = { container() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	for _, model in victims do
		table.insert(ignore, model)
	end
	local params = RaycastParams.new()
	params.ExcludeInstances = ignore
	params.RespectCanCollide = true
	local hits: { [BasePart]: { damage: number, headshot: boolean, direction: Vector3 } } = {}
	for _, model in victims do
		local target = model:FindFirstChild("HumanoidRootPart")
		if not target or not target:IsA("BasePart") then
			continue
		end
		local offset = target.Position - point
		local distance = offset.Magnitude
		if distance > burst.radius or workspace:Raycast(point, offset, params) then
			continue
		end
		local fade = math.clamp((distance - burst.fullRadius) / (burst.radius - burst.fullRadius), 0, 1)
		hits[target] = {
			damage = burst.damage + (burst.edgeDamage - burst.damage) * fade,
			headshot = false,
			direction = if distance > 0.01 then -offset.Unit else Vector3.yAxis,
		}
	end
	Health.resolve(grenade.player, grenade.root, hits, now)
end

-- Server only, inside the simulation step.
function Gadgets.simulate(now: number, dt: number)
	for _, grenade in grenades do
		if grenade.done then
			continue
		end
		local velocity = grenade.velocity - Vector3.yAxis * burst.gravity * dt
		local displacement = velocity * dt
		local params = RaycastParams.new()
		local ignore: { Instance } = { container() }
		if grenade.player.Character then
			table.insert(ignore, grenade.player.Character)
		end
		local portals = PortalRegistry.getContainer()
		if portals then
			table.insert(ignore, portals)
		end
		params.ExcludeInstances = ignore
		params.RespectCanCollide = true
		local hit = workspace:Raycast(grenade.position, displacement, params)
		if hit then
			local normal = hit.Normal
			velocity = (velocity - normal * (2 * velocity:Dot(normal))) * burst.bounce
			grenade.position = hit.Position + normal * 0.3
		else
			grenade.position += displacement
		end
		grenade.velocity = velocity
		if now >= grenade.explodeAt then
			grenade.done = true
			explode(grenade, now)
			table.insert(flashes, grenade.position)
		end
	end
end

local function block(parent: Instance, cframe: CFrame, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CFrame = cframe
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function build(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Barrier"
	local size = barrier.size
	-- Three stepped courses, so it reads as cover and not as a slab.
	local y = -size.Y / 2
	for index, course in { { 1, 0.4 }, { 1, 0.35 }, { 0.7, 0.25 } } do
		local height = size.Y * course[2]
		block(
			model,
			at * CFrame.new(0, y + height / 2, 0),
			Vector3.new(size.X * course[1], height, size.Z),
			if index == 2 then Color3.fromRGB(84, 196, 170) else Color3.fromRGB(96, 110, 128)
		)
		y += height
	end
	return model
end

local function orb(parent: Instance, position: Vector3): Part
	local part = block(parent, CFrame.new(position), Vector3.one * 0.8, Color3.fromRGB(255, 163, 53))
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part.CanQuery = false
	return part
end

-- The gadget's own shape at the origin, for the menu.
function Gadgets.model(name: string): Model?
	if name == "Barrier" then
		return build(CFrame.identity)
	elseif name ~= "Burst" then
		return nil
	end
	local model = Instance.new("Model")
	orb(model, Vector3.zero)
	for _, side in { -1, 1 } do
		block(model, CFrame.new(0, side * 0.45, 0), Vector3.new(0.5, 0.15, 0.5), Color3.fromRGB(96, 110, 128))
	end
	return model
end

-- Server only, after the step: the parts everyone sees.
local function present()
	local now = time()
	local keep = 1
	for _, grenade in grenades do
		if grenade.done then
			if grenade.part then
				grenade.part:Destroy()
			end
			continue
		end
		local part = grenade.part or orb(container(), grenade.position)
		grenade.part = part
		part.Position = grenade.position
		grenades[keep] = grenade
		keep += 1
	end
	while #grenades >= keep do
		table.remove(grenades)
	end
	for _, point in flashes do
		local flash = block(
			container(),
			CFrame.new(point),
			Vector3.one * burst.fullRadius * 2,
			Color3.fromRGB(255, 190, 90)
		)
		flash.Material = Enum.Material.Neon
		flash.Transparency = 0.45
		flash.CanCollide = false
		flash.CanQuery = false
		game:GetService("Debris"):AddItem(flash, 0.15)
	end
	table.clear(flashes)
	for player, wall in walls do
		if now >= wall.expires or player.Parent ~= Players then
			if wall.model then
				wall.model:Destroy()
			end
			walls[player] = nil
		elseif not wall.model then
			local model = build(wall.cframe)
			model.Parent = container()
			wall.model = model
		end
	end
	for _, item in removed do
		item:Destroy()
	end
	table.clear(removed)
end

function Gadgets.start()
	RunService.PostSimulation:Connect(present)
end

return Gadgets
