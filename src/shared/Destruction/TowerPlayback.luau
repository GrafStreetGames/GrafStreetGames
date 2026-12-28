--!strict
-- Reads the recorded shatter. Each shard is one text of whole numbers: position in tenths of a stud and turn
-- (axis times angle) in hundredths of a radian, the first sample as it is and every later one as the change.
local TowerPlayback = {}

export type Track = { start: number, poses: { CFrame } }

-- `lib` stands in for the engine's CFrame and Vector3 under Lune.
local function cframe(v: { number }, lib: any): CFrame
	local CFrame: any = if lib then lib.CFrame else CFrame
	local Vector3: any = if lib then lib.Vector3 else Vector3
	local turn = Vector3.new(v[4], v[5], v[6]) / 100
	local angle = turn.Magnitude
	local at = Vector3.new(v[1], v[2], v[3]) / 10
	if angle < 1e-4 then
		return CFrame.new(at)
	end
	return CFrame.new(at) * CFrame.fromAxisAngle(turn / angle, angle)
end

function TowerPlayback.decode(text: string, start: number, lib: any?): Track
	local poses, v, i = {}, { 0, 0, 0, 0, 0, 0 }, 0
	for number in string.gmatch(text, "-?%d+") do
		local k = i % 6 + 1
		v[k] += tonumber(number) :: number
		i += 1
		if k == 6 then
			table.insert(poses, cframe(v, lib))
		end
	end
	return { start = start, poses = poses }
end

function TowerPlayback.at(track: Track, step: number, time: number): CFrame
	local u = math.max(time - track.start, 0) / step
	local i = math.floor(u)
	local a = track.poses[i + 1]
	local b = track.poses[i + 2]
	if not a or not b then
		return track.poses[#track.poses]
	end
	return a:Lerp(b, u - i)
end

return TowerPlayback
