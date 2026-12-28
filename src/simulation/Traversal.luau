--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- Here, not in a function: GetService is not allowed inside a simulation callback.
local PhysicsService = game:GetService("PhysicsService")
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)
local up = Vector3.yAxis
local x, z = Vector3.xAxis, Vector3.zAxis
local Traversal = {}

-- The relief layer, set up by src/server/WallRelief.server.luau.
Traversal.ProbeGroup = "WallProbe"
Traversal.ReliefTag = "WallRelief"

-- Stretches ahead of the body that are read for relief, in studs along the run. They reach far enough
-- that the deepest relief is stepped round at a few studs/s, and are short enough to say how far it is.
local WINDOWS = table.freeze({
	{ -1.5, 3 },
	{ 3, 6 },
	{ 6, 9 },
	{ 9, 12 },
	{ 12, 16 },
	{ 16, 20 },
	{ 20, 24 },
	{ 24, 28 },
	{ 28, 32 },
	{ 32, 36 },
	{ 36, 40 },
})
-- More than the parts of one sign: a hit that does not count is passed over, not the end of the reading.
local MOST_PASSED = 64
local START_OUT = 3.6
local THIN = 0.1
-- Root centre to the top of the head, about.
local HEAD = 1.8

-- Nil while the relief layer is not there; the run then behaves as on a flat wall.
function Traversal.ProbeParams(exclude: { Instance }): RaycastParams?
	if not PhysicsService:IsCollisionGroupRegistered(Traversal.ProbeGroup) then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.CollisionGroup = Traversal.ProbeGroup
	params.RespectCanCollide = false
	params.IgnoreWater = true
	return params
end

-- The first hit that is solid or relief. Other queryable non-solid things (shuttle panels, effects,
-- parts only one side has) must not be read, or server and client would disagree.
local function firstSurface(
	cast: () -> RaycastResult?,
	params: RaycastParams,
	accept: ((RaycastResult) -> boolean)?
): RaycastResult?
	for _ = 1, MOST_PASSED do
		local hit = cast()
		if not hit then
			return nil
		end
		local part = hit.Instance :: BasePart
		if (part.CanCollide or part:HasTag(Traversal.ReliefTag)) and (not accept or accept(hit)) then
			return hit
		end
		params:AddToFilter(part)
	end
	return nil
end

-- The nearest solid or relief along a ray, for what only looks or poses: hands, sparks, the gun,
-- the camera and a lean. Without the relief layer it is the nearest solid.
function Traversal.Surface(origin: Vector3, direction: Vector3, exclude: { Instance }): RaycastResult?
	local params = Traversal.ProbeParams(exclude)
	if not params then
		local solid = RaycastParams.new()
		solid.FilterType = Enum.RaycastFilterType.Exclude
		solid.FilterDescendantsInstances = exclude
		solid.RespectCanCollide = true
		solid.IgnoreWater = true
		return workspace:Raycast(origin, direction, solid)
	end
	return firstSurface(function()
		return workspace:Raycast(origin, direction, params)
	end, params)
end

