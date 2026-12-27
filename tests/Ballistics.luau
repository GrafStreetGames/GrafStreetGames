--!strict
-- Run in Studio's server command bar in a synced test place.
local storage = game:GetService("ReplicatedStorage")
local Accuracy = require(storage.Shared.Config.Accuracy)
local Ballistics = require(storage.Simulation.Combat.Ballistics)
local Combat = require(storage.Shared.Config.Combat)
local Profiles = require(storage.Shared.Config.Projectile)
local fixture = Instance.new("Folder")
fixture.Parent = workspace

type Weapon = typeof(Combat.Weapons[1])

local DT = 1 / 60
local MAX_STEPS = 1200

local function near(actual: number, expected: number, tolerance: number): boolean
	return math.abs(actual - expected) <= tolerance
end

local function expectedDamage(
	distance: number,
	baseDamage: number,
	falloffStart: number,
	range: number,
	minFactor: number,
	multiplier: number
): number
	local span = math.max(range - falloffStart, 1e-6)
	local alpha = math.clamp((distance - falloffStart) / span, 0, 1)
	local factor = 1 + (minFactor - 1) * alpha
	return baseDamage * factor * multiplier
end

local function advanceToEnd(
	projectile: Ballistics.Projectile,
	weapon: Weapon
): (boolean, BasePart?, Ballistics.Hit?, number, Vector3)
	local traveled = projectile.traveled
	local lastStepDir = projectile.velocity.Unit
	for _ = 1, MAX_STEPS do
		local previous = projectile.position
		local finished, victim, hit = Ballistics.advance(projectile, weapon, DT)
		local delta = projectile.position - previous
		if delta.Magnitude > 1e-6 then
			lastStepDir = delta.Unit
		end
		traveled += delta.Magnitude
		if finished then
			return true, victim, hit, traveled, lastStepDir
		end
	end
	return false, nil, nil, traveled, lastStepDir
end

local function stepToNarrowSurface(
	projectile: Ballistics.Projectile,
	weapon: Weapon,
	surfaceX: number,
	thickness: number
): (boolean, BasePart?, Ballistics.Hit?)
	local speedX = projectile.velocity.X
	assert(speedX > 0 and speedX < math.huge, "Projectile must move toward narrow surface")
	local fullStep = speedX * DT
	local remaining = surfaceX - projectile.position.X
	local guard = 0
	while remaining > fullStep * 0.8 do
		guard += 1
		assert(guard <= MAX_STEPS, "Timed out approaching narrow surface")
		local approachDt = math.min(DT, (remaining - fullStep * 0.5) / speedX)
		local finished, victim, hit = Ballistics.advance(projectile, weapon, approachDt)
		assert(not finished and victim == nil and hit == nil, "Projectile finished before narrow surface")
		speedX = projectile.velocity.X
		assert(speedX > 0 and speedX < math.huge, "Projectile lost forward speed")
		fullStep = speedX * DT
		remaining = surfaceX - projectile.position.X
	end
	assert(remaining > 0 and fullStep > remaining + thickness, "Crossing step must span narrow surface")
	return Ballistics.advance(projectile, weapon, DT)
end

