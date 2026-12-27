--!strict
-- The one piece of portal geometry that travel, shots, sound and the portal view all share.
-- Pure: no services and no state, so it is safe in the simulation, in client effects and in tests.
--
-- An opening is an oval: the ellipse that fits `size`.
-- A portal's CFrame sits at the centre of its opening, on the wall's surface.
-- LookVector points out of the wall into the room, and UpVector is the portal's up.

export type Portal = {
	cframe: CFrame,
	size: Vector2, -- width, height
	exit: Portal?, -- nil until the other end is placed
}

export type Segment = { from: Vector3, to: Vector3 }

export type Crossing = { entry: Portal, exit: Portal, distance: number } -- distance is path length so far

export type CastResult = {
	hit: RaycastResult?, -- what the cast finally hit, if anything
	position: Vector3, -- where it ended
	direction: Vector3, -- unit direction at the end, after every portal
	distance: number, -- total distance travelled, not counting the jumps
	segments: { Segment }, -- one straight piece per portal crossed, plus the last; for tracers
	crossings: { Crossing }, -- every portal passed, in order
}

local PortalMath = {}

-- Going in through the front of one portal means coming out of the front of the other: a half turn about up.
local HALF_TURN = CFrame.new(0, 0, 0, -1, 0, 0, 0, 1, 0, 0, 0, -1)

-- A portal lies on its wall, so a ray reaches both together. The portal wins over anything this close in front of it.
local SURFACE_TOLERANCE = 0.05
local MINIMUM_STEP = 1e-4

-- Maps world space at `entry` to world space at `exit`. Use it for points, directions and whole CFrames.
function PortalMath.transform(entry: CFrame, exit: CFrame): CFrame
	return exit * HALF_TURN * entry:Inverse()
end

-- Distance in front of the portal's plane. Negative means behind it, inside the wall.
function PortalMath.signedDistance(portal: Portal, point: Vector3): number
	return (point - portal.cframe.Position):Dot(portal.cframe.LookVector)
end

-- Where along `displacement` (0 to 1) the path enters the front of the opening, or nil if it doesn't.
function PortalMath.crossing(portal: Portal, origin: Vector3, displacement: Vector3): number?
	local from = portal.cframe:PointToObjectSpace(origin)
	local along = portal.cframe:VectorToObjectSpace(displacement)
	-- The front is -Z, so entering means moving towards +Z.
	if from.Z > 0 or along.Z <= 0 then
		return nil
	end
	local fraction = -from.Z / along.Z
	if fraction > 1 then
		return nil
	end
	local at = from + along * fraction
	local x, y = at.X / (portal.size.X / 2), at.Y / (portal.size.Y / 2)
	return if x * x + y * y <= 1 then fraction else nil
end

-- Casts a ray that continues through linked portals. Portals with no exit behave like plain wall.
-- `raycast` is normally `function(origin, displacement) return workspace:Raycast(origin, displacement, params) end`.
-- Start shots at the eye, not the muzzle: a muzzle can poke through a portal's plane, and from behind it doesn't count.
-- `params` applies to the whole path, so a filter that excludes the shooter also stops them hitting themselves.
-- After `maxHops` portals the next one is treated as solid, so facing portals can't loop forever.
-- A ray ignores what it starts inside, and every piece after a portal starts on the exit's plane. `atExit` answers
-- for whatever spans that point: what it returns ends the cast there, with no distance added.
function PortalMath.cast(
	portals: { Portal },
	origin: Vector3,
	displacement: Vector3,
	raycast: (origin: Vector3, displacement: Vector3) -> RaycastResult?,
	maxHops: number,
	atExit: ((origin: Vector3, direction: Vector3) -> RaycastResult?)?
): CastResult
	local remaining = displacement.Magnitude
	local direction = if remaining > 0 then displacement.Unit else Vector3.zero
	local segments: { Segment } = {}
	local crossings: { Crossing } = {}
	local travelled = 0
	local hops = 0

	while remaining > MINIMUM_STEP do
		local hit = raycast(origin, direction * remaining)
		local reach = if hit then hit.Distance else remaining

		local nearest: Portal? = nil
		local nearestDistance = math.huge
		for _, portal in portals do
			-- Most portals are nowhere near, and this is much cheaper than the oval test.
			if
				(portal.cframe.Position - origin).Magnitude
				> reach + portal.size.Magnitude / 2 + SURFACE_TOLERANCE
			then
				continue
			end
			local fraction = if portal.exit
				then PortalMath.crossing(portal, origin, direction * remaining)
				else nil
			if not fraction then
				continue
			end
			local distance = fraction * remaining
			-- Measured straight out from the wall, so a grazing shot gets the same tolerance as a square one.
			local depth = (distance - reach) * -direction:Dot(portal.cframe.LookVector)
			if depth <= SURFACE_TOLERANCE and distance < nearestDistance then
				nearest = portal
				nearestDistance = distance
			end
		end

		local exit = if nearest then nearest.exit else nil
		if not nearest or not exit or hops >= maxHops then
			local position = origin + direction * reach
			table.insert(segments, { from = origin, to = position })
			return {
				hit = hit,
				position = position,
				direction = direction,
				distance = travelled + reach,
				segments = segments,
				crossings = crossings,
			}
		end

		local entryPoint = origin + direction * nearestDistance
		table.insert(segments, { from = origin, to = entryPoint })
		local through = PortalMath.transform(nearest.cframe, exit.cframe)
		origin = through * entryPoint
		direction = through:VectorToWorldSpace(direction).Unit
		travelled += nearestDistance
		table.insert(crossings, { entry = nearest, exit = exit, distance = travelled })
		remaining -= nearestDistance
		hops += 1

		local spanning = if atExit then atExit(origin, direction) else nil
		if spanning then
			table.insert(segments, { from = origin, to = origin })
			return {
				hit = spanning,
				position = origin,
				direction = direction,
				distance = travelled,
				segments = segments,
				crossings = crossings,
			}
		end
	end

	return {
		hit = nil,
		position = origin,
		direction = direction,
		distance = travelled,
		segments = segments,
		crossings = crossings,
	}
end

return PortalMath
