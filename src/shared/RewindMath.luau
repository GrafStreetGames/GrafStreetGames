--!strict
--!native
-- Lag compensation without the engine: how far back to look, where a body was, and whether a ray met it there.

export type Clamp = { MaxSeconds: number, PingFloor: number, PingCeiling: number, Fallback: number }
export type Pose = { time: number, center: Vector3, frames: { CFrame } }
export type History = { poses: { Pose }, size: number, count: number, key: unknown }

local RewindMath = {}

local function isFinite(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

-- `view` is the server time the client says it was looking at. It comes from the client, so it is only trusted
-- inside a window set by the ping.
function RewindMath.delay(view: unknown, now: number, ping: number, config: Clamp): number
	local lag = if isFinite(ping) and ping > 0 then ping else 0
	local delay = lag + config.Fallback
	if type(view) == "number" and isFinite(view) and view > 0 then
		delay = math.clamp(now - view, lag + config.PingFloor, lag + config.PingCeiling)
	end
	return math.min(delay, config.MaxSeconds)
end

function RewindMath.history(size: number): History
	return { poses = {}, size = size, count = 0, key = nil }
end

-- Returns the pose to fill in with this step's body. `key` changing (a portal trip, say) or a jump of more than
-- `jump` forgets everything older, so nobody is hit where they were before it.
function RewindMath.push(history: History, now: number, center: Vector3, key: unknown, jump: number): Pose
	if history.count > 0 then
		local last = history.poses[(history.count - 1) % history.size + 1]
		if history.key ~= key or (last.center - center).Magnitude > jump then
			history.count = 0
		end
	end
	history.key = key
	local slot = history.count % history.size + 1
	local pose = history.poses[slot]
	if not pose then
		pose = { time = now, center = center, frames = {} }
		history.poses[slot] = pose
	end
	pose.time, pose.center = now, center
	history.count += 1
	return pose
end

-- The two poses around `at` and how far from the first to the second. Outside what is kept, the nearest end.
function RewindMath.sample(history: History, at: number): (Pose?, Pose?, number)
	if history.count == 0 then
		return nil, nil, 0
	end
	local newer = history.poses[(history.count - 1) % history.size + 1]
	if at >= newer.time then
		return newer, newer, 0
	end
	for back = 1, math.min(history.count, history.size) - 1 do
		local older = history.poses[(history.count - 1 - back) % history.size + 1]
		if older.time <= at then
			return older, newer, (at - older.time) / (newer.time - older.time)
		end
		newer = older
	end
	return newer, newer, 0
end

-- Whether the segment from `origin` along `move` comes within `radius` of `center`.
function RewindMath.near(center: Vector3, radius: number, origin: Vector3, move: Vector3): boolean
	local toward = center - origin
	local length = move:Dot(move)
	local along = if length > 0 then math.clamp(toward:Dot(move) / length, 0, 1) else 0
	return (toward - move * along).Magnitude <= radius
end

-- Where along `move` (0 to 1) the segment enters a box, all in the box's own space. Starting inside counts as 0.
function RewindMath.box(half: Vector3, origin: Vector3, move: Vector3): number?
	local low, high = 0, 1
	local function slab(from: number, along: number, extent: number): boolean
		if math.abs(along) < 1e-9 then
			return math.abs(from) <= extent
		end
		local near, far = (-extent - from) / along, (extent - from) / along
		low = math.max(low, math.min(near, far))
		high = math.min(high, math.max(near, far))
		return low <= high
	end
	if
		slab(origin.X, move.X, half.X)
		and slab(origin.Y, move.Y, half.Y)
		and slab(origin.Z, move.Z, half.Z)
	then
		return low
	end
	return nil
end

-- One body as it was at one moment. Looked up once, then tested by every bullet that asks during a step.
export type Body = { older: Pose, newer: Pose, mix: number, center: Vector3, frames: { CFrame } }

function RewindMath.body(history: History, at: number): Body?
	local older, newer, mix = RewindMath.sample(history, at)
	if not older or not newer then
		return nil
	end
	return {
		older = older,
		newer = newer,
		mix = mix,
		center = older.center:Lerp(newer.center, mix),
		frames = {},
	}
end

-- The first of the body's boxes the segment meets: the share of `move` and which box. A segment with no length asks
-- which box holds the point.
function RewindMath.cast(
	body: Body,
	halves: { Vector3 },
	radius: number,
	origin: Vector3,
	move: Vector3
): (number?, number?)
	if not RewindMath.near(body.center, radius, origin, move) then
		return nil, nil
	end
	local older, newer = body.older, body.newer
	local best: number?, index: number? = nil, nil
	for i, half in halves do
		local frame = body.frames[i]
		if not frame then
			frame = if older == newer
				then older.frames[i]
				else older.frames[i]:Lerp(newer.frames[i], body.mix)
			body.frames[i] = frame
		end
		local hit = RewindMath.box(half, frame:PointToObjectSpace(origin), frame:VectorToObjectSpace(move))
		if hit and (not best or hit < best) then
			best, index = hit, i
		end
	end
	return best, index
end

return RewindMath
