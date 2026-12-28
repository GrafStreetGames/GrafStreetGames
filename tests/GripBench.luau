--!strict
-- lune run tests/GripBench.luau
-- Exercise the live arm solver and reload envelope with the authored pins.
-- Isolate contact from camera, per-weapon flourish tracks and rendering.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")
local C = r.CFrame.new

local function load(name: string, env: { [string]: any })
	env.CFrame, env.Vector3, env.Color3 = r.CFrame, r.Vector3, r.Color3
	return luau.load(fs.readFile("src/client/Combat/" .. name .. ".luau"), { environment = env })()
end
local motion = load("Motion", {})
local poses = load("ArmPose", {})
local arms = load("Arms", {
	game = { GetService = function() end },
	script = { Parent = { ArmPose = poses, Motion = motion } },
	require = function(module: any)
		return module
	end,
	task = { spawn = function() end }, -- Skip mesh generation.
})
-- Only the part transforms written by Arms.update are needed.
local function limb(): any
	return {
		hand = {
			PivotTo = function(self: any, frame: any)
				self.frame = frame
			end,
		},
		fingers = { {}, {}, {}, {} },
		sleeve = {},
		cuff = {},
	}
end
local function pin(source: string, name: string)
	local x, y, z = source:match("# pin " .. name .. " %(([^,]+),([^,]+),([^)]+)%)")
	return C(-assert(tonumber(y)) / 40, assert(tonumber(z)) / 40, -assert(tonumber(x)) / 40)
end
local idle = { swing = 0, stride = 0, sprint = 0, slide = 0, air = 0, brace = 0, wall = 0, mantle = 0 }
local gripRotation = r.CFrame.Angles(-0.26, 0.12, 0.23)
local function sample(pair: any, name: string, t: number, wall: number)
	local pivot, offset, reach = motion.reload(t, name == "Beacon", name == "Cadence", true)
	local mag = pivot * offset
	arms.update(pair, C(), pivot, pivot, mag, reach, idle, 0, C(-1, 0, -1), wall, 1)
	local hand = pair.left.hand.frame
	local errorStuds = 0
	local holding = t >= 0.205 and t <= 0.743
	if holding or t <= 0.025 or t >= 0.957 then
		local expected = if holding then mag * pair.mag * gripRotation else pivot * pair.rest
		errorStuds = (hand.Position - expected.Position).Magnitude
		assert(
			errorStuds < 1e-5 and hand.LookVector:Dot(expected.LookVector) > 0.99999,
			name .. " grip drift"
		)
		for _, finger in pair.left.fingers do
			assert(
				finger.CFrame.RightVector:Dot(hand.RightVector) > 0.99999,
				name .. " fingers open on contact"
			)
		end
	end
	return hand.Position, errorStuds, holding
end

for _, fps in { 30, 60, 120, 144 } do
	local drift, peakStep, lag, samples = 0, 0, 0, 0
	for _, name in { "Beacon", "Breaker", "Cadence", "Relay", "Vesper", "Zip" } do
		local source = fs.readFile("art/weapons/" .. name .. ".sculta")
		local config = fs.readFile("src/shared/Config/Weapons/" .. name .. ".luau")
		local duration = assert(tonumber(config:match("reloadTime%s*=%s*([%d.]+)")))
		local pair = {
			left = limb(),
			right = limb(),
			arm = poses[name] or poses.default,
			rest = pin(source, "Support"),
			mag = pin(source, "MagGrip"),
		}
		-- Even a stale full wall blend must yield at magazine contact.
		sample(pair, name, 0.205, 1)
		sample(pair, name, 0.743, 1)
		local previous = nil
		local held = false
		for frame = 0, math.ceil(duration * fps) do
			local t = math.min(1, frame / (duration * fps))
			local pos, err, holding = sample(pair, name, t, 0)
			if holding and not held then
				lag = math.max(lag, (t - 0.205) * duration)
			end
			held = held or holding
			if previous then
				peakStep = math.max(peakStep, (pos - previous).Magnitude)
			end
			previous = pos
			drift = math.max(drift, err)
			samples += 1
		end
		assert(held)
	end
	assert(lag <= 1 / fps + 1e-6)
	-- Peak observed speed is 9.21 studs/s. Leave headroom for small pose edits.
	assert(peakStep * fps < 11, "discontinuous support hand travel")
	print(
		string.format(
			"%d Hz | %d samples | drift %.8f studs | peak step %.4f studs | first contact +%.2f ms",
			fps,
			samples,
			drift,
			peakStep,
			lag * 1000
		)
	)
end
