--!strict
-- The mathematics of ambient motion. Time in, numbers out, no Roblox types: `lune run test-city` runs it too.
local Rules = {}

-- One failure of a light: dark, bright, dark, bright. Never more than two flashes a second.
local DARK, BRIGHT = 0.18, 0.34

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
end

local function hash(value: number): number
	return math.abs(math.sin(value * 12.9898) * 43758.5453) % 1
end

-- Angle in radians.
function Rules.spin(t: number, seconds: number, step: number): number
	local turn = (t / seconds) % 1
	if step <= 0 then
		return turn * 2 * math.pi
	end
	-- Rests two thirds of the time, then moves on by one step.
	local steps = 360 / step
	local at = turn * steps
	local along = smooth(math.clamp((at % 1 - 0.67) / 0.33, 0, 1))
	return math.rad((math.floor(at) + along) * step)
end

function Rules.wave(t: number, seconds: number): number
	return math.sin(t / seconds * 2 * math.pi)
end

-- Wind is not a pendulum: a slow and a quick wave together, from -1 to 1.
function Rules.sway(t: number, seconds: number): number
	return 0.7 * Rules.wave(t, seconds) + 0.3 * Rules.wave(t + 1.7, seconds * 0.37)
end

-- Share of the way up.
function Rules.lift(t: number, seconds: number, wait: number): number
	local leg = seconds + wait
	local at = t % (2 * leg)
	local up = at < leg
	local along = smooth(math.clamp((at % leg) / seconds, 0, 1))
	return if up then along else 1 - along
end

function Rules.flicker(t: number, quiet: number, dim: number): number
	local window = math.max(quiet, 2)
	local index = math.floor(t / window)
	local start = hash(index + 0.37) * (window - 2 * (DARK + BRIGHT))
	local at = t - index * window - start
	local dips = if hash(index * 3.1) > 0.5 then 2 else 1
	if at < 0 or at >= dips * (DARK + BRIGHT) then
		return 1
	end
	return if at % (DARK + BRIGHT) < DARK then dim else 1
end

function Rules.pulse(t: number, seconds: number, dim: number): number
	return dim + (1 - dim) * (0.5 + 0.5 * Rules.wave(t, seconds))
end

-- How far through its time, from 0 to 1.
function Rules.share(t: number, seconds: number): number
	return (t / seconds) % 1
end

function Rules.chase(t: number, seconds: number, at: number, long: number, dim: number): number
	return if (Rules.share(t, seconds) - at) % 1 < long then 1 else dim
end

-- Which state of a cycle it is, and how far into it.
function Rules.state(t: number, cycle: { number }): (number, number)
	local total = 0
	for _, seconds in cycle do
		total += seconds
	end
	local at = t % total
	for index, seconds in cycle do
		if at < seconds then
			return index, at
		end
		at -= seconds
	end
	return #cycle, 0
end

-- How visible a thing is that shows in the states of `shown`: fades in as its state begins, out before it ends.
function Rules.stage(t: number, cycle: { number }, shown: { [number]: boolean }, fade: number): number
	local index, at = Rules.state(t, cycle)
	if not shown[index] then
		return 0
	end
	local before = shown[(index - 2) % #cycle + 1]
	local after = shown[index % #cycle + 1]
	local level = 1
	if not before then
		level = math.min(level, at / fade)
	end
	if not after then
		level = math.min(level, (cycle[index] - at) / fade)
	end
	return smooth(math.clamp(level, 0, 1))
end

return Rules
