--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)
local up = Vector3.yAxis
local x, z = Vector3.xAxis, Vector3.zAxis
local Traversal = {}

type WayThrough = (hit: RaycastResult) -> boolean

local function ledge(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	isWayThrough: WayThrough?
): Vector3?
	if wish.Magnitude < config.MantleApproach then
		return nil
	end
	local dir = wish.Unit
	local feet = root.Position - up * sole
	local radius = math.max(root.Size.X, root.Size.Z) * 0.5
	local face =
		workspace:Raycast(feet + up * config.MantleMinHeight, dir * (radius + config.MantleReach), params)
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

-- True when the face ends within a few studs ahead: a post or the last bit of a wall.
function Traversal.Brush(root: BasePart, wish: Vector3, normal: Vector3, params: RaycastParams): boolean
	local along = wish - normal * wish:Dot(normal)
	if along.Magnitude < 0.1 then
		return false
	end
	local width = math.max(root.Size.X, root.Size.Z) * 0.5
	local reach = width + config.WallReach + 0.5
	-- The wall may continue behind a post. Do not immediately grab it
	-- again while the player is still pushing into that obstruction.
	local path = along.Unit * config.WallRunMinLength
	if workspace:Raycast(root.Position, path, params) then
		return true
	end
	local from = root.Position + path
	local hit = workspace:Raycast(from, -normal * reach, params)
	return not hit or hit.Normal:Dot(normal) < config.SameWallDot
end

function Traversal.Probe(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	last: Vector3,
	runNormal: Vector3,
	jumpPressed: boolean,
	travel: Vector3?,
	isWayThrough: WayThrough? -- whether a hit is an open portal, which is no wall
): (Vector3?, Vector3?, number?, Vector3?)
	local target = if jumpPressed then ledge(root, sole, wish, params, isWayThrough) else nil
	local best: Vector3? = nil
	local bestAlignment = math.huge
	local nearest = math.huge
	local cf = root.CFrame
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
	-- Only turn onto a face that continues away from the old wall. A post
	-- in the runner's path ends the drive and stays solid.
	if travel and travel.Magnitude > 0.5 and wish:Dot(travel) > -0.5 then
		local dir = travel.Unit
		local hit = workspace:Raycast(root.Position, dir * (halfWidth(dir) + config.WallReach), params)
		if hit and math.abs(hit.Normal.Y) <= config.WallMaxUpDot then
			local h = (hit.Normal - up * hit.Normal.Y).Unit
			if
				h:Dot(last) < config.SameWallDot
				and h:Dot(dir) < -0.5
				and not (isWayThrough and isWayThrough(hit))
			then
				local outside = root.Position + runNormal * (halfWidth(runNormal) + config.WallRunSample)
				local nextFace = workspace:Raycast(outside, dir * (hit.Distance + config.WallReach), params)
				if nextFace and nextFace.Normal:Dot(h) >= config.SameWallDot then
					return h, target, nil, nil
				end
				return nil, target, nil, h
			end
		end
	end
	if travel and travel.Magnitude > 0.5 and runNormal.Magnitude > 0.5 then
		local reach = halfWidth(runNormal) + config.WallReach + config.WallHoldReach
		local function sample(offset: Vector3): (number?, Vector3?)
			local hit = workspace:Raycast(root.Position + offset, -runNormal * reach, params)
			if not hit or hit.Normal:Dot(runNormal) < config.SameWallDot then
				return nil, nil
			end
			-- A run carries on past a portal in its own wall, unless the runner steers in.
			local isEntering = wish:Dot(runNormal) <= -config.PortalSteerIn
				and isWayThrough
				and isWayThrough(hit)
			if isEntering then
				return nil, nil
			end
			return hit.Distance, (hit.Normal - up * hit.Normal.Y).Unit
		end
		-- The face's own normal, so a wall bent a few degrees at a time (a curved portal pad) is followed round: the
		-- tolerance holds per joint, not from where the run began.
		local distance, face = sample(Vector3.zero)
		if not distance then
			-- A seam needs backing on BOTH sides. One ray behind the runner
			-- must never extend a wall beyond its end.
			local step = travel.Unit * config.WallRunSample
			local ahead, behind = sample(step), sample(-step)
			if ahead and behind and math.abs(ahead - behind) <= config.WallRunClearance then
				distance = (ahead + behind) * 0.5
			end
		end
		if distance and wish:Dot(runNormal) <= config.WallRunIntent then
			local width = math.max(root.Size.X, root.Size.Z) * 0.5
			return face or runNormal, target, distance - width - config.WallRunClearance, nil
		end
	end
	for _, dir in directions do
		local reach = halfWidth(dir) + config.WallReach
		local hit = workspace:Raycast(root.Position, dir * (reach + config.WallHoldReach), params)
		if hit and math.abs(hit.Normal.Y) <= config.WallMaxUpDot then
			local h = (hit.Normal - up * hit.Normal.Y).Unit
			-- The face already being run on holds a little further: turning the body changes its
			-- width, and a catch at the edge of reach must not drop and count as a second run.
			local held = h:Dot(runNormal) >= config.SameWallDot
			local isPassing = held and wish:Dot(h) > -config.PortalSteerIn
			if
				h:Dot(last) < config.SameWallDot
				and (held or hit.Distance <= reach)
				and (isPassing or not (isWayThrough and isWayThrough(hit)))
			then
				-- Stay on the current face at corners, then favor travel along a wall over an end cap.
				local current = h:Dot(runNormal) >= config.SameWallDot and wish:Dot(h) <= config.WallRunIntent
				local alignment = if current then -1 else math.abs(h:Dot(wish))
				if alignment < bestAlignment or (alignment == bestAlignment and hit.Distance < nearest) then
					best, bestAlignment, nearest = h, alignment, hit.Distance
				end
			end
		end
	end
	return best, target, nil, nil
end

return table.freeze(Traversal)
