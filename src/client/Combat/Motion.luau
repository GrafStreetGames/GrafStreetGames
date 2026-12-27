--!strict
-- Presentation only. Phase is derived from the predicted deadlines so a correction
-- or an interruption never leaves a delayed callback holding a magazine.
local Motion = {}

function Motion.ease(a: number, b: number, t: number): number
	local x = math.clamp((t - a) / (b - a), 0, 1)
	return x * x * x * (10 + x * (6 * x - 15))
end
local ease = Motion.ease

-- Exact critically damped step for a fixed target. Retain velocity through reversals.
function Motion.follow(
	x: number,
	velocity: number,
	target: number,
	frequency: number,
	dt: number
): (number, number)
	local gap = x - target
	local c = velocity + frequency * gap
	local decay = math.exp(-frequency * dt)
	return target + (gap + c * dt) * decay, (velocity - frequency * c * dt) * decay
end

-- magPin is the magazine hand's rest position in grip space. A magazine that hangs
-- low or sits behind the grip needs the gun raised further to stay on screen.
function Motion.reload(t: number, sidearm: boolean, bullpup: boolean, empty: boolean, magPin: Vector3)
	local reach = ease(0.025, 0.205, t) - ease(0.743, 0.957, t)
	local present = ease(0, 0.255, t) - ease(0.714, 1, t)
	-- Pull straight down until the feed lips clear. Sweep the hand out, return
	-- from below, then drive the magazine home in a shorter second movement.
	local clear = ease(0.205, 0.333, t) - ease(0.635, 0.717, t)
	local sweep = ease(0.333, 0.488, t) - ease(0.488, 0.666, t)
	local turn = ease(0.333, 0.49, t) - ease(0.49, 0.632, t)
	local load = ease(0.418, 0.572, t) - ease(0.572, 0.68, t)
	local seat = ease(0.704, 0.748, t) - ease(0.728, 0.806, t)
	local settle = ease(0.83, 0.935, t) - ease(0.935, 1, t)
	local rack = if empty then ease(0.733, 0.795, t) - ease(0.795, 0.862, t) else 0
	local lift = (if sidearm then 0.39 elseif bullpup then 0.57 else 0.49)
		+ 0.5 * math.max(0, -magPin.Y)
		+ math.max(0, magPin.Z)
	local roll = if sidearm then 0.47 elseif bullpup then 0.76 else 0.62
	local exposure = if bullpup then -0.36 elseif sidearm then -0.06 else -0.15
	local depth = if sidearm then 0.26 else 0.34
	local weapon = CFrame.new(
		-0.16 * present,
		lift * present - 0.054 * clear + 0.052 * seat,
		exposure * present + 0.055 * sweep
	) * CFrame.Angles(
		0.22 * present - 0.063 * clear + 0.04 * seat - 0.026 * settle,
		0.29 * present + 0.04 * sweep,
		-roll * present + 0.063 * seat + 0.026 * settle
	)
	local mag = CFrame.new(
		-0.24 * sweep - 0.10 * load,
		-depth * clear - 0.02 * sweep,
		0.24 * sweep - 0.25 * load
	) * CFrame.Angles(-0.28 * turn + 0.18 * load, 0.27 * turn, -0.19 * turn)
	return weapon, mag, reach, rack
end
return Motion
