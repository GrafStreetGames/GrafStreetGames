--!strict

local TracerPath = {}

-- A sweep may stop partway through a tick. For constant acceleration the
-- displacement is the average of the two velocities times the flight time.
function TracerPath.lastStep(
	start: Vector3,
	finish: Vector3,
	velocity: Vector3,
	finalVelocity: Vector3,
	dt: number
): number
	local speed = (velocity + finalVelocity).Magnitude
	if speed < 1e-5 then
		return 0
	end
	return math.min(dt, 2 * (finish - start).Magnitude / speed)
end

-- Sample the same trajectory twice, separated by the shutter duration.
-- The muzzle offset and its first derivative both vanish as the paths join.
function TracerPath.segment(
	position: Vector3,
	velocity: Vector3,
	acceleration: Vector3,
	offset: Vector3,
	age: number,
	finishedAt: number?,
	trail: number,
	muzzleBlend: number
): (Vector3, Vector3, number)
	local elapsed = finishedAt or age
	local after = math.max(0, age - elapsed)
	local duration = math.min(elapsed, trail - after)
	if duration <= 1e-6 then
		return position, position, 0
	end

	local fade = 1 - after / trail
	local blend = if finishedAt then 0 else math.max(0, 1 - elapsed / muzzleBlend)
	local tailBlend = math.max(0, 1 - (elapsed - duration) / muzzleBlend)
	local head = position + offset * (blend * blend)
	local displacement = velocity * duration - acceleration * (0.5 * duration * duration)
	local tail = position - displacement + offset * (tailBlend * tailBlend)
	-- At point-blank range the barrel can stick through the struck surface.
	if (head - tail):Dot(velocity) <= 0 then
		return position, position, 0
	end
	return head, tail, fade
end

function TracerPath.intensity(distance: number, halfDistance: number): number
	local ratio = distance / halfDistance
	return 1 / (1 + ratio * ratio)
end

return TracerPath
