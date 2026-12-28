--!strict
local sample = require(script.Parent.Flair.Sample)
local KatanaPose = { duration = 0.70 }
local contact = 0.14

-- Camera-space grip keys in seconds. The blade runs down local -Z and
-- the second glove stays 0.525 studs behind the forward hand.
local ready = { 0, 0.65, -0.61, -1.78, 43, -6, -17 }
local rest = { KatanaPose.duration, 0.65, -0.61, -1.78, 43, -6, -17 }
local cuts = {
	-- Drop the edge from the right shoulder into a low left guard.
	{
		ready,
		{ 0.054, 0.75, -0.42, -1.68, 48, -25, -34 },
		{ 0.095, 0.58, -0.23, -1.85, 32, -18, -49 },
		{ contact, 0.11, -0.14, -2.08, 4, 3.15, -56 },
		{ 0.203, -0.37, -0.31, -2.10, -24, 42, -50 },
		{ 0.27, -0.50, -0.55, -1.85, -31, 56, -26 },
		{ 0.385, -0.24, -0.73, -1.77, -17, 38, 6 },
		{ 0.52, 0.37, -0.72, -1.82, 19, 5, 3 },
		{ 0.625, 0.67, -0.61, -1.80, 44, -7, -14 },
		rest,
	},
	-- Roll the wrists, then lift across the body. The point overtakes
	-- the hilt near contact and folds back above the right shoulder.
	{
		ready,
		{ 0.044, 0.365, -0.682, -1.76, 18, 9, 13 },
		{ 0.081, -0.04, -0.518, -1.93, -7, 19, 42 },
		{ contact, -0.11, -0.19, -2.16, 5.45, -3.15, 94 },
		{ 0.196, 0.46, -0.11, -2.12, 35, -38, 112 },
		{ 0.266, 0.77, -0.19, -1.84, 49, -48, 86 },
		{ 0.37, 0.81, -0.41, -1.71, 43, -33, 21 },
		{ 0.506, 0.72, -0.62, -1.73, 30, -11, -22 },
		{ 0.625, 0.64, -0.60, -1.80, 44, -5, -18 },
		rest,
	},
	-- Extend into a flat, longer finishing sweep. Let the point drop
	-- under the horizon before the return so it doesn't recross aim.
	{
		ready,
		{ 0.056, 0.83, -0.39, -1.70, 21, -37, -58 },
		{ 0.095, 0.65, -0.23, -1.96, 8, -30, -82 },
		{ contact, 0.035, -0.18, -2.25, 5.16, 1, -89 },
		{ 0.197, -0.54, -0.21, -2.17, 4, 46, -85 },
		{ 0.269, -0.67, -0.30, -1.90, -6, 65, -60 },
		{ 0.372, -0.37, -0.55, -1.76, -20, 40, -32 },
		{ 0.488, 0.32, -0.75, -1.76, 5, 6, -13 },
		{ 0.609, 0.69, -0.60, -1.81, 45, -9, -15 },
		rest,
	},
}

local inspect = {
	ready,
	{ 0.39, 0.79, -0.46, -1.83, 30, 16, -31 },
	{ 0.78, 0.89, -0.39, -1.95, 26, 56, -21 },
	{ 1, 0.83, -0.29, -1.97, 24, 69, -8 },
}

local idle = sample(inspect, 0)
-- The crossguard stays low. Look over the flat of the blade.
local block = CFrame.new(0.56, -0.47, -1.82) * CFrame.Angles(math.rad(33), math.rad(53), math.rad(-24))

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function strike(age: number, index: number, interval: number?): CFrame
	local cut = sample(cuts[index], age)
	if interval and interval > contact and age + interval < KatanaPose.duration and age < contact then
		-- Continue the retiring cut during windup. Its velocity survives
		-- the input frame and its weight is exactly zero at contact.
		local previous = sample(cuts[if index == 1 then 3 else index - 1], interval + age)
		-- The rising cut inherits the lowered tip as a local offset. The other
		-- attacks start high and need to turn through the complete guard.
		if index == 2 then
			local offset = idle:ToObjectSpace(previous)
			return cut * offset:Lerp(CFrame.identity, ease(age / contact))
		end
		return previous:Lerp(cut, ease(age / 0.112))
	end
	return cut
end

-- Fast compression and slower rebound, with zero displacement and speed
-- at either end. Elapsed times keep confirmed events independent of FPS.
local function pulse(age: number, peak: number, duration: number): number
	if age < peak then
		return ease(age / peak)
	end
	return 1 - ease((age - peak) / (duration - peak))
end

function KatanaPose.pose(
	age: number,
	combo: number,
	inspection: number,
	previousInterval: number?,
	guardAmount: number?,
	parryAge: number?,
	hitAge: number?
): CFrame
	local grip = idle
	local guard = math.clamp(guardAmount or 0, 0, 1)
	if age >= 0 and age < KatanaPose.duration then
		local index = if combo == 2 or combo == 3 then combo else 1
		grip = strike(age, index, previousInterval)
		guard *= 1 - ease(age / contact) + ease((age - 0.23) / 0.21)
	elseif inspection > 0 then
		grip = sample(inspect, math.min(inspection, 1))
	end
	if guard > 0 then
		grip = grip:Lerp(block, guard)
	end
	if parryAge and parryAge >= 0 and parryAge < 0.25 then
		-- Catch the blow on the flat and push it up and away.
		local catch = pulse(parryAge, 0.039, 0.135)
		local push = pulse(parryAge - 0.043, 0.09, 0.207)
		grip += Vector3.new(-0.043 * catch, 0.086 * push - 0.035 * catch, 0.14 * catch - 0.094 * push)
		grip *= CFrame.Angles(0.115 * push - 0.082 * catch, -0.09 * push, 0.14 * catch - 0.08 * push)
	end
	if hitAge and hitAge >= 0 and hitAge < 0.145 then
		-- Only the hands absorb contact. Never kick the player's camera.
		local compression = pulse(hitAge, 0.032, 0.145)
		local side = if combo == 2 then -1 else 1
		grip *= CFrame.new(0, 0, 0.072 * compression) * CFrame.Angles(
			0.04 * side * compression,
			-0.056 * side * compression,
			0
		)
	end
	return grip
end

return KatanaPose
