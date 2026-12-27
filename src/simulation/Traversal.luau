--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)
local up = Vector3.yAxis
local x, z = Vector3.xAxis, Vector3.zAxis
local Traversal = {}

local function ledge(root: BasePart, sole: number, wish: Vector3, params: RaycastParams): Vector3?
	if wish.Magnitude < config.MantleApproach then
		return nil
	end
	local dir = wish.Unit
	local feet = root.Position - up * sole
	local radius = math.max(root.Size.X, root.Size.Z) * 0.5
	local face =
		workspace:Raycast(feet + up * config.MantleMinHeight, dir * (radius + config.MantleReach), params)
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

function Traversal.Probe(
	root: BasePart,
	sole: number,
	wish: Vector3,
	params: RaycastParams,
	last: Vector3,
	runNormal: Vector3,
	jumpPressed: boolean
): (Vector3?, Vector3?)
	local target = if jumpPressed then ledge(root, sole, wish, params) else nil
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
	for _, dir in directions do
		local radius = 0.5
			* (
				math.abs(dir:Dot(cf.RightVector)) * root.Size.X
				+ math.abs(dir:Dot(cf.LookVector)) * root.Size.Z
			)
		local hit = workspace:Raycast(root.Position, dir * (radius + config.WallReach), params)
		if hit and math.abs(hit.Normal.Y) <= config.WallMaxUpDot then
			local h = (hit.Normal - up * hit.Normal.Y).Unit
			if h:Dot(last) < config.SameWallDot then
				-- Stay on the current face at corners, then favor travel along a wall over an end cap.
				local current = h:Dot(runNormal) >= config.SameWallDot and wish:Dot(h) <= config.WallRunIntent
				local alignment = if current then -1 else math.abs(h:Dot(wish))
				if alignment < bestAlignment or (alignment == bestAlignment and hit.Distance < nearest) then
					best, bestAlignment, nearest = h, alignment, hit.Distance
				end
			end
		end
	end
	return best, target
end

return table.freeze(Traversal)