-- Root centre to the first surface in front of the run wall, per stretch, as { at, gap } with `at` the
-- studs ahead where the stretch begins. `dir` runs along the wall and `wallDistance` is root centre to
-- the solid face. A wall with nothing to step round costs one cast.
function Traversal.Gaps(
	root: BasePart,
	sole: number,
	normal: Vector3,
	dir: Vector3,
	wallDistance: number,
	vy: number,
	params: RaycastParams
): { { at: number, gap: number } }
	local position = root.Position
	local low, high = position.Y - sole + 0.6, position.Y + 2.6
	local start = position + normal * (START_OUT - wallDistance)
	-- A straight look-ahead cuts into an inside bend. Only discount the rise
	-- of a solid panel if the intervening faces join continuously at body height.
	local function followsBend(hit: RaycastResult, depth: number): boolean
		if depth <= THIN or not hit.Instance.CanCollide or hit.Instance:HasTag(Traversal.ReliefTag) then
			return false
		end
		local length = (hit.Position - position):Dot(dir)
		if length < 0.2 or length > 18 then
			return false
		end
		local count = math.ceil(length / 3)
		local step = (length - 0.04) / count
		local prev, rise, slope = normal, 0, 0
		for i = 1, count do
			local wall = workspace:Raycast(start + dir * (step * i), -normal * (START_OUT + 0.5), params)
			if
				not wall
				or not wall.Instance.CanCollide
				or math.abs(wall.Normal.Y) > 0.12
				or wall.Normal:Dot(prev) < config.SameWallDot
				or wall.Normal:Dot(normal) < 0.7
			then
				return false
			end
			local nextSlope = -wall.Normal:Dot(dir) / wall.Normal:Dot(normal)
			local height = START_OUT - wall.Distance
			local delta = height - rise
			if
				delta < step * math.min(slope, nextSlope) - 0.08
				or delta > step * math.max(slope, nextSlope) + 0.08
			then
				return false
			end
			prev, rise, slope = wall.Normal, height, nextSlope
		end
		return slope > 0.005 and math.abs(depth - rise) < 0.12
	end
	-- Studs still to run before a climbing body is up at something overhead, so that a ledge above is
	-- stepped round over the whole climb and not the moment it comes into the window.
	local function climbing(part: BasePart): number
		local cf, size = part.CFrame, part.Size
		local half = math.abs(cf.RightVector.Y) * size.X
			+ math.abs(cf.UpVector.Y) * size.Y
			+ math.abs(cf.LookVector.Y) * size.Z
		local over = cf.Position.Y - half / 2 - (position.Y + HEAD)
		return math.max(0, over) / math.max(vy, config.WallRunLift) * config.WallRunSpeed
	end
	local function window(from: number, to: number): (number?, number)
		local length = to - from
		-- As high and as low as the body can be by the time it gets there: what a rising run is about to
		-- meet is seen far off, not when it is already beside the head.
		local ahead = math.max(to, 0) / config.WallRunSpeed + 0.15
		local bottom = low + math.clamp(vy * ahead, -4, 0)
		local top = high + math.min(math.max(vy, config.WallRunLift) * ahead, 7)
		local centre = start + dir * ((from + to) / 2)
		centre = Vector3.new(centre.X, (bottom + top) / 2, centre.Z)
		local box = CFrame.fromMatrix(centre, dir, up)
		local size = Vector3.new(length, top - bottom, THIN)
		local function protrusion(hit: RaycastResult): number
			return START_OUT - THIN / 2 - hit.Distance
		end
		local hit = firstSurface(
			function()
				return workspace:Blockcast(box, size, -normal * (START_OUT + 0.5), params)
			end,
			params,
			function(found)
				-- Deeper than relief is an obstacle, which the body meets on its own.
				return protrusion(found) <= config.WallReliefMax
			end
		)
		if not hit then
			return nil, 0
		end
		if length <= 4.5 and followsBend(hit, protrusion(hit)) then
			return wallDistance, 0
		end
		return wallDistance - protrusion(hit), climbing(hit.Instance :: BasePart)
	end
	local all = window(WINDOWS[1][1], WINDOWS[#WINDOWS][2])
	if not all or all >= config.WallClear - THIN then
		return if all then { { at = 0, gap = all } } else {}
	end
	local gaps = {}
	for _, range in WINDOWS do
		local gap, climb = window(range[1], range[2])
		if gap then
			table.insert(gaps, { at = math.max(range[1], climb, 0), gap = gap })
		end
	end
	return gaps
end
type WayThrough = (hit: RaycastResult) -> boolean

-- Cast perpendicular to the last wall rather than choosing between world axes.
-- Across a panel joint, the chord through two nearby contacts turns smoothly.
-- Reject steps in depth, caps and isolated trim as evidence of a bend.
function Traversal.Track(
	position: Vector3,
	previous: Vector3,
	reach: number,
	params: RaycastParams
): (Vector3?, number?, RaycastResult?)
	local ray = -previous * reach
	local hit = workspace:Raycast(position, ray, params)
	if not hit or math.abs(hit.Normal.Y) > config.WallMaxUpDot then
		return nil, nil, nil
	end
	local face = (hit.Normal - up * hit.Normal.Y).Unit
	if face:Dot(previous) < config.SameWallDot then
		return nil, nil, nil
	end
	local span = 1.65
	local tangent = up:Cross(previous)
	local a = workspace:Raycast(position - tangent * span, ray, params)
	local b = workspace:Raycast(position + tangent * span, ray, params)
	if
		a
		and b
		and a.Normal:Dot(b.Normal) >= config.SameWallDot
		and a.Normal:Dot(b.Normal) < 0.99999
		and a.Normal:Dot(face) >= config.SameWallDot
		and b.Normal:Dot(face) >= config.SameWallDot
		and math.abs(a.Distance - hit.Distance) < 0.65
		and math.abs(b.Distance - hit.Distance) < 0.65
	then
		local slope = (b.Distance - a.Distance) / (2 * span)
		local chord = (previous + tangent * slope).Unit
		local low = a.Normal:Dot(tangent)
		local high = b.Normal:Dot(tangent)
		local side = chord:Dot(tangent)
		if side >= math.min(low, high) - 0.01 and side <= math.max(low, high) + 0.01 then
			face = chord
		end
	end
	return face, hit.Distance * previous:Dot(face), hit
end

local function ledge(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	extra: number,
	isWayThrough: WayThrough?
): Vector3?
	if wish.Magnitude < config.MantleApproach then
		return nil
	end
	local dir = wish.Unit
	local feet = root.Position - up * sole
	local radius = math.max(root.Size.X, root.Size.Z) * 0.5
	local face = workspace:Raycast(
		feet + up * config.MantleMinHeight,
		dir * (radius + config.MantleReach + extra),
		params
	)
	if not face or math.abs(face.Normal.Y) > config.WallMaxUpDot or (isWayThrough and isWayThrough(face)) then
		return nil
	end
	local inward = -(face.Normal - up * face.Normal.Y).Unit
	if dir:Dot(inward) < config.MantleApproach then
		return nil
	end
	local across = dir * face.Distance + inward * config.MantleInset
	local high = feet + up * (config.MantleMaxHeight + config.GroundTolerance)
	local top = workspace:Raycast(high + across, -up * config.MantleMaxHeight, params)
	if not top or top.Normal.Y < math.cos(math.rad(config.MaxSlopeDeg)) then
		return nil
	end
	local rise = top.Position.Y - feet.Y
	if rise < config.MantleMinHeight or rise > config.MantleMaxHeight then
		return nil
	end

	-- Check a supported landing footprint and the headroom along both legs of the climb.
	local side = inward:Cross(up) * radius
	local height = sole * 2 + config.MantleLift
	for _, offset in { Vector3.zero, side, -side } do
		local landing = top.Position + offset + up * config.GroundTolerance
		local support = workspace:Raycast(landing, -up * (2 * config.GroundTolerance), params)
		if not support or support.Normal.Y < math.cos(math.rad(config.MaxSlopeDeg)) then
			return nil
		end
		local start = root.Position + offset
		if
			workspace:Raycast(start, up * (rise + height - sole), params)
			or workspace:Raycast(landing, up * height, params)
			or workspace:Raycast(landing + up * height, -across, params)
		then
			return nil
		end
	end
	return top.Position + up * sole
end

-- True when what stands in the way is no deeper than relief: the run wall is beside the body (or
-- just behind it, over an opening) and the way is clear further out than any relief reaches.
local function shallow(position: Vector3, normal: Vector3, path: Vector3, params: RaycastParams): boolean
	local along = path.Unit
	for _, back in { 0, config.WallGapBridge / 2 } do
		local from = position - along * back
		local beside = workspace:Raycast(from, -normal * config.WallHoldDistance, params)
		if beside and beside.Normal:Dot(normal) >= config.SameWallDot then
			local out = position + normal * (config.WallReliefMax + THIN - beside.Distance)
			return not workspace:Raycast(out, along * (path.Magnitude + THIN), params)
		end
	end
	return false
end

-- True when the face ends within a few studs ahead: a post or the last bit of a wall.
function Traversal.Brush(
	root: BasePart,
	wish: Vector3,
	normal: Vector3,
	params: RaycastParams,
	extra: number?,
	relieved: boolean?
): boolean
	local along = wish - normal * wish:Dot(normal)
	if along.Magnitude < 0.1 then
		return false
	end
	local width = math.max(root.Size.X, root.Size.Z) * 0.5
	local reach = width + config.WallReach + 0.5 + (extra or 0)
	-- The wall may continue behind a post. Do not immediately grab it
	-- again while the player is still pushing into that obstruction.
	local path = along.Unit * config.WallRunMinLength
	local post = workspace:Raycast(root.Position, path, params)
	if post and not (relieved and shallow(root.Position, normal, path, params)) then
		return true
	end
	local from = root.Position + path
	local hit = workspace:Raycast(from, -normal * reach, params)
	return not hit or hit.Normal:Dot(normal) < config.SameWallDot
end

export type Found = {
	normal: Vector3?,
	mantle: Vector3?,
	-- Root centre to the solid face.
	distance: number?,
	gap: number?,
	barrier: Vector3?,
}

-- The wall beside the body, the ledge to mantle, and a post that blocks the run.
-- With `relief` (the probe-group params) the wall is measured from what sticks out of it.
function Traversal.Probe(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	last: Vector3,
	runNormal: Vector3,
	jumpPressed: boolean,
	travel: Vector3?,
	relief: RaycastParams?,
	isWayThrough: WayThrough? -- whether a hit is an open portal, which is no wall
): Found
	local best: Vector3? = nil
	local bestAlignment = math.huge
	local nearest = math.huge
	local cf = root.CFrame
	local running = runNormal.Magnitude > 0.5
	-- The cardinal rays already cover forward and both sides for axis-aligned input.
	local directions = { x, -x, z, -z }
	if wish.Magnitude > config.MoveDeadzone and wish.X ~= 0 and wish.Z ~= 0 then
		local forward = wish.Unit
		local side = forward:Cross(up)
		table.insert(directions, forward)
		table.insert(directions, side)
		table.insert(directions, -side)
	end
	local function halfWidth(dir: Vector3): number
		return 0.5
			* (
				math.abs(dir:Dot(cf.RightVector)) * root.Size.X
				+ math.abs(dir:Dot(cf.LookVector)) * root.Size.Z
			)
	end
	local function flat(normal: Vector3): Vector3
		return (normal - up * normal.Y).Unit
	end
	local function upright(hit: RaycastResult?): boolean
		return hit ~= nil and math.abs(hit.Normal.Y) <= config.WallMaxUpDot
	end
	local function result(normal: Vector3?, distance: number?, barrier: Vector3?): Found
		local target: Vector3? = nil
		if jumpPressed then
			-- A run hovers off the wall, so its ledge is further away.
			local extra = if relief and running and distance then math.max(0, distance - 1) else 0
			target = ledge(root, sole, wish, params, extra, isWayThrough)
		end
		-- How far the run face is from where the run wants it, for a wall with no relief reading.
		local gap: number? = nil
		if running and travel and normal and distance and normal:Dot(runNormal) >= config.SameWallDot then
			gap = distance - math.max(root.Size.X, root.Size.Z) * 0.5 - config.WallRunClearance
		end
		return { normal = normal, mantle = target, distance = distance, gap = gap, barrier = barrier }
	end
	-- A face straight ahead of a run is an inner corner: it wins before the runner reaches it.
	-- Only turn onto a face that continues away from the old wall. A post deeper than relief
	-- in the runner's path ends the drive and stays solid.
	if travel and travel.Magnitude > 0.5 and wish:Dot(travel) > -0.5 then
		local dir = travel.Unit
		local reach = halfWidth(dir) + config.WallReach
		local hit = workspace:Raycast(root.Position, dir * reach, params)
		if not upright(hit) and relief then
			-- Relief on the next wall counts, when that wall is really behind it.
			local ridge = firstSurface(function()
				return workspace:Raycast(root.Position, dir * reach, relief)
			end, relief)
			if ridge and upright(ridge) then
				local behind = workspace:Raycast(
					ridge.Position - dir * 0.05,
					dir * (config.WallReliefMax + 0.05),
					params
				)
				if behind and behind.Normal:Dot(ridge.Normal) >= config.SameWallDot then
					hit = behind
				end
			end
		end
		-- A face that sticks out of the run wall no further than relief does is the side of a frame
		-- or a rib: the run steps round it and never stops at it.
		if hit and running and relief and shallow(root.Position, runNormal, dir * reach, params) then
			hit = nil
		end
		if hit and upright(hit) then
			local h = flat(hit.Normal)
			if
				h:Dot(last) < config.SameWallDot
				and h:Dot(dir) < -0.5
				and not (isWayThrough and isWayThrough(hit))
			then
				local outside = root.Position + runNormal * (halfWidth(runNormal) + config.WallRunSample)
				local nextFace = workspace:Raycast(outside, dir * (hit.Distance + config.WallReach), params)
				if nextFace and nextFace.Normal:Dot(h) >= config.SameWallDot then
					return result(h, hit.Distance * math.abs(dir:Dot(h)))
				end
				return result(nil, nil, h)
			end
		end
	end
	local heldDistance = config.WallHoldDistance
	if running and travel and travel.Magnitude > 0.5 then
		local reach = if relief
			then heldDistance
			else halfWidth(runNormal) + config.WallReach + config.WallHoldReach
		local h, distance, hit = Traversal.Track(root.Position, runNormal, reach, params)
		if
			h
			and distance
			and hit
			and h:Dot(last) < config.SameWallDot
			and (wish:Dot(h) > -config.PortalSteerIn or not (isWayThrough and isWayThrough(hit)))
		then
			return result(h, distance)
		end
	end
	for _, dir in directions do
		local reach = halfWidth(dir) + config.WallReach
		local far = reach + config.WallHoldReach
		if relief then
			far = math.max(reach + config.WallReliefMax, if running then heldDistance else 0)
		end
		local hit = workspace:Raycast(root.Position, dir * far, params)
		if hit and upright(hit) then
			local h = flat(hit.Normal)
			-- The face already being run on holds a little further: turning the body changes its
			-- width, and a catch at the edge of reach must not drop and count as a second run.
			local held = h:Dot(runNormal) >= config.SameWallDot
			local distance = hit.Distance * math.abs(dir:Dot(h))
			local within = hit.Distance <= reach
				or (held and hit.Distance <= (if relief then heldDistance else reach + config.WallHoldReach))
			-- A new catch is measured from the relief: the solid face may be further by its depth.
			if not within and not held and relief and hit.Distance <= reach + config.WallReliefMax then
				local along = wish - h * wish:Dot(h)
				if along.Magnitude < 0.1 then
					along = h:Cross(up)
				end
				local first = Traversal.Gaps(root, sole, h, along.Unit, distance, 0, relief)[1]
				within = first ~= nil and first.at == 0 and first.gap <= reach
			end
			-- A run carries on past a portal in its own wall, unless the runner steers in.
			local isPassing = held and wish:Dot(h) > -config.PortalSteerIn
			if
				h:Dot(last) < config.SameWallDot
				and within
				and (isPassing or not (isWayThrough and isWayThrough(hit)))
			then
				-- Stay on the current face at corners, then favor travel along a wall over an end cap.
				local current = held and wish:Dot(h) <= config.WallRunIntent
				local alignment = if current then -1 else math.abs(h:Dot(wish))
				if alignment < bestAlignment or (alignment == bestAlignment and distance < nearest) then
					best, bestAlignment, nearest = h, alignment, distance
				end
			end
		end
	end
	-- A short opening in the run wall: the same face a little further on still holds the run, and so
	-- does one the lower body is still against (the run rose a little over the top of a band).
	if running and travel and travel.Magnitude > 0.5 and bestAlignment >= 0 then
		local dir = travel.Unit
		if not best or best:Dot(runNormal) < config.SameWallDot then
			local half = config.WallGapBridge / 2
			for _, offset in { dir * half, dir * config.WallGapBridge, -up * config.WallRunLowHold } do
				local reach = if relief
					then heldDistance
					else halfWidth(runNormal) + config.WallReach + config.WallHoldReach
				local hit = workspace:Raycast(root.Position + offset, -runNormal * reach, params)
				if
					hit
					and upright(hit)
					and flat(hit.Normal):Dot(runNormal) >= config.SameWallDot
					and runNormal:Dot(last) < config.SameWallDot
					-- A run carries on past a portal in its own wall, unless the runner steers in.
					and not (wish:Dot(runNormal) <= -config.PortalSteerIn and isWayThrough and isWayThrough(
						hit
					))
					and wish:Dot(runNormal) <= config.WallRunIntent
				then
					return result(flat(hit.Normal), hit.Distance)
				end
			end
		end
	end
	return result(best, if best then nearest else nil)
end

return table.freeze(Traversal)
