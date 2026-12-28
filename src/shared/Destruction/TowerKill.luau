--!strict
-- Who large falling rubble kills. Pure (only methods of the poses given), so the server and the Lune test agree.
local TowerKill = {}

export type Box = { at: CFrame, size: Vector3 } -- `at` from the shard's pose

local function inside(cframe: any, size: any, point: any, pad: number): boolean
	local at = cframe:PointToObjectSpace(point)
	return math.abs(at.X) < size.X / 2 + pad
		and math.abs(at.Y) < size.Y / 2 + pad
		and math.abs(at.Z) < size.Z / 2 + pad
end

-- Whether a shard moving from pose `from` to pose `to` passes through `point`. The way is walked in steps of
-- `pad` studs or less, so nothing fast jumps over a body.
function TowerKill.swept(boxes: { Box }, from: any, to: any, reach: number, point: any, pad: number): boolean
	local moved = (to.Position - from.Position).Magnitude
	local turned = (to.LookVector - from.LookVector).Magnitude + (to.UpVector - from.UpVector).Magnitude
	local travel = moved + turned * reach
	if travel < 0.05 or (to.Position - point).Magnitude > reach + travel + pad * 2 then
		return false
	end
	local steps = math.ceil(travel / pad)
	for i = 0, steps do
		local pose = from:Lerp(to, i / steps)
		for _, box in boxes do
			if inside(pose * box.at, box.size, point, pad) then
				return true
			end
		end
	end
	return false
end

-- Whether `point` lies under a shard come to rest at `pose`: pinned, however far it stopped above the body.
-- `up` is one stud straight up.
function TowerKill.under(
	boxes: { Box },
	pose: any,
	reach: number,
	point: any,
	up: any,
	height: number,
	pad: number
): boolean
	local off = pose.Position - point
	if math.abs(off.X) > reach + pad or math.abs(off.Z) > reach + pad or off.Y < -reach then
		return false
	end
	for h = 0, height do
		local above = point + up * h
		for _, box in boxes do
			if inside(pose * box.at, box.size, above, pad * 0.5) then
				return true
			end
		end
	end
	return false
end

-- A shard with something solid in it: its boxes, how far they reach, and its recorded way down.
export type Falling = { boxes: { Box }, reach: number, track: any }

-- Whether any falling shard kills at `point` between the clocks `from` and `to`: by passing through it, or by
-- coming to rest over it. `poseAt` is TowerPlayback.at, `up` one stud straight up.
function TowerKill.hit(
	falling: { Falling },
	poseAt: (any, number, number) -> any,
	step: number,
	from: number,
	to: number,
	point: any,
	up: any,
	config: any
): boolean
	for _, shard in falling do
		local track = shard.track
		local rest = track.start + step * (#track.poses - 1)
		if to < track.start or from >= rest then
			continue
		end
		local a = poseAt(track, step, math.max(from, track.start))
		local b = poseAt(track, step, to)
		if TowerKill.swept(shard.boxes, a, b, shard.reach, point, config.body) then
			return true
		end
		local last = track.poses[#track.poses]
		if
			to >= rest
			and TowerKill.under(shard.boxes, last, shard.reach, point, up, config.pinned, config.body)
		then
			return true
		end
	end
	return false
end

-- The furthest any corner of the boxes is from the shard's pose.
function TowerKill.reach(boxes: { Box }): number
	local reach = 0
	for _, box in boxes do
		reach = math.max(reach, box.at.Position.Magnitude + box.size.Magnitude / 2)
	end
	return reach
end

return TowerKill
