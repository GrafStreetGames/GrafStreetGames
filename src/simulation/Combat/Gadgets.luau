--!strict
-- The gadget slot. The key, the cooldown and the placement test are predicted.
-- Grenade flight and damage run on the server's simulation step, and the parts
-- everyone sees are made and removed after it, never inside it.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local Health = require(script.Parent.Health)
local Models = require(script.Parent.GadgetModels_greybox)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalSettings = require(ReplicatedStorage.Shared.Config.Portals)
local StructureHits = require(script.Parent.StructureHits)

local burst = Config.Gadgets.Burst
local barrier = Config.Gadgets.Barrier

local Gadgets = {}

type Grenade = {
	player: Player,
	root: BasePart,
	position: Vector3,
	velocity: Vector3,
	explodeAt: number,
	model: Model?,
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

-- Where a barrier would stand, or nil and why it may not.
function Gadgets.placement(character: Model, root: BasePart, direction: Vector3): (CFrame?, string?)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		return nil, "LOOK AHEAD TO PLACE"
	end
	flat = flat.Unit
	local params = RaycastParams.new()
	params.ExcludeInstances = { character }
	params.RespectCanCollide = true
	local ahead = flat * barrier.ahead
	-- No placing through a wall.
	if workspace:Raycast(root.Position, ahead, params) then
		return nil, "NO ROOM"
	end
	local ground = workspace:Raycast(root.Position + ahead, Vector3.yAxis * -8, params)
	if not ground or ground.Normal.Y < 0.8 then
		return nil, "NEEDS FLAT GROUND"
	end
	local size = barrier.size
	local cframe = CFrame.lookAlong(ground.Position + Vector3.yAxis * (size.Y / 2), flat)
	local overlap = OverlapParams.new()
	overlap.ExcludeInstances = { ground.Instance }
	for _, part in
		workspace:GetPartBoundsInBox(cframe + Vector3.yAxis * 0.1, size - Vector3.yAxis * 0.2, overlap)
	do
		if characterOf(part) or CollectionService:HasTag(part, PortalSettings.WallTag) then
			return nil, "NO ROOM"
		end
	end
	for _, portal in PortalRegistry.getPlaced() do
		if (portal.cframe.Position - cframe.Position).Magnitude < barrier.portalClearance then
			return nil, "TOO CLOSE TO A PORTAL"
		end
	end
	return cframe, nil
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
		local cframe, reason = Gadgets.placement(character, root, direction)
		if not cframe then
			-- Predicted, so the HUD can say why the key did nothing.
			character:SetAttribute("GadgetRefused", reason)
			character:SetAttribute("GadgetRefusedAt", now)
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
	-- Barriers stay in these rays: cover stops a blast.
	local ignore: { Instance } = {}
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
	Health.resolve(grenade.player, grenade.root, hits, now, "Burst")
	StructureHits.blast(grenade.player, point) -- src/server/DestructionHits breaks what it may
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
		-- Barriers stay in this ray: a grenade bounces off them.
		local ignore: { Instance } = {}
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

-- The gadget's own shape at the origin, for the menu.
function Gadgets.model(name: string): Model?
	return Models.build(name)
end

-- Server only, after the step: the parts everyone sees.
local function present()
	local now = time()
	local keep = 1
	for _, grenade in grenades do
		if grenade.done then
			if grenade.model then
				grenade.model:Destroy()
			end
			continue
		end
		local model = grenade.model
		if not model then
			model = Models.burst()
			model:PivotTo(CFrame.new(grenade.position))
			model.Parent = container()
			grenade.model = model
		else
			model:PivotTo(CFrame.new(grenade.position))
		end
		grenades[keep] = grenade
		keep += 1
	end
	while #grenades >= keep do
		table.remove(grenades)
	end
	for _, point in flashes do
		-- An unseen marker: each client draws the blast from it.
		local marker = Models.blast(point, burst.radius)
		marker.Parent = container()
		Debris:AddItem(marker, 1)
	end
	table.clear(flashes)
	for player, wall in walls do
		if now >= wall.expires or player.Parent ~= Players then
			if wall.model then
				wall.model:Destroy()
			end
			walls[player] = nil
		elseif not wall.model then
			local model = Models.barrier(wall.cframe)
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
