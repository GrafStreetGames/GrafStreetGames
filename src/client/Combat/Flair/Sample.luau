--!strict
-- Shape-preserving cubic Hermite interpolation for nonuniform key times.
type Key = { number }

-- Weighted harmonic mean of adjacent secants. Hold still at a plateau or turn.
local function slope(left: number, right: number, h0: number, h1: number): number
	if left * right <= 0 then
		return 0
	end
	return 3 * (h0 + h1) / ((h0 + 2 * h1) / left + (2 * h0 + h1) / right)
end

local function channel(before: Key?, a: Key, b: Key, after: Key?, i: number, h: number, t: number): number
	local start, finish = a[i], b[i]
	if start == finish then
		return start
	end
	local secant = (finish - start) / h
	local outgoing, incoming = 0, 0
	if before then
		local prev = a[1] - before[1]
		outgoing = slope((start - before[i]) / prev, secant, prev, h)
	end
	if after then
		local following = after[1] - b[1]
		incoming = slope(secant, (after[i] - finish) / following, h, following)
	end
	local u = 1 - t
	local value = start + (finish - start) * t * t * (3 - 2 * t) + h * t * u * (u * outgoing - t * incoming)
	return math.clamp(value, math.min(start, finish), math.max(start, finish))
end

return function(track: { Key }, phase: number): CFrame
	-- Tracks contain a handful of keys. Keep the cursor local for rollback and seeking.
	local index = 1
	while index < #track - 1 and phase > track[index + 1][1] do
		index += 1
	end
	local before, a, b, after = track[index - 1], track[index], track[index + 1], track[index + 2]
	local h = b[1] - a[1]
	local t = math.clamp((phase - a[1]) / h, 0, 1)
	return CFrame.new(
		channel(before, a, b, after, 2, h, t),
		channel(before, a, b, after, 3, h, t),
		channel(before, a, b, after, 4, h, t)
	) * CFrame.Angles(
		math.rad(channel(before, a, b, after, 5, h, t)),
		math.rad(channel(before, a, b, after, 6, h, t)),
		math.rad(channel(before, a, b, after, 7, h, t))
	)
end
