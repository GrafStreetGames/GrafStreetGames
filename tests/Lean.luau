--!strict
-- Run in a synced Studio test place on the server.
local storage = game:GetService("ReplicatedStorage")
local Lean = require(storage.Simulation.Combat.Lean)
local config = require(storage.Shared.Config.Lean)

local fixture = Instance.new("Folder")
fixture.Parent = workspace
local shooter = Instance.new("Model")
shooter.Parent = fixture
local head = Vector3.new(0, 5000, 0)
local forward = -Vector3.zAxis
local dt = 1 / 60

local function wall(parent: Instance, x: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = Vector3.new(0.05, 3, 3)
	part.Position = head + Vector3.xAxis * (x + part.Size.X / 2)
	part.Parent = parent
	return part
end

local function check()
	wall(shooter, 0.4)
	assert(Lean.offset(forward, 1) == Vector3.xAxis * config.distance, "Right lean follows the camera")
	assert(Lean.offset(forward, -1) == -Vector3.xAxis * config.distance, "Left lean mirrors right")
	assert(Lean.offset(Vector3.yAxis, 1) == Vector3.zero, "Vertical aim remains finite")
	assert(
		(Lean.offset(Vector3.new(1, 1, 0).Unit, 1) - Vector3.zAxis * config.distance).Magnitude < 1e-5,
		"Pitch preserves lateral reach"
	)
	assert(Lean.step(shooter, head, forward, 0, false, true, false, dt) == 0, "Hip fire stays centered")
	assert(Lean.step(shooter, head, forward, 0, true, true, true, dt) == 0, "Both keys cancel")

	local right = Lean.step(shooter, head, forward, 0, true, false, true, dt)
	local left = Lean.step(shooter, head, forward, 0, true, true, false, dt)
	assert(right > 0 and right < 1 and left == -right, "Both directions ease in equally")
	local twice = Lean.step(shooter, head, forward, right, true, false, true, dt)
	local longFrame = Lean.step(shooter, head, forward, 0, true, false, true, dt * 2)
	assert(math.abs(twice - longFrame) < 1e-5, "Easing depends on elapsed time")
	local release = Lean.step(shooter, head, forward, right, true, false, false, dt)
	assert(release > 0 and release < right, "Releasing returns gradually")
	assert(Lean.step(shooter, head, forward, right, false, false, true, dt) == 0, "Leaving ADS clears lean")

	local amount = 0
	for _ = 1, 60 do
		amount = Lean.step(shooter, head, forward, amount, true, false, true, dt)
	end
	assert(amount == 1, "Shooter's own body cannot block a full lean")

	local face = config.distance * 0.75
	local plate = wall(fixture, face)
	local blocked = Lean.step(shooter, head, forward, amount, true, false, true, dt)
	local origin = head + Lean.offset(forward, blocked)
	assert(
		blocked > 0 and origin.X + config.radius < face,
		"A new wall immediately retracts the camera and shot"
	)
	assert(Lean.step(shooter, head, forward, -1, true, true, false, dt) == -1, "Opposite lane stays clear")
	plate.Position = head + Vector3.xAxis * (config.radius * 0.5)
	assert(Lean.step(shooter, head, forward, 1, true, false, true, dt) == 0, "Flush cover stops a peek")
end

local ok, message = pcall(check)
fixture:Destroy()
assert(ok, tostring(message))
print("Lean checks passed")
