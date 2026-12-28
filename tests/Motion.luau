-- Run with lune run tests/Motion.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local motion =
	luau.load(fs.readFile("src/client/Combat/Motion.luau"), { environment = { CFrame = roblox.CFrame } })()
local function trace(fps)
	local x, v = 0, 0
	for _, target in { 1, -1, 0 } do
		for _ = 1, fps / 3 do
			x, v = motion.follow(x, v, target, 18, 1 / fps)
			assert(math.abs(x) <= 1.00001)
		end
	end
	return x, v
end
local base, rate = trace(60)
for _, fps in { 15, 30, 60, 144, 240 } do
	local x, v = trace(fps)
	assert(math.abs(x - base) < 1e-6 and math.abs(v - rate) < 1e-6)
end
for _, mode in { "rifle", "sidearm", "bullpup" } do
	for _, empty in { true, false } do
		for i = 0, 1000 do
			local t = i / 1000
			local gun, mag, reach, rack = motion.reload(t, mode == "sidearm", mode == "bullpup", empty)
			assert(gun.Position.Magnitude < 1 and mag.Position.Magnitude < 2)
			assert(reach >= -1e-5 and reach <= 1.00001)
			if i == 0 or i == 1000 then
				assert(
					gun == roblox.CFrame.identity
						and mag == roblox.CFrame.identity
						and reach == 0
						and rack == 0
				)
			end
			if t <= 0.333 or t >= 0.68 then
				assert(math.abs(mag.X) < 1e-6)
			end
			if mag.Position.Magnitude > 1e-4 then
				assert(math.abs(reach - 1) < 1e-5)
			end
			if not empty then
				assert(rack == 0)
			end
		end
	end
end
-- A missed frame or corrected deadline must never replay the hand catch.
for _, fps in { 30, 60, 120, 144 } do
	for _, duration in { 0.12, 0.16, 0.22, 0.24, 0.28, 0.35 } do
		local phase = 0
		for frame = 1, fps do
			local swap = math.min(1, frame / (fps * duration))
			local nextPhase = motion.drawPhase(phase, swap, 1 / fps, duration, 0.78, 0.46, false)
			assert(nextPhase >= phase and nextPhase <= 1)
			if swap == 1 then
				assert(nextPhase >= 0.78)
			else
				assert(nextPhase < 0.78)
			end
			phase = nextPhase
		end
		assert(phase == 1)
	end
end
assert(motion.drawPhase(0.48, 0.2, 1 / 60, 0.22, 0.78, 0.46, false) == 0.48)
assert(motion.drawPhase(0.48, nil, 1 / 60, 0.22, 0.78, 0.46, true) == 1)
print("Motion checks passed")
