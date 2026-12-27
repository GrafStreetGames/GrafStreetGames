--!strict
-- Which part of a portal a body fits through. Pure: positions are the root's, in the portal's object space
-- (X across, Y up, the room at -Z).
--
-- The ring is an oval, but a body is not a point. `fit` is where the root may be: chest and shoulders inside the ring,
-- head under its top, feet no lower than its lowest point. The feet may cross the lower rim beside that point,
-- because the ring stands on the floor and nobody could walk in otherwise.
-- Everything in `fit` keeps the body inside the box that Placement checks, so coming out always fits.

local Opening = {}

-- Body measurements from the root's centre, in studs. Fixed, because the limbs' real positions are animated.
local HALF_WIDTH = 1
local HEAD_HEIGHT = 1.5

-- The nearest spot to `at` where an upright body fits, on the portal's plane.
function Opening.fit(size: Vector2, at: Vector3, footDepth: number): Vector3
	local halfX, halfY = size.X / 2, size.Y / 2
	local bottom = -halfY + footDepth
	local y = math.clamp(at.Y, bottom, math.max(bottom, halfY - HEAD_HEIGHT))
	-- The ring is narrowest at the head when high up, and at the chest otherwise.
	local tightest = math.max(math.abs(y), y + HEAD_HEIGHT - 0.5) / halfY
	local side = math.max(0, halfX * math.sqrt(math.max(0, 1 - tightest * tightest)) - HALF_WIDTH)
	return Vector3.new(math.clamp(at.X, -side, side), y, 0)
end

return Opening
