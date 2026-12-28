--!strict
local Motion = require("../src/client/Combat/WeaponMotion")
local config = require("../src/shared/Config/WeaponMotion")
local function near(a, b)
	return math.abs(a - b) < 0.001
end
for _, hz in { 30, 60, 120, 144 } do
	local state = Motion.new()
	local function step(mode, speed, vy, aim, wall, busy)
		return Motion.step(state, config, 1 / hz, mode, speed, vy, wall or 0, aim or 0, busy or 0, 1)
	end
	for _ = 1, hz / 2 do
		local p = step("Walk", config.StepDistance / 2, 0)
		assert(p.x == 0 and p.yaw == 0 and p.roll == 0, "footfalls cannot rock a strafe")
	end
	assert(near(state.phase, math.pi / 2), "slow walk follows distance")
	local phase = state.phase
	for _ = 1, math.ceil(hz / 10) do
		step("Idle", 0, 0)
	end
	assert(state.phase == phase and state.stride < 0.02, "stopping preserves foot phase")
	local min, max = 1, -1
	for frame = 1, hz do
		local p = step("Sprint", 41, 0)
		min, max = math.min(min, p.swing), math.max(max, p.swing)
		assert(math.abs(p.x) < 0.4 and math.abs(p.roll) < 30, "bounded sprint posture")
		if frame == math.ceil(hz / 10) then
			assert(p.sprint > 0.85, "sprint responds within 100 ms")
		elseif frame > hz / 2 then
			assert(near(p.roll, -config.SprintRoll) and near(p.yaw, config.SprintYaw), "steady sprint bank")
		end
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
	assert(step("WallRun", 44, 0, 0, -1).wall < -0.9, "wall side")
	for _ = 1, hz do
		step("Airborne", 35, -65)
	end
	local land = step("Walk", 20, 0)
	assert(land.brace > 0.1, "touchdown compression")
	step("Airborne", 20, 0)
	assert(step("Walk", 20, 0).brace > 0.4, "one lost contact cannot cancel the landing")
	step("Airborne", 20, -65)
	local shot = step("Walk", 20, 0, 1)
	assert(shot.brace == 0 and shot.pitch == 0 and shot.z == 0, "landing keeps sights aligned")
	for _ = 1, hz do
		step("Idle", 0, 0)
	end
	assert(step("Idle", 0, 0).brace < 0.001, "landing settles")
	assert(near(step("Idle", 0, 0).stride, 0), "stride settles")

	local function reload(mode, side)
		local minY, maxY = 1, -1
		for frame = 1, hz do
			step(mode, 41, 0, 0, side, 1)
			local p = Motion.carry(state, 1, 0, 0, 0.72)
			assert(math.max(math.abs(p.x), math.abs(p.y), math.abs(p.z)) < 0.1, "magazine travel")
			assert(math.max(math.abs(p.pitch), math.abs(p.yaw), math.abs(p.roll)) < 6, "magazine rotation")
			if frame > hz / 2 then
				minY, maxY = math.min(minY, p.y), math.max(maxY, p.y)
			end
		end
		local p = Motion.carry(state, 1, 0, 0, 1)
		local phaseBefore = state.phase
		local partial = Motion.carry(state, 0.5, 0, 0, 1)
		assert(state.phase == phaseBefore and near(partial.y, p.y / 2), "pure reload blend")
		if mode == "Sprint" or mode == "Walk" or mode == "WallRun" then
			assert(maxY - minY > 0.01, "preserve footsteps through reload")
			step(mode, 41, 0, 0, side, 1)
			local q = Motion.carry(state, 1, 0, 0, 1)
			assert(near(p.x, q.x) and near(p.yaw, q.yaw) and near(p.roll, q.roll), "no lateral sway")
		end
		return p
	end
	assert(near(reload("Walk").roll, 0), "steady walking")
	assert(reload("Sprint").roll < -3, "sprint tuck")
	for _, pose in
		{ Motion.carry(state, 0, 0, 0, 1), Motion.carry(state, 1, 1, 0, 1), Motion.carry(state, 1, 0, 1, 1) }
	do
		for _, offset in pose do
			assert(offset == 0, "reload yields to ready or aim")
		end
	end
	assert(reload("Slide").roll > 3, "sliding clearance")
	assert(reload("WallRun", -1).x < 0 and reload("WallRun", 1).x > 0, "clear either wall")
	assert(reload("Airborne").pitch < 0, "airborne lift")
	assert(reload("Jetpack").pitch > 0, "jet thrust")
	assert(reload("Mantle").y < 0, "mantle tuck")
	reload("Airborne")
	step("Airborne", 35, -65, 0, 0, 1)
	step("Idle", 0, 0, 0, 0, 1)
	local noImpact = table.clone(state)
	noImpact.impact = 0
	noImpact.compression = 0
	assert(Motion.carry(state, 1, 0, 0, 1).y < Motion.carry(noImpact, 1, 0, 0, 1).y, "landing during reload")
end
print("Weapon motion passed at 30/60/120/144 Hz")
