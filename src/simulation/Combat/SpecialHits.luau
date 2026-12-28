--!strict
-- The server calls these at the blade's contact frame or at the end of rocket
-- flight. Health resolves teams, shields, hit feedback and kill attribution.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Health = require(script.Parent.Health)
local Katana = require(ReplicatedStorage.Shared.Config.Weapons.Katana)
local RPG = require(ReplicatedStorage.Shared.Config.Weapons.RPG)
local Specials = require(ReplicatedStorage.Shared.Config.Specials)
local StructureHits = require(script.Parent.StructureHits)

local SpecialHits = {}
local arcCosine = math.cos(math.rad(Specials.Katana.arc * 0.5))

local parryCosine = math.cos(math.rad(Specials.Katana.parryArc * 0.5))

type Contact = {
	kind: "Slash" | "Parry",
	position: Vector3,
	target: Model,
	combo: number,
	attacker: Player?,
}
-- Only the server writes this cosmetic queue. Remotes run after simulation.
local contacts: { Contact } = {}
function SpecialHits.drainContacts(): { Contact }
	local result = contacts
	contacts = {}
	return result
end

-- Check each pellet against its incoming path, including the final leg of a portal shot.
function SpecialHits.parry(
	attacker: Player?,
	target: BasePart,
	incoming: Vector3,
	position: Vector3,
	now: number,
	shown: boolean
): boolean
	if not RunService:IsServer() then
		return false
	end
	local model = target.Parent
	if not model or not model:IsA("Model") then
		return false
	end
	local h = model:FindFirstChildOfClass("Humanoid")
	if not h or h:GetAttribute("CombatGuard") ~= true then
		return false
	end
	local deadline = h:GetAttribute("CombatParryUntil")
	local slot = h:GetAttribute("CombatWeapon")
	local facing = h:GetAttribute("CombatAim")
	-- Ballistics.Hit.direction points back toward the source, not downrange.
	if
		typeof(deadline) ~= "number"
		or now >= deadline
		or typeof(slot) ~= "number"
		or not Combat.Weapons[slot]
		or Combat.Weapons[slot].name ~= Katana.name
		or typeof(facing) ~= "Vector3"
		or facing:Dot(incoming) < parryCosine
		or (attacker ~= nil and not Health.target(attacker, target))
	then
		return false
	end
	if not shown then
		table.insert(
			contacts,
			{ kind = "Parry", position = position, target = model, combo = 0, attacker = attacker } :: Contact
		)
	end
	return true
end

type Hit = { damage: number, headshot: boolean, direction: Vector3 }

-- Collect each body once. Characters don't shield each other, but collidable
-- scenery and deployed barriers do. Also works on training targets.
local function nearby(player: Player, point: Vector3, radius: number): ({ [BasePart]: Model }, RaycastParams)
	local bodies: { [BasePart]: Model } = {}
	local ignore: { Instance } = {}
	local owner = player.Character
	if owner then
		table.insert(ignore, owner)
	end
	for _, part in workspace:GetPartBoundsInRadius(point, radius) do
		if part.Name ~= "HumanoidRootPart" and part.Name ~= "Head" then
			continue
		end
		local model = part.Parent
		if
			not model
			or model == owner
			or not model:IsA("Model")
			or not model:FindFirstChildOfClass("Humanoid")
		then
			continue
		end
		local target = model:FindFirstChild("HumanoidRootPart")
		if target and target:IsA("BasePart") and not bodies[target] then
			bodies[target] = model
			table.insert(ignore, model)
		end
	end
	local params = RaycastParams.new()
	params.ExcludeInstances = ignore
	params.RespectCanCollide = true
	return bodies, params
end

local function inSweep(origin: Vector3, aim: Vector3, offset: Vector3, params: RaycastParams): boolean
	local length = offset.Magnitude
	return length <= Specials.Katana.reach
		and aim:Dot(offset) >= length * arcCosine
		and (length == 0 or not workspace:Raycast(origin, offset, params))
end

function SpecialHits.slash(
	player: Player,
	root: BasePart,
	origin: Vector3,
	direction: Vector3,
	now: number,
	combo: number
)
	if not RunService:IsServer() or direction.Magnitude < 0.001 then
		return
	end
	local aim = direction.Unit
	local bodies, params = nearby(player, origin, Specials.Katana.reach)
	local hits: { [BasePart]: Hit } = {}
	local positions: { [BasePart]: Vector3 } = {}
	for target, model in bodies do
		local offset = target.Position - origin
		local contact = target.Position
		-- At point blank the torso can be below a level swing. Check the
		-- exposed head too, without granting a second hit or head multiplier.
		if not inSweep(origin, aim, offset, params) then
			local head = model:FindFirstChild("Head")
			if
				not head
				or not head:IsA("BasePart")
				or not inSweep(origin, aim, head.Position - origin, params)
			then
				continue
			end
			contact = head.Position
		end
		positions[target] = contact
		hits[target] = {
			damage = Katana.damage,
			headshot = false,
			direction = if offset.Magnitude > 0 then -offset.Unit else -aim,
		}
	end
	-- Emit only confirmed damage, never an immune teammate or shielded target.
	Health.resolve(player, root, hits, now, Katana.name, function(target)
		table.insert(
			contacts,
			{
				kind = "Slash",
				position = positions[target],
				target = bodies[target],
				combo = combo,
				attacker = player,
			} :: Contact
		)
	end)
end

function SpecialHits.blast(
	player: Player,
	root: BasePart,
	position: Vector3,
	normal: Vector3,
	now: number,
	direct: BasePart?
)
	if not RunService:IsServer() then
		return
	end
	local blast = Specials.RPG
	-- Raycast from the impact side. A flush hit must not leak through the
	-- wall, even if the same explosion breaks it after the simulation step.
	local origin = position + normal * 0.05
	local bodies, params = nearby(player, position, blast.radius)
	local hits: { [BasePart]: Hit } = {}
	for target in bodies do
		local offset = target.Position - position
		local distance = offset.Magnitude
		if
			target == direct
			or distance > blast.radius
			or workspace:Raycast(origin, target.Position - origin, params)
		then
			continue
		end
		local fade = math.clamp((distance - blast.fullRadius) / (blast.radius - blast.fullRadius), 0, 1)
		hits[target] = {
			damage = RPG.damage + (blast.edgeDamage - RPG.damage) * fade,
			headshot = false,
			direction = if distance > 0 then -offset.Unit else Vector3.yAxis,
		}
	end
	-- A swept hit may use a rewound body. Preserve that one direct hit
	-- even if the target moved since the shot, without stacking splash.
	if direct then
		hits[direct] = { damage = RPG.damage, headshot = false, direction = normal }
	end
	Health.resolve(player, root, hits, now, RPG.name)
	StructureHits.blast(player, origin, blast.glassRadius)
end

return SpecialHits
