--!strict
-- Portals that face down, under the shuttles and on pads that lean over: where they sit, when a body reaches one, and how it comes out.
-- Pure, so `lune run tests/FlatPortals.luau` runs it. The body never enters the hull: the trip is one step.

local Flat = {}

-- LookVector.Y below this. A little past what counts as a wall (Portals.MaxWallTilt), so ceilings and undersides.
local FACING_DOWN = -0.27
local FLAT_OVERHEAD = -0.9 -- below this there is no level way out of it to face
local GROWN = 0.5 -- how far outside the oval a body still counts
local INSIDE = 1 -- how far inside the oval a body comes out
local SINKING = -0.5 -- falling faster than this, a body is leaving, not arriving
local UNDER = 0.15 -- half the panel's thickness

function Flat.isDown(portal: CFrame): boolean
	return portal.LookVector.Y < FACING_DOWN
end

-- The two places on a panel, in the panel's space, nearer to `across` first. LookVector down, up along the nose.
function Flat.slots(offset: number, across: number): { CFrame }
	local side = if across < 0 then -1 else 1
	local slots = {}
	for _, x in { side * offset, -side * offset } do
		table.insert(slots, CFrame.lookAlong(Vector3.new(x, -UNDER, 0), -Vector3.yAxis, -Vector3.zAxis))
	end
	return slots
end

local function oval(size: Vector2, at: Vector3, grow: number): number
	return (at.X / (size.X / 2 + grow)) ^ 2 + (at.Y / (size.Y / 2 + grow)) ^ 2
end

-- Whether this step brings the body to the portal. `carried` is the portal's velocity. The second result is how far
-- from the centre the body arrives, to choose between two.
function Flat.contact(
	portal: CFrame,
	size: Vector2,
	position: Vector3,
	velocity: Vector3,
	carried: Vector3,
	dt: number,
	reach: number
): (boolean, number)
	local gap = (position - portal.Position):Dot(portal.LookVector)
	local inward = -velocity:Dot(portal.LookVector)
	-- A body above the plane is on the deck, and never trips.
	if gap < 0 or inward <= SINKING or gap - math.max(inward, 0) * dt > reach then
		return false, 0
	end
	local after = if inward > 0 then math.clamp((gap - reach) / inward, 0, dt) else 0
	local at = portal:PointToObjectSpace(position + (velocity - carried) * after)
	if oval(size, at, GROWN) > 1 then
		return false, 0
	end
	return true, Vector2.new(at.X, at.Y).Magnitude
end

-- Where the root comes out below a portal facing down. `at` is where it went in, in the entry's space.
function Flat.exitBelow(exit: CFrame, size: Vector2, at: Vector3, gap: number): Vector3
	local x, y = -at.X, at.Y
	local far = math.sqrt(oval(size, Vector3.new(x, y, 0), -INSIDE))
	if far > 1 then
		x, y = x / far, y / far
	end
	return exit * Vector3.new(x, y, 0) + exit.LookVector * gap
end

function Flat.exitVelocity(exit: CFrame, velocity: Vector3, least: number): Vector3
	return exit.LookVector * math.max(velocity.Magnitude, least)
end

-- Where the player looks on coming out: level out of a gate, or along the nose and down under a shuttle.
function Flat.face(exit: CFrame, pitch: number): Vector3
	-- A pad that leans over still has a way it faces.
	local down = exit.LookVector.Y < FLAT_OVERHEAD
	local ahead = if down then exit.UpVector else exit.LookVector
	ahead = Vector3.new(ahead.X, 0, ahead.Z).Unit
	if not down then
		return ahead
	end
	local angle = math.rad(pitch)
	return ahead * math.cos(angle) + Vector3.yAxis * math.sin(angle)
end

return Flat
