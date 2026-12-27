--!strict
-- Run with lune run tests/TracerPath.luau.
local Vector3 = require("@lune/roblox").Vector3
local Path = require("../src/client/Combat/TracerPath")

local velocity = Vector3.new(0, 0, -850)
local gravity = Vector3.new(0, -54, 0)
local muzzle = Vector3.new(0.5, -0.6, -3)
local zero = Vector3.zero
local shutter = 0.042
local blend = 0.063

local function arc(t: number)
	return velocity * t + gravity * (0.5 * t * t)
end

local function near(a, b)
	assert((a - b).Magnitude < 0.001, "Tracer departed from the projectile arc")
end

-- Looking down the barrel must allow a straight round to project to a point.
-- The endpoints are independent of camera angle, distance and frame rate.
for _, fps in { 15, 30, 60, 144 } do
	local t = 0
	while t < 0.6 do
		t += 1 / fps
		local head, tail, fade = Path.segment(velocity * t, velocity, zero, muzzle, t, nil, shutter, blend)
		assert(fade == 1 and tail.Z > head.Z, "Streak reversed during flight")
		if t > shutter + blend then
			near(head, velocity * t)
			near(tail, velocity * (t - shutter))
		end
		local a, b = Path.segment(arc(t), velocity + gravity * t, gravity, muzzle, t, nil, shutter, blend)
		if t > shutter + blend then
			near(a, arc(t))
			near(b, arc(t - shutter))
		end
	end
end

-- Same terminal timing for an obstacle or a partially consumed range step.
local stop = 0.212
local dt = 1 / 30
local partial = Path.lastStep(arc(0.2), arc(stop), velocity + gravity * 0.2, velocity + gravity * stop, dt)
assert(math.abs(partial - 0.012) < 1e-6, "Terminal frame used a full timestep")
local function stopped(age: number)
	return Path.segment(arc(stop), velocity + gravity * stop, gravity, muzzle, age, stop, shutter, blend)
end
local head, tail, fade = stopped(stop + shutter / 2)
near(head, arc(stop))
near(tail, arc(stop - shutter / 2))
assert(math.abs(fade - 0.5) < 1e-6)
local endHead, endTail, endFade = stopped(stop + shutter)
near(endHead, endTail)
assert(endFade == 0, "A spent round stayed visible")
local _, _, pointBlank = Path.segment(velocity * 0.001, velocity, zero, muzzle, 0.001, 0.001, shutter, blend)
assert(pointBlank == 0, "A blocked muzzle produced a reversed streak")
assert(Path.lastStep(zero, zero, zero, zero, dt) == 0)
assert(Path.intensity(0, 180) == 1 and Path.intensity(180, 180) == 0.5 and Path.intensity(600, 180) < 0.1)
print("Tracer path checks passed")
