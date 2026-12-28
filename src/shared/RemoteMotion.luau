--!strict
-- Draws a body between the positions that arrived, a little in the past. No engine calls: see tests/RemoteMotion.luau.

export type Config = {
	Delay: number,
	Correct: number,
	Reset: number,
	Still: number,
	Jump: number,
	Samples: number,
}
export type Sample = { time: number, position: Vector3 }
export type Track = { samples: { Sample }, key: unknown }
export type Clock = { time: number? }

local RemoteMotion = {}

function RemoteMotion.track(): Track
	return { samples = {}, key = nil }
end

-- One clock for everybody, so one moment describes the whole screen. It runs with the frames, is pulled toward
-- `newest - Delay`, never passes the newest state and never goes back (short of a reset).
function RemoteMotion.advance(clock: Clock, newest: number, dt: number, config: Config): number
	local target = newest - config.Delay
	local last = clock.time
	if not last or math.abs(target - (last + dt)) > config.Reset then
		clock.time = target
		return target
	end
	local run = last + dt
	run += (target - run) * math.min(1, config.Correct * dt)
	local now = math.max(last, math.min(run, newest))
	clock.time = now
	return now
end

-- Call every frame with the newest state. `stamp` is the server time of that state. `key` changing (a portal trip)
-- or a jump forgets what came before, so nobody glides across a teleport.
function RemoteMotion.push(track: Track, stamp: number, position: Vector3, key: unknown, config: Config)
	local samples = track.samples
	local last = samples[#samples]
	if
		last and (track.key ~= key or (position - last.position).Magnitude > config.Jump or stamp < last.time)
	then
		table.clear(samples)
		last = nil
	end
	track.key = key
	if last then
		-- The same position again is a frame without news, unless it has lasted: then they are standing.
		if position == last.position and stamp - last.time < config.Still then
			return
		end
		if stamp == last.time then
			last.position = position
			return
		end
		-- They stood and set off: they left the old spot just now, not when it was first recorded.
		if stamp - last.time > config.Still then
			table.insert(samples, { time = stamp - config.Still, position = last.position })
		end
	end
	table.insert(samples, { time = stamp, position = position })
	while #samples > config.Samples do
		table.remove(samples, 1)
	end
end

-- Where they were at `at`. Before the oldest or after the newest position it holds there.
function RemoteMotion.sample(track: Track, at: number): Vector3?
	local samples = track.samples
	local newer = samples[#samples]
	if not newer then
		return nil
	end
	for index = #samples - 1, 1, -1 do
		if at >= newer.time then
			break
		end
		local older = samples[index]
		if at >= older.time then
			return older.position:Lerp(newer.position, (at - older.time) / (newer.time - older.time))
		end
		newer = older
	end
	return newer.position
end

return RemoteMotion
