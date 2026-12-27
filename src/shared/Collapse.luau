--!strict
-- The motion of the pieces a dead body breaks into: plain functions, so `lune run test` runs them.
local Collapse = {}

-- Seconds until something thrown up at `lift` from `height` above the floor lands.
function Collapse.landing(height: number, lift: number, gravity: number): number
	return (lift + math.sqrt(lift * lift + 2 * gravity * math.max(0, height))) / gravity
end

-- Where a piece is after t seconds, and how long it still is in the air. It stays where it lands.
function Collapse.at(
	start: Vector3,
	velocity: Vector3,
	gravity: number,
	floor: number,
	t: number
): (Vector3, number)
	local landing = Collapse.landing(start.Y - floor, velocity.Y, gravity)
	local flown = math.min(t, landing)
	local y = if t >= landing then floor else start.Y + velocity.Y * flown - gravity * flown * flown / 2
	return Vector3.new(start.X + velocity.X * flown, y, start.Z + velocity.Z * flown), landing - flown
end

-- 0 while solid, 1 when gone.
function Collapse.faded(t: number, hold: number, fade: number): number
	return math.clamp((t - hold) / fade, 0, 1)
end

return Collapse
