-- Optical alignment proxy, not player accuracy. Diameters adapted from Spjut et al. 2019.
-- Compare a stationary raise, then one second of held aim after a single shot.
local cfg = require("../src/shared/Config/Recoil")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")
local CF = r.CFrame
local env = {
	CFrame = CF,
	Vector3 = r.Vector3,
	game = {
		GetService = function()
			return { Shared = { Config = { Recoil = cfg } } }
		end,
	},
	script = { Parent = { Weapons = {} } },
	require = function(m)
		return m
	end,
}
local function read(file)
	return luau.load(fs.readFile("src/" .. file .. ".luau"), { environment = env, injectGlobals = true })()
end
local motion = read("client/Combat/Motion")
local recoil = read("client/Combat/Recoil")
local view = read("shared/Config/Combat").Viewmodel
local function errorAngle(p)
	return math.deg(math.atan2(math.sqrt(p.X * p.X + p.Y * p.Y), -p.Z))
end
local original = {}
local function trial(mode)
	-- Replay a target followed perfectly before kick, with no player compensation.
	local onTarget, recovered, peakAim, ticks = 0, 0, 0, 0
	local sum, wide, peak, worst, inside, total, settle = 0, 0, 0, 0, 0, 0, 0
	for name, p in cfg.profiles do
		if name == "Katana" then
			continue
		end
		local w = require("../src/shared/Config/Weapons/" .. name)
		local sight =
			r.deserializeModel(fs.readFile("assets/weapons/" .. name .. ".rbxm"))[1].Grip.Sight.CFrame
		local aimed = CF.new(0, 0, -view.eyeRelief) * sight:Inverse()
		local rate = if mode == "original"
			then 1.72 * p.raiseSpeed
			else motion.raiseFrequency(p.raiseSpeed, cfg.raiseGain, p.weight)
		local before = sum
		for _, hz in { 30, 60, 120, 144 } do
			local x, v = 0, 0
			local first = nil
			for i = 1, hz do
				x, v = motion.follow(x, v, 1, rate, 1 / hz)
				local arc = (4 * x * (1 - x)) ^ 2
				local pos = CF.new(0, 0.043 * arc, -0.085 * arc)
					* view.carry[name]:Lerp(aimed, x)
					* CF.Angles(0, 0, -0.045 * arc)
					* sight.Position
				local err = errorAngle(pos)
				if err <= 1.275 and not first then
					first = i / hz
				end
				if err <= 0.75 then
					sum += i / hz
					wide += first
					worst = math.max(worst, i / hz)
					break
				end
				assert(i < hz)
			end
			local state = recoil.new(0)
			local last = 0
			for frame = 1, hz do
				local camera, stock, travel = recoil.step(state, p, 1, w.kick, true, (frame - 1) / hz, 1 / hz)
				ticks += 1 / hz
				peakAim = math.max(peakAim, camera.Magnitude)
				if camera.Magnitude <= 1.275 then
					onTarget += 1 / hz
				end
				if camera.Magnitude > 0.75 then
					recovered = math.max(recovered, frame / hz)
				end
				local twist = math.rad(stock.Y * p.lift)
				local rot = CF.Angles(math.rad(stock.X * p.lift * cfg.adsLift), twist, -twist)
				local correction = if mode == "aligned"
					then rot:VectorToObjectSpace(sight.Position) - sight.Position
					else r.Vector3.zero
				local offset = errorAngle(aimed * CF.new(0, 0, travel) * rot * (sight.Position + correction))
				peak = math.max(peak, offset)
				if offset <= 1.275 then
					inside += 1 / hz
				end
				if stock.Magnitude > 0.05 * w.kick then
					last = frame / hz
				end
			end
			settle = math.max(settle, last)
			total += 1
		end
		local elapsed = (sum - before) / 4
		if mode == "original" then
			original[name] = elapsed
		else
			assert(elapsed <= original[name] + 1e-6, name .. " slower")
		end
		print(name, math.round(1000 * elapsed))
	end
	print(
		string.format(
			"%s | 1.5 deg mean %.1f ms worst %.1f ms | 2.55 deg mean %.1f ms | post-shot sight peak %.4f deg, within 1.275 deg %.2f%% | last model kick >5%% %.0f ms",
			mode,
			1000 * sum / total,
			1000 * worst,
			1000 * wide / total,
			peak,
			100 * inside / total,
			1000 * settle
		)
	)
	print(
		string.format(
			"Uncompensated camera | peak %.3f deg | within 1.275 deg %.2f%% | last outside 0.75 deg %.1f ms",
			peakAim,
			100 * onTarget / ticks,
			1000 * recovered
		)
	)
	return sum, wide, peak
end
local a, b, c = trial("original")
trial("speed only")
local x, y, z = trial("aligned")
assert(x < a and y < b and z < c and z < 0.01)
