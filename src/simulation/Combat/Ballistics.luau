--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local PortalConfig = require(ReplicatedStorage.Shared.Config.Portals)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local Profiles = require(ReplicatedStorage.Shared.Config.Projectile)

type Weapon = Combat.Weapon
export type Hit = {
	damage: number,
	headshot: boolean,
	direction: Vector3,
}
-- One trip through a portal, for whoever draws the path.
export type Crossing = {
	age: number, -- seconds of flight at the trip
	from: Vector3,
	velocityIn: Vector3,
	to: Vector3,
	velocityOut: Vector3,
}
-- How one shot sees players as they were a moment ago (Rewind.view). Shared code, so no require of it here.
export type Rewound = {
	cast: (
		origin: Vector3,
		displacement: Vector3,
		params: RaycastParams,
		launching: boolean
	) -> RaycastResult?,
	holding: (point: Vector3, direction: Vector3, shooter: Model) -> RaycastResult?,
	bodies: () -> { Instance },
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
	age: number, -- seconds flown
	crossings: { Crossing },
	rewound: Rewound?, -- server only: judge players where the shooter saw them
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

-- The body part, if any, that `point` on an exit's plane is inside of: someone standing in the opening. A shot
-- coming out there starts inside that part, so an ordinary ray never sees it. Walls don't count.
local function bodyAt(
	point: Vector3,
	direction: Vector3,
	excluded: { Instance },
	rewound: Rewound?
): RaycastResult?
	local reach = PortalConfig.ExitProbe
	local behind = point - direction * reach
	-- A list of our own: what is skipped here still stops the rest of the shot.
	local skipped = table.clone(excluded)
	if rewound then
		-- The first thing excluded is the shooter.
		local held = rewound.holding(point, direction, excluded[1] :: Model)
		if held then
			return held
		end
		local bodies = rewound.bodies()
		table.move(bodies, 1, #bodies, #skipped + 1, skipped)
	end
	local params = RaycastParams.new()
	local alone = RaycastParams.new()
	alone.FilterType = Enum.RaycastFilterType.Include
	for _ = 1, PortalConfig.ExitProbeParts do
		params.ExcludeInstances = skipped
		local result = workspace:Raycast(behind, direction * reach, params)
		if not result then
			return nil
		end
		local part = result.Instance
		local model = part.Parent
		if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			-- It spans the point only if a ray back from ahead reaches its far side before getting there. Otherwise
			-- it is wholly behind the plane, as someone on the other side of the exit's wall is.
			alone.FilterDescendantsInstances = { part }
			if workspace:Raycast(point + direction * reach, -direction * reach, alone) then
				return {
					Instance = part,
					Position = point,
					Distance = 0,
					Normal = result.Normal,
					Material = result.Material,
				} :: any
			end
		end
		table.insert(skipped, part)
	end
	return nil
end

-- One straight piece of flight, carried on through linked portals. The result has the total path length and the final
-- incident direction, so falloff and incoming fire indicators agree.
local function resolvePath(
	portals: { PortalMath.Portal },
	origin: Vector3,
	displacement: Vector3,
	params: RaycastParams,
	excluded: { Instance },
	maxHops: number,
	rewound: Rewound?,
	muzzle: Vector3? -- the launch point, on a bullet's first sweep only
): PortalMath.CastResult
	local function raycast(from: Vector3, along: Vector3): RaycastResult?
		while true do
			local result = if rewound
				then (rewound :: Rewound).cast(from, along, params, from == muzzle)
				else workspace:Raycast(from, along, params)
			local accessory = result and result.Instance:FindFirstAncestorWhichIsA("Accessory")
			if not accessory then
				return result
			end

			-- Recast from the same point so a hat can't obscure an overlapping
			-- head or wall. Keep these exclusions for the rest of this shot.
			table.insert(excluded, accessory)
			params.ExcludeInstances = excluded
		end
	end
	local function atExit(point: Vector3, direction: Vector3): RaycastResult?
		return bodyAt(point, direction, excluded, rewound)
	end
	return PortalMath.cast(portals, origin, displacement, raycast, maxHops, atExit)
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
			age = 0,
			crossings = {},
		})
	end

	return projectiles
end

-- Sweep just the arc traveled during this tick. Anything entering the path
-- after launch can still intercept the projectile.
local function sweep(
	projectile: Projectile,
	weapon: Weapon,
	dt: number,
	portals: { PortalMath.Portal }
): (boolean, BasePart?, Hit?)
	local gravity = projectile.acceleration
	local velocity = projectile.velocity
	local displacement = velocity * dt + gravity * (0.5 * dt * dt)
	local stepDistance = displacement.Magnitude
	if stepDistance <= 0 then
		projectile.velocity = velocity + gravity * dt
		projectile.age += dt
		return false, nil, nil
	end

	local castDistance = math.min(stepDistance, projectile.remaining)
	local capped = stepDistance >= projectile.remaining
	local path = resolvePath(
		portals,
		projectile.position,
		displacement / stepDistance * castDistance,
		projectile.params,
		projectile.excluded,
		PortalConfig.MaxShotHops - #projectile.crossings,
		projectile.rewound,
		if projectile.traveled == 0 and #projectile.crossings == 0 then projectile.position else nil
	)
	local result, distance, incident = path.hit, path.distance, path.direction
	local part = if result then result.Instance else nil

	-- A portal turns the velocity it meets. Gravity keeps pulling down, before and after.
	local elapsed = 0
	for index, crossing in path.crossings do
		local at = dt * (crossing.distance / stepDistance)
		local velocityIn = velocity + gravity * (at - elapsed)
		velocity = PortalMath.transform(crossing.entry.cframe, crossing.exit.cframe)
			:VectorToWorldSpace(velocityIn)
		elapsed = at
		table.insert(projectile.crossings, {
			age = projectile.age + at,
			from = path.segments[index].to,
			velocityIn = velocityIn,
			to = (
				PortalMath.transform(crossing.entry.cframe, crossing.exit.cframe) * path.segments[index].to
			),
			velocityOut = velocity,
		})
	end

	local travelFraction = distance / stepDistance
	projectile.position = if result then result.Position else path.position
	projectile.velocity = velocity + gravity * (dt * travelFraction - elapsed)
	projectile.age += dt * travelFraction
	projectile.traveled += distance
	projectile.remaining = math.max(0, projectile.remaining - distance)

	if not part then
		if capped then
			projectile.remaining = 0
			return true, nil, nil
		end
		return false, nil, nil
	end

	projectile.impactNormal = (result :: RaycastResult).Normal
	projectile.impactPart = part
	projectile.impactMaterial = (result :: RaycastResult).Material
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
-- `portals` are those this shot may pass through (PortalShots.open); without them every portal is plain wall.
function Ballistics.advance(
	projectile: Projectile,
	weapon: Weapon,
	dt: number,
	portals: { PortalMath.Portal }?
): (boolean, BasePart?, Hit?)
	if projectile.remaining <= 0 then
		return true, nil, nil
	end
	while dt > 0 do
		local step = math.min(dt, MAX_STEP)
		local finished, victim, hit = sweep(projectile, weapon, step, portals or {})
		if finished then
			return true, victim, hit
		end
		dt -= step
	end
	return false, nil, nil
end

return Ballistics
