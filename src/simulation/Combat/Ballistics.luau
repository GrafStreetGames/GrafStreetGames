--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)

type Weapon = Combat.Weapon
export type Hit = {
	damage: number,
	headshot: boolean,
	direction: Vector3,
}
export type Projectile = {
	position: Vector3,
	velocity: Vector3,
	remaining: number,
	traveled: number,
	params: RaycastParams,
	excluded: { Instance },
}

type BallisticProfile = {
	speed: number,
	gravity: number,
}

local BALLISTICS: { [string]: BallisticProfile } = {
	Relay = { speed = 950, gravity = 90 },
	Zip = { speed = 720, gravity = 90 },
	Breaker = { speed = 590, gravity = 90 },
	Vesper = { speed = 1300, gravity = 90 },
	Cadence = { speed = 1050, gravity = 90 },
	Beacon = { speed = 740, gravity = 90 },
}

local Ballistics = {}

local function getProfile(weapon: Weapon): BallisticProfile
	local profile = BALLISTICS[weapon.name]
	if not profile then
		error(`Missing ballistics profile for weapon '{weapon.name}'`)
	end
	return profile
end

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
	local profile = getProfile(weapon)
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
			remaining = weapon.range,
			traveled = 0,
			params = params,
			excluded = excluded,
		})
	end

	return projectiles
end

-- Advance a single projectile by dt using exact constant-gravity kinematics.
-- Returns true once flight ends (with projectile.position set to the final
-- point), the victim HumanoidRootPart only (or nil for wall/miss), and Hit.
function Ballistics.advance(projectile: Projectile, weapon: Weapon, dt: number): (boolean, BasePart?, Hit?)
	if projectile.remaining <= 0 then
		return true, nil, nil
	end
	if dt <= 0 then
		return false, nil, nil
	end

	local profile = getProfile(weapon)
	local gravity = Vector3.new(0, -profile.gravity, 0)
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
	local part, endpoint, distance, incident = resolvePath(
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

return Ballistics
