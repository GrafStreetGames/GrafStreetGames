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
print("Motion checks passed")
