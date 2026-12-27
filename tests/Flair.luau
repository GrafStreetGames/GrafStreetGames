-- Run with lune run tests/Flair.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local CFrame = require("@lune/roblox").CFrame
local folder = "src/client/Combat/Flair/"
local sample = luau.load(fs.readFile(folder .. "Sample.luau"), { environment = { CFrame = CFrame } })()
local weapons = { "Relay", "Zip", "Breaker", "Beacon", "Cadence", "Vesper" }

-- Recover the authored XYZ angles, including wrist rolls beyond 90 degrees.
-- The profiles keep yaw away from the singularity.
local function channels(pose)
	local x, y, z, xx, xy, xz, _, _, yz, _, _, zz = pose:GetComponents()
	return { x, y, z, math.deg(math.atan2(-yz, zz)), math.deg(math.asin(xz)), math.deg(math.atan2(-xy, xx)) }
end

local function near(a, b, label)
	local components = { b:GetComponents() }
	for i, value in { a:GetComponents() } do
		assert(math.abs(value - components[i]) < 2e-5, label)
	end
end

local function checkTrack(track, kind, label)
	assert(#track >= 5 and #track <= 9 and track[1][1] == 0 and track[#track][1] == 1, label)
	local identity = CFrame.identity
	if kind == "draw" then
		local start = track[1]
		assert(math.abs(start[2]) <= 0.45 and start[3] >= -1.6 and start[3] <= -1.3, label .. " carry")
		assert(start[5] >= -60 and start[5] <= -38, label .. " starting pitch")
		assert(sample(track, 0.6).Position.Magnitude < 0.4, label .. " still hidden during draw")
	else
		near(sample(track, 0), identity, label .. " initial pose")
	end
	near(sample(track, 1), identity, label .. " settle")
	for i, key in track do
		assert(#key == 7 and (i == 1 or track[i - 1][1] < key[1]), label .. " malformed time or row")
		for _, value in key do
			assert(type(value) == "number" and math.abs(value) < math.huge, label .. " invalid key")
		end
		local t = key[1]
		local expected = CFrame.new(key[2], key[3], key[4])
			* CFrame.Angles(math.rad(key[5]), math.rad(key[6]), math.rad(key[7]))
		near(sample(track, t), expected, label .. " missed key " .. i)

		-- Compare one-sided changes at every knot. Clamped samples outside
		-- the track also exercise stationary first and last poses.
		local left = channels(sample(track, t - 0.0001))
		local right = channels(sample(track, t + 0.0001))
		for axis = 1, 6 do
			local tolerance = if axis <= 3 then 0.0001 else 0.012
			assert(
				math.abs(left[axis] + right[axis] - 2 * key[axis + 1]) < tolerance,
				label .. " kink at " .. t
			)
		end
		if i == 1 then
			continue
		end
		local prev = track[i - 1]
		for step = 1, 40 do
			local v = channels(sample(track, prev[1] + (t - prev[1]) * step / 40))
			for axis, value in v do
				local a, b = prev[axis + 1], key[axis + 1]
				local eps = if axis <= 3 then 1e-5 else 0.001
				assert(
					value >= math.min(a, b) - eps and value <= math.max(a, b) + eps,
					label .. " overshoot at segment " .. i
				)
			end
		end
	end

	-- A 720 Hz reference contains every display tick at these rates. Seek
	-- backwards after each run to catch state left behind by a previous play.
	local reference = {}
	for tick = 0, 720 do
		local t = tick / 720
		reference[tick] = sample(track, t)
		if kind == "magazine" and (t <= 0.333 or t >= 0.635) then
			near(reference[tick], identity, label .. " moved in the well")
		end
	end
	if kind == "magazine" then
		near(sample(track, 0.333), identity, label .. " extraction")
		near(sample(track, 0.635), identity, label .. " insertion")
	end
	for _, fps in { 15, 30, 60, 144, 240 } do
		local phase = 0
		for frame = 0, fps do
			near(sample(track, phase), reference[frame * 720 / fps], label .. " drift at " .. fps .. " fps")
			phase += 1 / fps
		end
	end
end

local signatures = {}
for _, weapon in weapons do
	local profile = require("../src/client/Combat/Flair/" .. weapon)
	for _, kind in { "draw", "reload", "magazine" } do
		local track = profile[kind]
		local label = weapon .. "." .. kind
		checkTrack(track, kind, label)
		local signature = {}
		for _, t in { 0.24, 0.42, 0.51, 0.59, 0.77 } do
			table.insert(signature, tostring(sample(track, t)))
		end
		local key = table.concat(signature, "|")
		assert(not signatures[key], label .. " duplicate performance")
		signatures[key] = label
	end
end
print("Flair checks passed for six weapons and 18 tracks")
