--!strict
-- Presentation only. Phase is derived from the predicted deadlines so a correction
-- or an interruption never leaves a delayed callback holding a magazine.
local Motion = {}

function Motion.ease(a: number, b: number, t: number): number
	local x = math.clamp((t - a) / (b - a), 0, 1)
	return x * x * x * (10 + x * (6 * x - 15))
end
local ease = Motion.ease

-- Bound very fast sidearms so even at 30 Hz the animation keeps intermediate poses.
function Motion.raiseFrequency(speed: number, gain: number, weight: number): number
	-- Keep the original response of light weapons that already clear the cap.
	local limit = math.max(1.72 * speed, 40 / math.sqrt(weight + 0.4))
	return math.min(speed * gain, limit)
end

function Motion.bankFrequency(weight: number, gain: number): number
	return gain / math.sqrt(weight)
end

function Motion.firePriority(ready: number, age: number, response: number, dt: number): number
	local firing = 1 - ease(0.10, 0.28, age)
	return math.max(firing, ready + (firing - ready) * (1 - math.exp(-response * dt)))
end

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

-- Hit the ready pose at the actual equip deadline, regardless of render rate.
-- The last small follow-through never locks out input. Spawn has no equip lock.
function Motion.drawPhase(
	previous: number,
	swap: number?,
	dt: number,
	equipTime: number,
	ready: number,
	spawnTime: number,
	interrupted: boolean
): number
	if interrupted or previous >= 1 then
		return 1
	end
	if swap == nil then
		return math.min(1, previous + dt / spawnTime)
	end
	if swap < 1 then
		return math.max(previous, swap * ready)
	end
	return math.min(1, math.max(ready, previous + dt * ready / equipTime))
end

function Motion.reload(t: number, sidearm: boolean, bullpup: boolean, empty: boolean)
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
	-- The gun rises and moves away from the eye, so the magazine change stays on
	-- screen without the barrel crossing far above the crosshair.
	local lift = if sidearm then 0.3 elseif bullpup then 0.57 else 0.33
	local roll = if sidearm then 0.47 elseif bullpup then 0.76 else 0.62
	local exposure = if bullpup then -0.73 else -0.82
	local depth = if sidearm then 0.38 else 0.34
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
		-depth * clear - 0.135 * sweep,
		0.24 * sweep - 0.25 * load
	) * CFrame.Angles(-0.28 * turn + 0.18 * load, 0.27 * turn, -0.19 * turn)
	return weapon, mag, reach, rack
end
return Motion
