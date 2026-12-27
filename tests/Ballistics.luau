--!strict
-- Run in Studio's server command bar in a synced test place.
local storage = game:GetService("ReplicatedStorage")
local Ballistics = require(storage.Simulation.Combat.Ballistics)
local Combat = require(storage.Shared.Config.Combat)
local fixture = Instance.new("Folder")
fixture.Parent = workspace

local function check()
	local origin = Vector3.new(0, 5000, 0)
	local direction = Vector3.xAxis
	local function part(parent: Instance, name: string, distance: number)
		local block = Instance.new("Part")
		block.Name = name
		block.Size = Vector3.new(2, 16, 16)
		block.Anchored = true
		block.Position = origin + direction * (distance + 1)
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

	local point, hits = Ballistics.fire(shooter, origin, direction, weapon, true, 1)
	assert(point == origin + direction * 20 and hits[root].headshot, "Skip shooter and hat")
	assert(hits[root].damage == 40 and hits[root].direction == -direction, "Head damage and direction")
	head.CanCollide = false
	head.CanQuery = false
	local _, body = Ballistics.fire(shooter, origin, direction, weapon, true, 1)
	assert(not body[root].headshot and body[root].damage == 15, "Linear body falloff")
	local wall = part(fixture, "Wall", 5)
	local blocked, none = Ballistics.fire(shooter, origin, direction, weapon, true, 2)
	assert(blocked == origin + direction * 5 and next(none) == nil, "Wall blocks shot")
	wall:Destroy()

	local vertical = Vector3.yAxis
	local miss, touched = Ballistics.trace(shooter, origin, vertical, weapon, false, 4)
	local replay = Ballistics.fire(shooter, origin, vertical, weapon, false, 4)
	assert(not touched and miss == replay, "Replay matches predicted miss")
	assert((miss - origin).Unit:Dot(vertical) >= math.cos(math.rad(weapon.spread)), "Spread within cone")
	assert(miss ~= Ballistics.trace(shooter, origin, vertical, weapon, false, 5), "Distinct shots vary")

	weapon.pellets = 8
	local center, pellets = Ballistics.fire(shooter, origin, direction, weapon, false, 3)
	assert(center == origin + direction * 60, "Center pellet follows aim")
	assert(pellets[root].damage > 119 and pellets[root].damage <= 120, "Accumulate falloff per pellet")
	assert(humanoid.Health == 100, "No direct damage")
end

local ok, message = pcall(check)
fixture:Destroy()
assert(ok, tostring(message))
print("Ballistics checks passed")
