-- Run with lune run tests/HandlingBench. Normalized step = fraction of full travel.
local Motion = require("../src/client/Combat/Motion")
local config = require("../src/shared/Config/Recoil")
local rates = { 30, 60, 120, 144 }
-- Minimize mean time to 95%, rejecting one-frame jumps above 40%.
-- Preserve heft: the heavy rifle takes >=180 ms to aim and >=140 ms to bank.
local function evaluate(aim, gain, old)
	local peak, total, worst, count, heavy = 0, 0, 0, 0, 0
	for name, p in config.profiles do
		if name == "Katana" then
			continue
		end
		local freq = if aim
			then Motion.raiseFrequency(p.raiseSpeed, gain, p.weight)
			else Motion.bankFrequency(p.weight, gain)
		if old then
			freq = if aim then p.raiseSpeed * gain else gain / p.weight
		end
		if name == "Vesper" then
			heavy = 4.74386452 / freq
		end
		for _, fps in rates do
			local x, v = 0, 0
			for frame = 1, fps do
				local y
				y, v = Motion.follow(x, v, 1, freq, 1 / fps)
				assert(y >= x and y <= 1)
				peak = math.max(peak, y - x)
				x = y
				if x >= 0.95 then
					local t = frame * 1000 / fps
					total += t
					count += 1
					worst = math.max(worst, t)
					break
				end
			end
		end
	end
	assert(count == 28)
	return total / count, worst, peak, peak <= 0.4 and heavy >= (if aim then 0.18 else 0.14)
end
for _, aim in { true, false } do
	local score, best, valid, ties = math.huge, nil, 0, 0
	local unit = if aim then 100 else 10
	local baseline = if aim then 1.72 else 19.5
	local current = if aim then config.raiseGain else config.bankGain
	for i = 100, 500 do
		local gain = i / unit
		local mean, worst, peak, ok = evaluate(aim, gain)
		if ok then
			valid += 1
			if mean < score then
				score, best, ties = mean, gain, 1
			elseif mean == score then
				ties += 1
			end
		end
	end
	for _, gain in { baseline, best } do
		local mean, worst, peak, ok = evaluate(aim, gain, gain == baseline)
		print(
			string.format(
				"%s gain %.2f mean %.2fms worst %.2fms step %.2f%% valid %s",
				if aim then "ADS" else "bank",
				gain,
				mean,
				worst,
				peak * 100,
				tostring(ok)
			)
		)
	end
	print("valid", valid, "of 401; tied optima", ties)
	assert(current == best)
end
for _, fps in rates do
	local ready = Motion.firePriority(0, 0, 32, 1 / fps)
	assert(ready == 1)
	for i = 1, fps do
		local nextReady = Motion.firePriority(ready, i / fps, 32, 1 / fps)
		assert(nextReady <= ready and nextReady >= 0)
		ready = nextReady
	end
	assert(ready < 0.001)
end
