--!nocheck
-- Shots judged against where players were: the real Rewind, Ballistics and RewindMath in a made-up world.
-- Run with lune run tests/RewindShots.luau.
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
			elseif
				params.ExcludeInstances
				and (
					table.find(params.ExcludeInstances, wall.instance)
					or table.find(params.ExcludeInstances, wall.instance.Parent)
				)
			then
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

local now = 0
local players = {}
local Players = {
	GetPlayers = function()
		return players
	end,
}
local shared = { Config = {} }
local function env()
	return {
		game = {
			GetService = function(_, name)
				return if name == "Players" then Players else { Shared = shared }
			end,
		},
		script = { Parent = {} },
		workspace = workspace,
		require = function(module)
			return module
		end,
		time = function()
			return now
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
	}
end
local function load(path, extra)
	local environment = env()
	for key, value in extra or {} do
		environment[key] = value
	end
	return luau.load(fs.readFile(path), { debugName = path, injectGlobals = true, environment = environment })()
end

shared.Config.Combat = {}
shared.LoadoutInfo = load("src/shared/LoadoutInfo.luau")
shared.Config.Specials = load("src/shared/Config/Specials.luau")
shared.Config.Projectile = load("src/shared/Config/Projectile.luau")
shared.Config.Portals = load("src/shared/Config/Portals.luau")
shared.Config.HitRewind = load("src/shared/Config/HitRewind.luau")
shared.LoadoutInfo = load("src/shared/LoadoutInfo.luau")
shared.PortalMath = load("src/shared/PortalMath.luau")
shared.RewindMath = load("src/shared/RewindMath.luau")
local trips = 0
shared.PortalState = function()
	return {
		GetAttribute = function()
			return trips
		end,
	}
end
local Ballistics = load("src/simulation/Combat/Ballistics.luau")
-- No lift cars here.
local lifts = {
	cars = function()
		return {}
	end,
	cast = function()
		return nil
	end,
}
local Rewind = load("src/simulation/Combat/Rewind.luau", {
	script = { Parent = { Ballistics = Ballistics, Parent = { Lifts = lifts } } },
})

-- One player, a single 2 x 4 x 2 part, walking along X at 30 studs a second, 20 studs down -Z.
local character = {}
local part = { CanQuery = true, Size = Vector3.new(2, 4, 2), Parent = character, Material = "Plastic" }
function part:IsA()
	return true
end
local humanoid = { Health = 100 }
function character:FindFirstChild()
	return part
end
function character:FindFirstChildOfClass()
	return humanoid
end
function character:GetChildren()
	return { part }
end
function part:GetAttribute()
	return nil
end
function part:FindFirstAncestorWhichIsA()
	return nil
end
character.IsA = function()
	return true
end
part.FindFirstChild = nil
players[1] = { Character = character, Parent = Players }
local function place(x)
	part.Position = Vector3.new(x, 0, -20)
	part.CFrame = CFrame.new(part.Position)
	walls[1] = { min = part.Position - part.Size / 2, max = part.Position + part.Size / 2, instance = part }
end
for step = 0, 30 do
	now = step / 60
	place(step / 2)
	Rewind.record(now)
end

local weapon = {
	name = "Relay",
	pellets = 1,
	spread = 0,
	adsSpread = 0,
	range = 100,
	falloffStart = 20,
	minFactor = 0.5,
	damage = 20,
	headMultiplier = 2,
}
-- Fire at x and fly to the end. Returns what stopped it.
local function fire(x, delay)
	local projectile = Ballistics.launch({}, Vector3.new(x, 0, 0), -Vector3.zAxis, weapon, true, 1)[1]
	projectile.rewound = if delay then Rewind.view({}, delay) else nil
	for _ = 1, 100 do
		if Ballistics.advance(projectile, weapon, 1 / 60) then
			break
		end
	end
	return projectile
end
local function struck(x, delay)
	-- The part is no Model child with a Humanoid here, so what was struck shows in where the bullet stopped.
	local at = fire(x, delay).position
	return at.Z
end
local function near(actual, expected, message)
	assert(math.abs(actual - expected) < 0.05, `{message}: got {actual}, wanted {expected}`)
end

-- The history kept reaches back over the longest delay a shot can be given: the cap plus its one step.
do
	local Config, Math = shared.Config.HitRewind, shared.RewindMath
	local history = Math.history(Config.Steps)
	for step = 0, 120 do
		Math.push(history, step / 60, Vector3.new(step / 2, 0, 0), 0, Config.Jump)
	end
	local longest = Math.delay(nil, 2, 5, Config) + 1 / 60
	local older, newer = Math.sample(history, 120 / 60 - longest)
	assert(older and older ~= newer, "the history is shorter than the longest rewind")
end

-- Now the player is at x = 15. 0.25 s ago (15 steps) at x = 7.5.
near(struck(15, nil), -19, "switched off, the shot meets the player where they are")
near(struck(7.5, nil), -100, "switched off, the old place is empty")
near(struck(7.5, 0.25), -19, "the old place is hit")
near(struck(15, 0.25), -100, "and the present place is not")

walls[2] = {
	min = Vector3.new(0, -10, -11),
	max = Vector3.new(30, 10, -10),
	instance = {
		FindFirstAncestorWhichIsA = function() end,
	},
}
near(struck(7.5, 0.25), -10, "a wall standing now stops the shot")
walls[2].min, walls[2].max = Vector3.new(0, -10, -31), Vector3.new(30, 10, -30)
near(struck(7.5, 0.25), -19, "a wall behind the old place does not")
walls[2] = nil

