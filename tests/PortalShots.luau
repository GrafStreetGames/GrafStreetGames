--!nocheck
-- Shots through portals, with the real Ballistics and portal maths in a made-up world.
-- Run with lune run tests/PortalShots.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Vector2 = roblox.Vector3, roblox.CFrame, roblox.Vector2

local walls = {} -- { min, max, instance }
local workspace = {}

-- Axis-aligned boxes. A ray that starts inside one passes out of it, as in Roblox.
function workspace:Raycast(origin, displacement, params)
	local best
	for _, wall in walls do
		if params then
			if params.FilterType == roblox.Enum.RaycastFilterType.Include then
				if not table.find(params.FilterDescendantsInstances, wall.instance) then
					continue
				end
			elseif params.ExcludeInstances and table.find(params.ExcludeInstances, wall.instance) then
				continue
			end
		end
		local enter, leave, axis = -math.huge, math.huge, "X"
		for _, key in { "X", "Y", "Z" } do
			local o, d = origin[key], displacement[key]
			if math.abs(d) < 1e-9 then
				if o < wall.min[key] or o > wall.max[key] then
					enter = math.huge
				end
			else
				local a, b = (wall.min[key] - o) / d, (wall.max[key] - o) / d
				if a > b then
					a, b = b, a
				end
				if a > enter then
					enter, axis = a, key
				end
				leave = math.min(leave, b)
			end
		end
		if enter >= 0 and enter <= 1 and enter <= leave and (not best or enter < best.fraction) then
			local normal = Vector3.new(
				if axis == "X" then -math.sign(displacement.X) else 0,
				if axis == "Y" then -math.sign(displacement.Y) else 0,
				if axis == "Z" then -math.sign(displacement.Z) else 0
			)
			best = {
				fraction = enter,
				Instance = wall.instance,
				Position = origin + displacement * enter,
				Distance = displacement.Magnitude * enter,
				Normal = normal,
				Material = "Plastic",
			}
		end
	end
	return best
end

local modules = {}
local players = {}
local shared = {
	Config = {},
}
local replicated = { Shared = shared }
local game = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return replicated
		end
		return {
			GetPlayerByUserId = function(_, id)
				return players[id]
			end,
		}
	end,
}

local function load(path)
	return luau.load(fs.readFile(path), {
		debugName = path,
		injectGlobals = true,
		environment = {
			game = game,
			workspace = workspace,
			require = function(module)
				return module
			end,
			Vector3 = Vector3,
			Vector2 = Vector2,
			CFrame = CFrame,
			Enum = roblox.Enum,
			Color3 = roblox.Color3,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Random = {
				new = function()
					return {
						NextNumber = function()
							return 0.5
						end,
					}
				end,
			},
		},
	})()
end

shared.Config.Combat = {}
shared.LoadoutInfo = load("src/shared/LoadoutInfo.luau")
shared.Config.Specials = load("src/shared/Config/Specials.luau")
shared.Config.Projectile = load("src/shared/Config/Projectile.luau")
shared.Config.Portals = load("src/shared/Config/Portals.luau")
shared.LoadoutInfo = load("src/shared/LoadoutInfo.luau")
shared.PortalMath = load("src/shared/PortalMath.luau")
local Ballistics = load("src/simulation/Combat/Ballistics.luau")
local Config = shared.Config.Portals
local PortalMath = shared.PortalMath
-- A copy of the config that the test may change.
local rules = table.clone(Config)
shared.Config.Portals = rules
local PortalShots = load("src/shared/PortalShots.luau")

local SIZE = Vector2.new(6.5, 9)
local function portal(at, facing, owner)
	return {
		cframe = CFrame.lookAt(at, at + facing),
		size = SIZE,
		part = {
			GetAttribute = function()
				return owner or 1
			end,
		},
	}
end
local function link(a, b)
	a.exit, b.exit = b, a
	return a, b
end
local function near(a, b, tolerance, message)
	local off = if type(a) == "number" then math.abs(a - b) else (a - b).Magnitude
	assert(off <= tolerance, `{message}: expected {b}, got {a}`)
end

local X, Z = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
local weapon = {
	name = "Relay",
	pellets = 1,
	spread = 0,
	adsSpread = 0,
	range = 200,
	falloffStart = 20,
	minFactor = 0.5,
	damage = 20,
	headMultiplier = 2,
}

local function fire(origin, direction, portals, dt, gun)
	local projectile = Ballistics.launch({}, origin, direction, gun or weapon, true, 1)[1]
	local victim, hit
	for _ = 1, 2000 do
		local finished
		finished, victim, hit = Ballistics.advance(projectile, gun or weapon, dt, portals)
		if finished then
			return projectile, victim, hit
		end
	end
	error("never finished")
end

