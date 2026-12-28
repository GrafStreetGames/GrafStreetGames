-- lune run tests/FlairBench.luau [--head]
-- Isolate authored local tracks, before common reload motion, grip offsets and gait.
-- Sample eight alignments of a 60 Hz display, including rest on either side.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local folder = "src/client/Combat/Flair/"
local ready =
	assert(tonumber(fs.readFile("src/shared/Config/Combat.luau"):match("readyPhase%s*=%s*([%d.]+)")))
local function read(name, head)
	local path = folder .. name .. ".luau"
	local source
	if head then
		local result = process.exec("git", { "show", "HEAD:" .. path })
		assert(result.ok, result.stderr)
		source = result.stdout
	else
		source = fs.readFile(path)
	end
	return luau.load(source, { environment = { CFrame = roblox.CFrame } })()
end

-- Spatial rotation vector in the fixed parent frame. The skew part retains
-- small rotations near rest where acos(trace) would lose precision.
local function rotation(a, b)
	local _, _, _, xx, xy, xz, yx, yy, yz, zx, zy, zz = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = roblox.Vector3.new(zy - yz, xz - zx, yx - xy)
	local s = v.Magnitude
	if s == 0 then
		return v
	end
	return v * (math.deg(math.atan2(s, xx + yy + zz - 1)) / s)
end

-- Compare one-sided velocity estimates at every knot, including the endpoints.
local function continuity(sample, track, label)
	local h = 0.0005
	for _, key in track do
		local t = key[1]
		local center = sample(track, t)
		local function slope(step)
			local a, b = sample(track, t + step), sample(track, t + 2 * step)
			local linear = 4 * (a.Position - center.Position) - (b.Position - center.Position)
			local angular = 4 * rotation(center, a) - rotation(center, b)
			return linear / (2 * step), angular / (2 * step)
		end
		local p, r = slope(-h)
		local q, s = slope(h)
		assert((p - q).Magnitude < 0.01 and (r - s).Magnitude < 1, label .. " velocity break at " .. t)
	end
end

local function measure(sample, track, duration, label)
	continuity(sample, track, label)
	local peaks = { 0, 0, 0, 0 }
	local phases = { 0, 0, 0, 0 }
	local function record(i, v, phase)
		if v.Magnitude > peaks[i] then
			peaks[i] = v.Magnitude
			phases[i] = math.clamp(phase, 0, 1)
		end
	end
	local frames = duration * 60
	for offset = 0, 7 do
		local previous = sample(track, 0)
		local dp, dr = roblox.Vector3.zero, roblox.Vector3.zero
		local ap, ar = dp, dr
		for i = 0, math.ceil(frames) + 2 do
			local t = (i + offset / 8) / frames
			local pose = sample(track, t)
			local move, turn = pose.Position - previous.Position, rotation(previous, pose)
			-- Midpoints of first and third finite differences, in normalized phase.
			record(1, move, t - 0.5 / frames)
			record(2, turn, t - 0.5 / frames)
			record(3, move - dp - ap, t - 1.5 / frames)
			record(4, turn - dr - ar, t - 1.5 / frames)
			ap, ar = move - dp, turn - dr
			dp, dr, previous = move, turn, pose
		end
	end
	local values = {}
	for i, value in peaks do
		table.insert(values, string.format("%.4f@%.3f", value, phases[i]))
	end
	print(string.format("%-25s %s", label, table.concat(values, "  ")))
end

print("60 Hz peak magnitude@phase | studs/frame  deg/frame  studs/frame^3  deg/frame^3")
local sample = read("Sample")
local baseline = if table.find(process.args, "--head") then read("Sample", true) else nil
for _, name in { "Relay", "Breaker", "Vesper", "Zip", "Cadence", "Beacon" } do
	local weapon = require("../src/shared/Config/Weapons/" .. name)
	local profile = read(name)
	local old = if baseline then read(name, true) else nil
	for _, kind in { "draw", "reload", "magazine" } do
		local duration = if kind == "draw" then weapon.equipTime / ready else weapon.reloadTime
		local label = name .. "." .. kind
		if baseline and old then
			-- Same clock for both profiles to isolate the effect of changing the keys.
			measure(baseline, old[kind], duration, label .. " HEAD")
		end
		measure(sample, profile[kind], duration, label)
	end
end
