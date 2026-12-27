--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)
local up = Vector3.yAxis
local x, z = Vector3.xAxis, Vector3.zAxis
local Traversal = {}

-- The relief layer, set up by src/server/WallRelief.server.luau.
Traversal.ProbeGroup = "WallProbe"
Traversal.ReliefTag = "WallRelief"

-- Stretches ahead of the body that are read for relief, in studs along the run.
local WINDOWS = { near = { -1.5, 3 }, mid = { 3, 9 }, far = { 9, 20 } }
local START_OUT = 3.6
local THIN = 0.1

-- Nil while the relief layer is not there; the run then behaves as on a flat wall.
function Traversal.ProbeParams(exclude: { Instance }): RaycastParams?
	if not game:GetService("PhysicsService"):IsCollisionGroupRegistered(Traversal.ProbeGroup) then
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
	for _ = 1, 6 do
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

-- Root centre to the first surface in front of the run wall, per stretch. `dir` runs along the wall
-- and `wallDistance` is root centre to the solid face.
function Traversal.Gaps(
	root: BasePart,
	sole: number,
	normal: Vector3,
	dir: Vector3,
	wallDistance: number,
	vy: number,
	params: RaycastParams
): { near: number?, mid: number?, far: number? }
	local position = root.Position
	local bottom = position.Y - sole + 0.6 + math.clamp(vy * 0.15, -2, 0)
	local top = position.Y + 2.6 + math.clamp(vy * 0.15, 0, 2)
	local start = position + normal * (START_OUT - wallDistance)
	local function window(range: { number }): number?
		local length = range[2] - range[1]
		local centre = start + dir * ((range[1] + range[2]) / 2)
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
		return if hit then wallDistance - protrusion(hit) else nil
	end
	return { near = window(WINDOWS.near), mid = window(WINDOWS.mid), far = window(WINDOWS.far) }
end

local function ledge(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	extra: number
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
	if not face or math.abs(face.Normal.Y) > config.WallMaxUpDot then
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

-- True when the face ends within a few studs ahead: a post or the last bit of a wall.
function Traversal.Brush(
	root: BasePart,
	wish: Vector3,
	normal: Vector3,
	params: RaycastParams,
	extra: number?
): boolean
	local along = wish - normal * wish:Dot(normal)
	if along.Magnitude < 0.1 then
		return false
	end
	local reach = math.max(root.Size.X, root.Size.Z) * 0.5 + config.WallReach + 0.5 + (extra or 0)
	local from = root.Position + along.Unit * config.WallRunMinLength
	local hit = workspace:Raycast(from, -normal * reach, params)
	return not hit or hit.Normal:Dot(normal) < config.SameWallDot
end

-- Returns the wall's normal, the mantle target and the root centre's distance to the solid face.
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
	relief: RaycastParams?
): (Vector3?, Vector3?, number?)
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
	local function result(normal: Vector3?, distance: number?): (Vector3?, Vector3?, number?)
		local target: Vector3? = nil
		if jumpPressed then
			-- A run hovers off the wall, so its ledge is further away.
			local extra = if relief and running and distance then math.max(0, distance - 1) else 0
			target = ledge(root, sole, wish, params, extra)
		end
		return normal, target, distance
	end
	-- A face straight ahead of a run is an inner corner: it wins before the runner reaches it.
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
		if hit and upright(hit) then
			local h = flat(hit.Normal)
			if h:Dot(last) < config.SameWallDot and h:Dot(dir) < -0.5 then
				return result(h, hit.Distance * math.abs(dir:Dot(h)))
			end
		end
	end
	local heldDistance = config.WallHoldDistance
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
				local near = Traversal.Gaps(root, sole, h, along.Unit, distance, 0, relief).near
				within = near ~= nil and near <= reach
			end
			if h:Dot(last) < config.SameWallDot and within then
				-- Stay on the current face at corners, then favor travel along a wall over an end cap.
				local current = held and wish:Dot(h) <= config.WallRunIntent
				local alignment = if current then -1 else math.abs(h:Dot(wish))
				if alignment < bestAlignment or (alignment == bestAlignment and distance < nearest) then
					best, bestAlignment, nearest = h, alignment, distance
				end
			end
		end
	end
	-- A short opening in the run wall: the same face a little further on still holds the run.
	if relief and running and travel and travel.Magnitude > 0.5 and bestAlignment >= 0 then
		local dir = travel.Unit
		if not best or best:Dot(runNormal) < config.SameWallDot then
			for _, ahead in { config.WallGapBridge / 2, config.WallGapBridge } do
				local hit = workspace:Raycast(root.Position + dir * ahead, -runNormal * heldDistance, params)
				if
					hit
					and upright(hit)
					and flat(hit.Normal):Dot(runNormal) >= config.SameWallDot
					and runNormal:Dot(last) < config.SameWallDot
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