-- One hop: into the wall at x = 0, out of a wall facing +Z, then 200 studs of open air.
local a, b = link(portal(Vector3.zero, X), portal(Vector3.new(500, 0, 0), Z))
local ends = {}
for _, rate in { 30, 60, 120 } do
	local shot = fire(Vector3.new(30, 0, 0), -X, { a, b }, 1 / rate)
	near(shot.traveled, weapon.range, 1e-3, "range is flown distance")
	assert(#shot.crossings == 1, "one hop")
	local crossing = shot.crossings[1]
	near(crossing.velocityOut.Magnitude, crossing.velocityIn.Magnitude, 1e-3, "speed is kept")
	near(crossing.from, Vector3.new(0, crossing.from.Y, 0), 1e-3, "enters the opening")
	near(crossing.to, Vector3.new(500, crossing.from.Y, 0), 1e-2, "leaves the other")
	near(crossing.age, 30 / 850, 2e-3, "flight time at the hop")
	table.insert(ends, shot.position)
end
near(ends[1], ends[2], 0.01, "30 and 60 steps agree")
near(ends[3], ends[2], 0.01, "120 and 60 steps agree")

-- Range and the hop limit, between two facing walls 10 apart.
local c, d = link(portal(Vector3.zero, X), portal(Vector3.new(10, 0, 0), -X))
for _, hops in { 0, 1, 4 } do
	local gun = table.clone(weapon)
	gun.range = if hops == 0 then 4 else hops * 10
	local shot = fire(Vector3.new(5, 0, 0), -X, { c, d }, 1 / 60, gun)
	assert(#shot.crossings == hops, `{#shot.crossings} hops, wanted {hops}`)
	near(shot.traveled, gun.range, 1e-3, "range with hops")
end
-- The fifth portal is plain wall.
walls = {
	{
		min = Vector3.new(-2, -20, -20),
		max = Vector3.new(0, 20, 20),
		instance = { Parent = nil, FindFirstAncestorWhichIsA = function() end },
	},
	{
		min = Vector3.new(10, -20, -20),
		max = Vector3.new(12, 20, 20),
		instance = { Parent = nil, FindFirstAncestorWhichIsA = function() end },
	},
}
local stopped = fire(Vector3.new(5, 0, 0), -X, { c, d }, 1 / 60)
assert(#stopped.crossings == rules.MaxShotHops and stopped.impactNormal, "the fifth portal is solid")
near(stopped.traveled, 45, 0.01, "stopped at the fifth")
walls = {}

-- A target behind the exit: falloff by flown distance, direction against the last leg, one hit only.
local model
local root = {
	IsA = function(_, class)
		return class == "BasePart"
	end,
}
model = {
	IsA = function(_, class)
		return class == "Model"
	end,
	FindFirstChildOfClass = function()
		return true
	end,
	FindFirstChild = function(_, name)
		return if name == "HumanoidRootPart" then root else nil
	end,
}
root.Parent = model
root.FindFirstAncestorWhichIsA = function() end
walls = { { min = Vector3.new(498, -5, 40), max = Vector3.new(502, 5, 42), instance = root } }
local shot, victim, hit = fire(Vector3.new(30, 0, 0), -X, { a, b }, 1 / 60)
assert(victim == root and hit, "hit through the portal")
near(shot.traveled, 70, 0.05, "flown distance")
near(hit.damage, 20 * (1 - (shot.traveled - 20) / 180 * 0.5), 1e-3, "falloff by flown distance")
assert(hit.direction:Dot(-Z) > 0.99, `hit direction points back at the exit: {hit.direction}`)
local again, secondVictim = Ballistics.advance(shot, weapon, 1 / 60, { a, b })
assert(again and not secondVictim, "one hit per round")

-- Without portals the same shot is plain flight.
local plain, noVictim = fire(Vector3.new(30, 0, 0), -X, nil, 1 / 60)
assert(#plain.crossings == 0 and not noVictim, "no portals, no hop")

-- The portal closes while the round is in the air.
local flying = Ballistics.launch({}, Vector3.new(30, 0, 0), -X, weapon, true, 1)[1]
assert(not Ballistics.advance(flying, weapon, 1 / 60, { a, b }))
Ballistics.advance(flying, weapon, 0.1, {})
assert(#flying.crossings == 0, "a closed portal lets nothing through")
walls = {}

-- Whose portals let shots through.
local me = { UserId = 1, Neutral = false, Team = "red" }
local mate = { UserId = 2, Neutral = false, Team = "red" }
local enemy = { UserId = 3, Neutral = false, Team = "blue" }
players = { me, mate, enemy }
local placed = {}
for owner = 1, 3 do
	local first, second = link(portal(Vector3.zero, X, owner), portal(Vector3.new(9, 0, 0), X, owner))
	table.insert(placed, first)
	table.insert(placed, second)
end
table.insert(placed, portal(Vector3.zero, X, 1)) -- no exit
for rule, count in { Everyone = 6, Team = 4, Owner = 2, Nobody = 0 } do
	rules.ShotsThrough = rule
	local open = #PortalShots.open(me, placed)
	assert(open == count, `{rule}: {open} portals, wanted {count}`)
end

-- The eye through the plane while the body is in front, and walking out backwards: the same rule.
local body, eye = Vector3.new(0.4, 0, 0), Vector3.new(-0.2, 1.5, 0)
local from, ray = PortalShots.fromEye({ a, b }, body, eye, -X)
near(from, PortalMath.transform(a.cframe, b.cframe) * eye, 1e-4, "eye moved through")
assert(ray:Dot(Z) > 0.99, "ray turned")
local kept = PortalShots.fromEye({ a, b }, body, Vector3.new(0.1, 1.5, 0), -X)
assert(kept == Vector3.new(0.1, 1.5, 0), "eye in front stays")
local far = PortalShots.fromEye({ a, b }, Vector3.new(-2, 0, 0), eye, -X)
assert(far == eye, "a body behind the wall is not at the portal")
local beside = PortalShots.fromEye({ a, b }, Vector3.new(0.4, 0, 8), Vector3.new(-0.2, 1.5, 8), -X)
assert(beside == Vector3.new(-0.2, 1.5, 8), "beside the opening")
local backwards = PortalShots.fromEye({ a, b }, Vector3.new(500, 0, 0.4), Vector3.new(500, 1.5, -0.2), Z)
near(backwards, PortalMath.transform(b.cframe, a.cframe) * Vector3.new(500, 1.5, -0.2), 1e-4, "out backwards")

-- Someone standing in the exit's opening, across its plane: the round comes out inside their body.
walls = {}
local exitWall = {
	min = Vector3.new(498, -20, -1),
	max = Vector3.new(502, 20, 0),
	instance = { Parent = nil, FindFirstAncestorWhichIsA = function() end },
}
local function body(centre, depth)
	return {
		min = Vector3.new(498, -5, centre - depth / 2),
		max = Vector3.new(502, 5, centre + depth / 2),
		instance = root,
	}
end
for _, at in { 0, 0.2, 0.4 } do
	for _, rate in { 30, 60, 120 } do
		walls = { exitWall, body(at, 1) }
		local round, struck, result = fire(Vector3.new(30, 0, 0), -X, { a, b }, 1 / rate)
		assert(struck == root and result, `a body {at} in front of the exit is hit`)
		near(round.traveled, 30, 0.05, "no distance added for a body on the plane")
		assert(result.direction:Dot(-Z) > 0.99, "hit direction points back at the exit")
		assert(#round.crossings == 1, "the tracer still hops")
	end
end
-- Also when the trip uses up the last of the range.
walls = { exitWall, body(0.2, 1) }
local short = table.clone(weapon)
short.range = 30.05
local _, atEnd = fire(Vector3.new(30, 0, 0), -X, { a, b }, 1 / 60, short)
assert(atEnd == root, "hit at the very end of the range")
-- Wholly behind the exit's plane, and behind its wall: not hit.
for _, at in { -0.6, -2 } do
	walls = { body(at, 1), exitWall }
	local _, struck = fire(Vector3.new(30, 0, 0), -X, { a, b }, 1 / 60)
	assert(not struck, `a body at {at} is behind the exit and safe`)
end
walls = {}

-- The aim just after a trip: the old one is turned, one the camera already turned is left alone.
local old = Vector3.new(0, 0, -1)
local fresh, isOld = PortalShots.freshLook(old, old, math.pi)
assert(isOld and fresh:Dot(Z) > 0.999, "old aim is turned")
local nudged, stillOld = PortalShots.freshLook(Vector3.new(0.1, 0, -1).Unit, old, math.pi / 2)
assert(stillOld and nudged:Dot(-X) > 0.99, "old aim with the mouse moving")
local turned, again = PortalShots.freshLook(Z, old, math.pi)
assert(not again and turned == Z, "a camera that has turned is left alone")

-- The last aim is only remembered near a linked opening.
local mouth = { cframe = CFrame.new(0, 0, 0), exit = {} }
assert(PortalShots.isNear({ mouth }, Vector3.new(0, 0, 8)), "close to a linked portal")
assert(not PortalShots.isNear({ mouth }, Vector3.new(0, 0, 200)), "far from it")
assert(not PortalShots.isNear({ { cframe = mouth.cframe } }, Vector3.new(0, 0, 8)), "an unlinked portal")
assert(not select(2, PortalShots.freshLook(Z, Vector3.zero, math.pi)), "a forgotten aim turns nothing")

print("Portal shot checks passed")