trips = 1
Rewind.record(now)
near(struck(7.5, 0.25), -100, "a portal trip forgets the old places")
near(struck(15, 0.25), -19, "and leaves the new one")

humanoid.Health = 0
Rewind.record(now)
near(struck(15, 0.25), -19, "a dead body is hit where it lies")
assert(#Rewind.view({}, 0.25).bodies() == 0, "and is no longer tracked")

-- Through a linked pair: from z = 1.5 into a portal at z = 5, out at z = 0 facing -Z, so the shot carries on down -Z.
local entry =
	{ cframe = CFrame.lookAt(Vector3.new(0, 0, 5), Vector3.zero), size = Vector2.new(6.5, 9), part = {} }
local exit = { cframe = CFrame.lookAt(Vector3.zero, -Vector3.zAxis), size = Vector2.new(6.5, 9), part = {} }
entry.exit, exit.exit = exit, entry
local function through(delay)
	local projectile = Ballistics.launch({}, Vector3.new(0, 0, 1.5), Vector3.zAxis, weapon, true, 1)[1]
	projectile.rewound = Rewind.view({}, delay)
	for _ = 1, 100 do
		if Ballistics.advance(projectile, weapon, 1 / 60, { entry, exit }) then
			break
		end
	end
	assert(#projectile.crossings == 1, "one hop")
	return projectile
end
-- Walk past the line again, 20 studs beyond the exit. 23 steps ago the player was in the line of the shot.
humanoid.Health = 100
for step = 0, 30 do
	now = 1 + step / 60
	place((step - 7) / 2)
	Rewind.record(now)
end
near(through(23 / 60).position.Z, -19, "beyond the exit the old place is hit")
near(through(0).position.Z, -96.5, "and missed with no delay")

-- Standing in the exit's opening, then gone 10 studs aside.
local function stand(from, to, x)
	trips += 1
	for step = from, to do
		now = step / 60
		part.Position = Vector3.new(x(step), 0, 0)
		part.CFrame = CFrame.new(part.Position)
		walls[1] =
			{ min = part.Position - part.Size / 2, max = part.Position + part.Size / 2, instance = part }
		Rewind.record(now)
	end
end
local view = Rewind.view({}, 10 / 60)
stand(200, 220, function(step)
	return if step < 215 then 0 else 6
end)
assert(view.holding(Vector3.zero, -Vector3.zAxis, {}), "someone who was across the exit is caught")
near(through(10 / 60).traveled, 3.5, "and stops the shot there")
stand(300, 320, function(step)
	return if step < 315 then 6 else 0
end)
assert(not view.holding(Vector3.zero, -Vector3.zAxis, {}), "someone only now across it is not")

-- A shooter close behind someone: the eye is inside where they were, and they have since run on.
local function walk(from, to, x, z)
	trips += 1
	for step = from, to do
		now = step / 60
		part.Position = Vector3.new(x(step), 0, z(step))
		part.CFrame = CFrame.new(part.Position)
		walls[1] =
			{ min = part.Position - part.Size / 2, max = part.Position + part.Size / 2, instance = part }
		Rewind.record(now)
	end
end
walk(400, 420, function(step)
	return if step < 415 then 0 else 6
end, function()
	return 0
end)
-- A teammate or an enemy: the sweep treats both alike, and damage is decided afterwards.
local function fireFrom(direction, delay)
	local projectile = Ballistics.launch({}, Vector3.zero, direction, weapon, true, 1)[1]
	projectile.rewound = Rewind.view({}, delay)
	for _ = 1, 100 do
		if Ballistics.advance(projectile, weapon, 1 / 60) then
			break
		end
	end
	return projectile
end
for _, direction in { -Vector3.zAxis, Vector3.zAxis, -Vector3.xAxis, Vector3.yAxis } do
	local shot = fireFrom(direction, 10 / 60)
	near(shot.traveled, 100, `from inside an old body the shot flies on, toward {direction}`)
	assert(not shot.impactPart, "and hits nobody, also when fired away from them")
end

-- But an old pose that moves over a bullet already in flight still stops it. The first step ends at z = -14.17.
walk(500, 540, function(step)
	return if step <= 520 then 6 else 0
end, function()
	return -850 / 60
end)
now = 520 / 60
local flying = Ballistics.launch({}, Vector3.zero, -Vector3.zAxis, weapon, true, 1)[1]
flying.rewound = Rewind.view({}, now - 520 / 60)
assert(not Ballistics.advance(flying, weapon, 1 / 60), "nothing there on the first step")
now = 521 / 60
assert(Ballistics.advance(flying, weapon, 1 / 60), "moved over on the second")
near(flying.traveled, 850 / 60, "and stops it where it is")
assert(flying.impactPart == part, "on that body")

-- A hat in the way is left out of the rest of the shot, also by the list the rewound cast keeps for a step.
local hat = {}
walls[2] = {
	min = Vector3.new(-1, -1, 4),
	max = Vector3.new(1, 1, 5),
	instance = {
		Parent = hat,
		FindFirstAncestorWhichIsA = function()
			return hat
		end,
	},
}
near(fireFrom(Vector3.zAxis, 0).traveled, 100, "the shot goes on past a hat")
walls[2] = nil

print("Rewind shot checks passed")
