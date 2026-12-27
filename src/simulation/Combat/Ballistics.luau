--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)

type Weapon = Combat.Weapon
export type Hit = {
	damage: number,
	headshot: boolean,
	direction: Vector3,
}

local Ballistics = {}

-- Uniform solid angle within the cone. Stratify shotgun pellets by area
-- so each shot covers both the inner and outer parts of the pattern.
local function sampleCone(aim: CFrame, spread: number, area: number, angle: number): Vector3
	local cosine = 1 - area * (1 - math.cos(spread))
	local sine = math.sqrt(1 - cosine * cosine)
	return (aim:VectorToWorldSpace(Vector3.new(sine * math.cos(angle), sine * math.sin(angle), -cosine)))
end

-- Future portal traversal belongs here. Report total path length and the
-- final incident direction so falloff and incoming fire indicators agree.
local function resolvePath(
	origin: Vector3,
	direction: Vector3,
	range: number,
	params: RaycastParams,
	excluded: { Instance }
): (BasePart?, Vector3, number, Vector3)
	local displacement = direction * range
	while true do
		local result = workspace:Raycast(origin, displacement, params)
		if not result then
			return nil, origin + displacement, range, direction
		end
		local accessory = result.Instance:FindFirstAncestorWhichIsA("Accessory")
		if not accessory then
			return result.Instance, result.Position, result.Distance, direction
		end

		-- Recast from the same point so a hat can't obscure an overlapping
		-- head or wall. Keep these exclusions for the rest of this shot.
		table.insert(excluded, accessory)
		params.ExcludeInstances = excluded
	end
end

local function damageAt(weapon: Weapon, distance: number, headshot: boolean): number
	local base = weapon.damage * (if headshot then weapon.headMultiplier else 1)
	if distance <= weapon.falloffStart then
		return base
	end
	local progress = math.clamp((distance - weapon.falloffStart) / (weapon.range - weapon.falloffStart), 0, 1)
	return base * (1 - progress * (1 - weapon.minFactor))
end

local function castShot(
	character: Model,
	origin: Vector3,
	direction: Vector3,
	weapon: Weapon,
	ads: boolean,
	shot: number,
	traceOnly: boolean
): (Vector3, { [BasePart]: Hit }, boolean)
	local excluded: { Instance } = { character }
	local params = RaycastParams.new()
	params.ExcludeInstances = excluded

	local random = Random.new(shot)
	local spread = math.rad(if ads then weapon.adsSpread else weapon.spread)
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local aim = CFrame.lookAlong(Vector3.zero, direction, up)
	local hits: { [BasePart]: Hit } = {}
	local tracer = origin
	local hitSurface = false

	for pellet = 1, weapon.pellets do
		local ray = direction
		-- The first shotgun pellet always traces the crosshair.
		if spread > 0 and (weapon.pellets == 1 or pellet > 1) then
			local area = random:NextNumber()
			if weapon.pellets > 1 then
				area = (pellet - 2 + area) / (weapon.pellets - 1)
			end
			ray = sampleCone(aim, spread, area, random:NextNumber() * 2 * math.pi)
		end

		local part, endpoint, distance, incident = resolvePath(origin, ray, weapon.range, params, excluded)
		if pellet == 1 then
			tracer = endpoint
			hitSurface = part ~= nil
			if traceOnly then
				break
			end
		end
		local model = if part then part.Parent else nil
		if not model or not model:IsA("Model") or not model:FindFirstChildOfClass("Humanoid") then
			continue
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end

		local headshot = part == model:FindFirstChild("Head")
		local damage = damageAt(weapon, distance, headshot)
		local hit = hits[root]
		if hit then
			hit.damage += damage
			hit.headshot = hit.headshot or headshot
		else
			hits[root] = { damage = damage, headshot = headshot, direction = -incident }
		end
	end
	return tracer, hits, hitSurface
end

-- Called by the server with validated aim and an authoritative shot number.
function Ballistics.fire(
	character: Model,
	origin: Vector3,
	direction: Vector3,
	weapon: Weapon,
	ads: boolean,
	shot: number
): (Vector3, { [BasePart]: Hit })
	local endpoint, hits = castShot(character, origin, direction, weapon, ads, shot, false)
	return endpoint, hits
end

-- Cosmetic prediction only. Stop after the primary ray, before resolving victims.
function Ballistics.trace(
	character: Model,
	origin: Vector3,
	direction: Vector3,
	weapon: Weapon,
	ads: boolean,
	shot: number
): (Vector3, boolean)
	local endpoint, _, hitSurface = castShot(character, origin, direction, weapon, ads, shot, true)
	return endpoint, hitSurface
end

return Ballistics
