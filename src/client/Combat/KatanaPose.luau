--!strict
local sample = require(script.Parent.Flair.Sample)
local KatanaPose = { duration = 0.66 }

-- Camera space in seconds. The blade stays clear of center in guard, with
-- the support glove 0.525 studs behind the grip. The weight of the blade
-- carries the point beyond the hands on each diagonal cut.
local guard = { 0, 0.65, -0.61, -1.78, 43, -6, -17 }
local rest = { KatanaPose.duration, 0.65, -0.61, -1.78, 43, -6, -17 }
local forehand = {
	guard,
	{ 0.037, 0.735, -0.436, -1.70, 46, -22, -34 },
	{ 0.068, 0.54, -0.26, -1.87, 31, -16, -49 },
	{ 0.10, 0.11, -0.14, -2.08, 4, 3.15, -56 },
	{ 0.146, -0.34, -0.29, -2.10, -23, 37, -51 },
	{ 0.221, -0.49, -0.52, -1.85, -32, 55, -29 },
	{ 0.323, -0.32, -0.71, -1.74, -21, 48, -8 },
	{ 0.454, 0.24, -0.77, -1.82, 4, 16, 7 },
	{ 0.58, 0.66, -0.625, -1.82, 41, -7, -13 },
	rest,
}
-- Roll the edge toward the opposite shoulder while raising the rear
-- hand. Both cuts cross the aim ray at the simulated 100 ms contact.
local backhand = {
	guard,
	{ 0.034, 0.36, -0.445, -1.75, 39, 9, 6 },
	{ 0.06, 0.035, -0.285, -1.88, 31, 19, 31 },
	{ 0.10, -0.18, -0.14, -2.095, 4, -5.15, 54 },
	{ 0.15, 0.255, -0.32, -2.10, -21, -39, 59 },
	{ 0.232, 0.71, -0.59, -1.89, -27, -53, 39 },
	{ 0.34, 0.85, -0.72, -1.73, -11, -41, 5 },
	{ 0.464, 0.79, -0.65, -1.69, 26, -18, -24 },
	{ 0.585, 0.635, -0.586, -1.8, 45, -5, -18 },
	rest,
}

-- Present the blade broadside for inspection.
local inspect = {
	guard,
	{ 0.39, 0.79, -0.46, -1.83, 30, 16, -31 },
	{ 0.78, 0.89, -0.39, -1.95, 26, 56, -21 },
	{ 1, 0.83, -0.29, -1.97, 24, 69, -8 },
}

local idle = sample(forehand, 0)
function KatanaPose.pose(age: number, shot: number, inspection: number, previousInterval: number?): CFrame
	if age >= 0 and age < KatanaPose.duration then
		local right = shot % 2 == 1
		local cut = sample(if right then forehand else backhand, age)
		-- Preserve the retiring cut's displacement and velocity on a buffered
		-- attack. Fade only its residual motion, leaving contact exactly timed.
		if
			previousInterval
			and previousInterval > 0
			and age + previousInterval < KatanaPose.duration
			and age < 0.10
		then
			local previous = sample(if right then backhand else forehand, age + previousInterval)
			local u = age / 0.10
			local blend = u * u * (3 - 2 * u)
			local offset = idle:ToObjectSpace(previous)
			return cut * offset:Lerp(CFrame.identity, blend)
		end
		return cut
	end
	if inspection > 0 then
		return sample(inspect, math.min(inspection, 1))
	end
	return idle
end

return KatanaPose
