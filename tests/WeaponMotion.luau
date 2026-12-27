--!strict
local Motion = require("../src/client/Combat/WeaponMotion")
local config = require("../src/shared/Config/WeaponMotion")
local function near(a, b)
	return math.abs(a - b) < 0.001
end
for _, hz in { 30, 60, 120 } do
	local state = Motion.new()
	local function step(mode, speed, vy, aim, wall, busy)
		return Motion.step(state, config, 1 / hz, mode, speed, vy, wall or 0, aim or 0, busy or 0, 1)
	end
	local min, max = 1, -1
	for _ = 1, hz do
		local p = step("Sprint", 41, 0)
		min, max = math.min(min, p.swing), math.max(max, p.swing)
		assert(math.abs(p.x) < 0.4 and math.abs(p.roll) < 30)
	end
	assert(min < -0.8 and max > 0.8, "alternating stride")
	local aimed = step("Sprint", 41, 0, 1)
	assert(aimed.x == 0 and aimed.y == 0 and aimed.roll == 0 and aimed.swing == 0, "steady aim")
	local busy = step("Sprint", 41, 0, 0, 0, 1)
	assert(busy.sprint == 0 and busy.swing == 0, "reload owns hands")
	for _ = 1, hz do
		step("Sprint", 0, 0)
	end
	assert(step("Sprint", 0, 0).stride < 0.001, "no strides into a wall")
	for _ = 1, hz do
		step("Slide", 45, 0)
	end
	local sliding = step("Slide", 45, 0)
	assert(sliding.slide > 0.98 and sliding.stride < 0.01 and math.abs(sliding.roll) > 8, "slide tuck")
	for _ = 1, hz do
		step("WallRun", 44, 0, 0, -1)
	end
	assert(step("WallRun", 44, 0, 0, -1).wall < -0.9)
	for _ = 1, hz do
		step("Airborne", 35, -65)
	end
	local land = step("Walk", 20, 0)
	assert(land.brace > 0.1, "touchdown compression")
	for _ = 1, hz do
		step("Idle", 0, 0)
	end
	assert(step("Idle", 0, 0).brace < 0.001, "landing settles")
	assert(near(step("Idle", 0, 0).stride, 0))
end
print("Weapon motion passed at 30/60/120 Hz")
