--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Profiles = require(ReplicatedStorage.Shared.Config.Projectile)

type Weapon = Combat.Weapon
export type Hit = {
	damage: number,
	headshot: boolean,
	direction: Vector3,
}
export type Projectile = {
	position: Vector3,
	velocity: Vector3,
	impactNormal: Vector3?,
	impactPart: BasePart?,
	impactMaterial: Enum.Material?,
	acceleration: Vector3,
	remaining: number,
	traveled: number,
	params: RaycastParams,
	excluded: { Instance },
}

-- Match the server's 60 Hz sweep even when a renderer drops frames.
local MAX_STEP = 1 / 60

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
): (BasePart?, Vector3, number, Vector3, Vector3?, Enum.Material?)
	local displacement = direction * range
	while true do
		local result = workspace:Raycast(origin, displacement, params)
		if not result then
			return nil, origin + displacement, range, direction, nil, nil
		end
		local accessory = result.Instance:FindFirstAncestorWhichIsA("Accessory")
		if not accessory then
			return result.Instance,
				result.Position,
				result.Distance,
				direction,
				result.Normal,
				result.Material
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

-- Shared deterministic projectile launch for both authoritative simulation
-- and cosmetic prediction.
function Ballistics.launch(
	character: Model,
	origin: Vector3,
	direction: Vector3,
	weapon: Weapon,
	ads: boolean,
	shot: number,
	bloom: number?
): { Projectile }
	local profile = assert(Profiles[weapon.name], `Missing projectile profile for {weapon.name}`)
	local excluded: { Instance } = { character }
	local params = RaycastParams.new()
	params.ExcludeInstances = excluded

	local random = Random.new(shot)
	local baseSpread = if ads then weapon.adsSpread else weapon.spread
	local spread = math.rad(math.max(0, baseSpread + (bloom or 0)))
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local aim = CFrame.lookAlong(Vector3.zero, direction, up)
	local projectiles: { Projectile } = {}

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

		table.insert(projectiles, {
			position = origin,
			velocity = ray * profile.speed,
			acceleration = Vector3.new(0, -profile.gravity, 0),
			remaining = weapon.range,
			traveled = 0,
			params = params,
			excluded = excluded,
		})
	end

	return projectiles
end

-- Sweep just the arc traveled during this tick. Anything entering the path
-- after launch can still intercept the projectile.
local function sweep(projectile: Projectile, weapon: Weapon, dt: number): (boolean, BasePart?, Hit?)
	local gravity = projectile.acceleration
	local velocity = projectile.velocity
	local displacement = velocity * dt + gravity * (0.5 * dt * dt)
	local stepDistance = displacement.Magnitude
	if stepDistance <= 0 then
		projectile.velocity = velocity + gravity * dt
		return false, nil, nil
	end

	local castDistance = math.min(stepDistance, projectile.remaining)
	local capped = stepDistance >= projectile.remaining
	local segmentDirection = displacement / stepDistance
	local part, endpoint, distance, incident, normal, material = resolvePath(
		projectile.position,
		segmentDirection,
		castDistance,
		projectile.params,
		projectile.excluded
	)

	local travelFraction = distance / stepDistance
	projectile.position = endpoint
	projectile.velocity = velocity + gravity * (dt * travelFraction)
	projectile.traveled += distance
	projectile.remaining = math.max(0, projectile.remaining - distance)

	if not part then
		if capped then
			projectile.remaining = 0
			return true, nil, nil
		end
		return false, nil, nil
	end

	projectile.impactNormal = normal
	projectile.impactPart = part
	projectile.impactMaterial = material
	projectile.remaining = 0
	local model = part.Parent
	if not model or not model:IsA("Model") or not model:FindFirstChildOfClass("Humanoid") then
		return true, nil, nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return true, nil, nil
	end

	local headshot = part == model:FindFirstChild("Head")
	local damage = damageAt(weapon, projectile.traveled, headshot)
	return true, root, { damage = damage, headshot = headshot, direction = -incident }
end

-- A projectile can end on impact or expire at range. Once consumed, it can
-- never produce damage twice, even if a renderer keeps displaying the trail.
function Ballistics.advance(projectile: Projectile, weapon: Weapon, dt: number): (boolean, BasePart?, Hit?)
	if projectile.remaining <= 0 then
		return true, nil, nil
	end
	while dt > 0 do
		local step = math.min(dt, MAX_STEP)
		local finished, victim, hit = sweep(projectile, weapon, step)
		if finished then
			return true, victim, hit
		end
		dt -= step
	end
	return false, nil, nil
end

return Ballistics