local function check()
	-- Jumping in place preserves accuracy. Sprinting and portal exits stay
	-- bounded, and aiming down sights reduces the moving cone.
	local run = Vector3.new(24, 0, 0)
	local hip = Accuracy.movement(run, false)
	local aimed = Accuracy.movement(run, true)
	assert(Accuracy.movement(Vector3.zero, false) == 0, "Stationary marksman has no penalty")
	assert(Accuracy.movement(Vector3.yAxis * 80, true) == 0, "Ignore vertical speed")
	assert(hip > aimed and aimed > 0, "Moving aim is steadier than moving hip fire")
	assert(Accuracy.movement(-run * 8, false) == hip, "High lateral speeds stay capped")
	assert(near(Accuracy.movement(Vector3.zAxis * 24, true), aimed, 1e-6), "Strafing in either axis agrees")
	assert(Accuracy.movement(run * 0.5, false) < hip, "Partial movement has a smaller penalty")

	local origin = Vector3.new(0, 5000, 0)
	local direction = Vector3.xAxis
	local function part(
		parent: Instance,
		name: string,
		distance: number,
		thickness: number?,
		height: number?,
		width: number?
	): Part
		local depth = thickness or 2
		local block = Instance.new("Part")
		block.Name = name
		block.Size = Vector3.new(depth, height or 64, width or 64)
		block.Anchored = true
		block.Position = origin + direction * (distance + depth * 0.5)
		block.Parent = parent
		return block
	end

	local shooter = Instance.new("Model")
	shooter.Parent = fixture
	part(shooter, "Arm", 1)

	local target = Instance.new("Model")
	target.Parent = fixture
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.Parent = target
	local root = part(target, "HumanoidRootPart", 60)
	local hat = Instance.new("Accessory")
	hat.Parent = target
	part(hat, "Handle", 10)
	local head = part(target, "Head", 20)

	local weapon = table.clone(Combat.Weapons[1])
	weapon.spread = 4
	weapon.adsSpread = 0
	weapon.pellets = 1
	weapon.range = 100
	weapon.falloffStart = 20
	weapon.minFactor = 0.5
	weapon.damage = 20
	weapon.headMultiplier = 2

	-- Finite launch speed, exact spawn origin, and ADS alignment.
	local headProjectiles = Ballistics.launch(shooter, origin, direction, weapon, true, 1)
	assert(#headProjectiles == 1, "Single projectile for rifle")
	local headShot = headProjectiles[1]
	local initialSpeed = headShot.velocity.Magnitude
	assert(headShot.position == origin, "Projectile starts at origin")
	assert(initialSpeed > 0 and initialSpeed < math.huge, "Projectile flies at finite speed")
	assert(headShot.velocity.Unit:Dot(direction) >= 1 - 1e-5, "ADS shot follows aim")

	-- Skip shooter and accessory hat, hit head with multiplier and opposing direction.
	local headFinished, headVictim, headHit, headTraveled, headStepDir = advanceToEnd(headShot, weapon)
	assert(headFinished and headVictim == root and headHit ~= nil, "Skip shooter and hat to hit head")
	if not headHit then
		error("Missing head hit payload")
	end
	assert(headHit.headshot, "Head hit flagged as headshot")
	assert(near(headShot.position.X, origin.X + 20, 0.05), "Head hit lands at head front face")
	local expectedHead = expectedDamage(
		headTraveled,
		weapon.damage,
		weapon.falloffStart,
		weapon.range,
		weapon.minFactor,
		weapon.headMultiplier
	)
	assert(near(headHit.damage, expectedHead, 0.25), "Headshot damage matches distance falloff")
	assert(near(headHit.damage, 40, 0.5), "Headshot damage near 40 before falloff")
	assert(near(headHit.direction.Magnitude, 1, 1e-3), "Hit direction is unit length")
	assert(headHit.direction:Dot(-headStepDir) >= 0.95, "Hit direction opposes flight")

	-- Positive travel delay and linear body falloff after disabling head.
	head.CanCollide = false
	head.CanQuery = false

	local bodyShot = Ballistics.launch(shooter, origin, direction, weapon, true, 1, 0)[1]
	local delayFinished, delayVictim, delayHit = Ballistics.advance(bodyShot, weapon, DT)
	assert(
		not delayFinished and delayVictim == nil and delayHit == nil,
		"No hit at 60 studs after first 1/60s"
	)
	assert(
		bodyShot.position.X > origin.X and bodyShot.position.X < origin.X + 60,
		"Projectile advances in flight"
	)

	local bodyFinished, bodyVictim, bodyHit, bodyTraveled, bodyStepDir = advanceToEnd(bodyShot, weapon)
	assert(bodyFinished and bodyVictim == root and bodyHit ~= nil, "Body shot hits root after travel delay")
	if not bodyHit then
		error("Missing body hit payload")
	end
	assert(not bodyHit.headshot, "Body hit is not a headshot")
	assert(near(bodyShot.position.X, origin.X + 60, 0.05), "Body hit lands at root front face")
	local expectedBody =
		expectedDamage(bodyTraveled, weapon.damage, weapon.falloffStart, weapon.range, weapon.minFactor, 1)
	assert(near(bodyHit.damage, expectedBody, 0.5), "Linear body falloff matches traveled distance")
	assert(
		bodyHit.damage < weapon.damage and bodyHit.damage >= weapon.damage * weapon.minFactor,
		"Falloff applied"
	)
	assert(bodyHit.direction:Dot(-bodyStepDir) >= 0.95, "Body hit direction opposes flight")

	-- Gravity pulls horizontal projectile downward over flight.
	local gravityWeapon = table.clone(weapon)
	gravityWeapon.range = math.max(weapon.range, initialSpeed * 0.25)
	local backward = -direction
	local gravityShot = Ballistics.launch(shooter, origin, backward, gravityWeapon, true, 10)[1]
	local initialVelocity = gravityShot.velocity
	assert(gravityShot.velocity.Unit:Dot(backward) >= 1 - 1e-5, "Gravity shot starts horizontal")
	local gDone1, gVictim1, gHit1 = Ballistics.advance(gravityShot, gravityWeapon, DT)
	assert(not gDone1 and gVictim1 == nil and gHit1 == nil, "Gravity shot airborne after step 1")
	local gDone2, gVictim2, gHit2 = Ballistics.advance(gravityShot, gravityWeapon, DT)
	assert(not gDone2 and gVictim2 == nil and gHit2 == nil, "Gravity shot airborne after step 2")
	assert(gravityShot.position.X < origin.X, "Gravity shot travels forward")
	assert(gravityShot.velocity.Y < initialVelocity.Y, "Gravity decreases vertical velocity")
	assert(gravityShot.position.Y < origin.Y, "Gravity drops projectile height")

	-- A target crossing the lane AFTER launch can intercept a bullet. The
	-- same round misses if that target steps aside before it arrives.
	local across = Vector3.zAxis * 80
	local start = root.Position
	root.Position = start + across
	local entering = Ballistics.launch(shooter, origin, direction, weapon, true, 90)[1]
	assert(not Ballistics.advance(entering, weapon, DT), "Round airborne before target enters")
	root.Position = start
	local enteredDone, enteredTarget = advanceToEnd(entering, weapon)
	assert(enteredDone and enteredTarget == root, "Target entering the lane intercepts the round")
	local consumed, repeatTarget, repeatHit = Ballistics.advance(entering, weapon, DT)
	assert(consumed and not repeatTarget and not repeatHit, "Spent projectile cannot deal damage twice")
	local leaving = Ballistics.launch(shooter, origin, direction, weapon, true, 91)[1]
	assert(not Ballistics.advance(leaving, weapon, DT), "Round airborne before target leaves")
	root.Position = start + across
	local leftDone, leftTarget = advanceToEnd(leaving, weapon)
	assert(leftDone and not leftTarget and not leaving.impactNormal, "Target clears the lane before arrival")
	assert(near(leaving.traveled, weapon.range, 0.01), "Miss expires at maximum range")
	root.Position = start

	-- A long frame must follow the curved path. A single chord from launch
	-- to the end of this frame passes below the small suspended plate.
	local profile = Profiles[weapon.name]
	local flight = 0.1
	local plate = part(fixture, "ArcPlate", -initialSpeed * flight, 0.1, 0.12, 1)
	plate.Position -= Vector3.yAxis * (0.5 * profile.gravity * flight * flight)
	local arcShot = Ballistics.launch(shooter, origin, backward, gravityWeapon, true, 92)[1]
	local arcDone = Ballistics.advance(arcShot, gravityWeapon, flight * 2)
	assert(arcDone and arcShot.impactNormal, "Long frame sweeps the full arc through the small plate")
	plate:Destroy()

	-- Every production gun needs a matching profile. Verify launch and travel
	-- with the same seeded cone the observer uses for tracers.
	for _, gun in Combat.Weapons do
		local round = Ballistics.launch(shooter, origin, backward, gun, true, 93)[1]
		local speed = Profiles[gun.name].speed
		assert(near(round.velocity.Magnitude, speed, 0.01), "Configured launch speed")
		local predicted = origin + round.velocity * (DT * 3) + round.acceleration * (0.5 * (DT * 3) ^ 2)
		assert(not Ballistics.advance(round, gun, DT * 3), "Round still airborne after 50 ms")
		assert((round.position - predicted).Magnitude < 0.005, "Shared trajectory matches free flight")
	end

	-- Single segment hits narrow wall (no victim).
	local narrowThickness = math.clamp(initialSpeed * DT * 0.1, 0.05, 0.2)
	local wall = part(fixture, "Wall", 5, narrowThickness)
	local wallShot = Ballistics.launch(shooter, origin, direction, weapon, true, 2)[1]
	local wallFinished, wallVictim = stepToNarrowSurface(wallShot, weapon, origin.X + 5, narrowThickness)
	assert(wallFinished and wallVictim == nil, "Narrow wall blocks shot without victim")
	assert(near(wallShot.position.X, origin.X + 5, 0.05), "Narrow wall stops projectile at front face")
	assert(
		wallShot.impactNormal and wallShot.impactNormal:Dot(-direction) > 0.99,
		"Impact normal faces shooter"
	)
	assert(wallShot.impactMaterial == wall.Material, "Surface material survives the sweep")
	wall:Destroy()

	-- Single segment hits narrow target.
	local narrowTarget = Instance.new("Model")
	narrowTarget.Parent = fixture
	local narrowHumanoid = Instance.new("Humanoid")
	narrowHumanoid.RequiresNeck = false
	narrowHumanoid.Parent = narrowTarget
	local narrowRoot = part(narrowTarget, "HumanoidRootPart", 15, narrowThickness)
	local narrowShot = Ballistics.launch(shooter, origin, direction, weapon, true, 11)[1]
	local narrowDone, narrowVictim, narrowHit =
		stepToNarrowSurface(narrowShot, weapon, origin.X + 15, narrowThickness)
	assert(narrowDone and narrowVictim == narrowRoot and narrowHit ~= nil, "Segment hits narrow target")
	assert(near(narrowShot.position.X, origin.X + 15, 0.05), "Narrow target hit lands on front face")
	narrowTarget:Destroy()

	-- Same-seed reproducibility, spread cone, and distinct shot variation.
	local vertical = Vector3.yAxis
	local traceProjectiles = Ballistics.launch(shooter, origin, vertical, weapon, false, 4)
	local replayProjectiles = Ballistics.launch(shooter, origin, vertical, weapon, false, 4)
	local otherProjectiles = Ballistics.launch(shooter, origin, vertical, weapon, false, 5)
	assert(
		#traceProjectiles == 1 and #replayProjectiles == 1 and #otherProjectiles == 1,
		"Single vertical shot"
	)
	local traceShot = traceProjectiles[1]
	local replayShot = replayProjectiles[1]
	local otherShot = otherProjectiles[1]
	assert(traceShot.position == replayShot.position, "Same seed matches spawn position")
	assert(traceShot.velocity == replayShot.velocity, "Same seed matches launch velocity")
	assert(traceShot.velocity ~= otherShot.velocity, "Distinct shots vary launch velocity")
	assert(
		traceShot.velocity.Unit:Dot(vertical) >= math.cos(math.rad(weapon.spread)) - 1e-5,
		"Spread within cone"
	)

	local missDone, missVictim, missHit = advanceToEnd(traceShot, weapon)
	local replayDone, replayVictim, replayHit = advanceToEnd(replayShot, weapon)
	local otherDone = advanceToEnd(otherShot, weapon)
	assert(missDone and replayDone and otherDone, "Open-sky shots finish within range")
	assert(not missVictim and not missHit and not replayVictim and not replayHit, "Open-sky shots miss")
	assert(traceShot.position == replayShot.position, "Replay matches predicted miss")
	assert(traceShot.position ~= otherShot.position, "Distinct shots vary endpoint")

	-- Shotgun spread cone, centered pellet, and accumulated per-pellet falloff.
	weapon.pellets = 8
	local pellets = Ballistics.launch(shooter, origin, direction, weapon, false, 3)
	assert(#pellets == weapon.pellets, "Shotgun launches all pellets")
	assert(pellets[1].velocity.Unit:Dot(direction) >= 1 - 1e-5, "Center pellet follows aim")
	local minDot = math.cos(math.rad(weapon.spread)) - 1e-5
	local totalDamage = 0
	local totalExpected = 0
	for i, pellet in pellets do
		assert(pellet.position == origin, "Pellet spawns at origin")
		assert(pellet.velocity.Unit:Dot(direction) >= minDot, "Pellet within spread cone")
		local done, victim, hit, traveled = advanceToEnd(pellet, weapon)
		assert(done and victim == root and hit ~= nil, "Pellet hits target root")
		if not hit then
			error("Missing pellet hit payload")
		end
		if i == 1 then
			assert(near(pellet.position.X, origin.X + 60, 0.05), "Center pellet lands at root front face")
			assert(near(pellet.position.Z, origin.Z, 1e-3), "Center pellet stays centered horizontally")
		end
		totalDamage += hit.damage
		totalExpected += expectedDamage(
			traveled,
			weapon.damage,
			weapon.falloffStart,
			weapon.range,
			weapon.minFactor,
			1
		)
	end
	assert(near(totalDamage, totalExpected, 0.75), "Accumulate falloff per pellet")
	assert(totalDamage > 110 and totalDamage <= 120 + 1e-4, "Total pellet damage reflects falloff")
	assert(humanoid.Health == 100, "No direct damage")
end

local ok, message = pcall(check)
fixture:Destroy()
assert(ok, tostring(message))
print("Ballistics checks passed")
