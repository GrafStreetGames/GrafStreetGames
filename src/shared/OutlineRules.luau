--!strict
-- Which enemies get an outline: plain functions, so `lune run test` runs them.
local OutlineRules = {}

export type Candidate<K> = { key: K, distance: number, offCentre: number }

-- Lower wins. `offCentre` is how far from the crosshair, in half screen heights.
function OutlineRules.score(distance: number, offCentre: number): number
	return distance * (0.5 + offCentre)
end

-- The `max` best candidates. One that already has an outline counts as `keep` times its score (below 1), so two
-- enemies of about the same worth do not take the last outline from each other every frame.
function OutlineRules.pick<K>(
	candidates: { Candidate<K> },
	held: { [K]: boolean },
	max: number,
	keep: number
): { [K]: boolean }
	local ranked: { { key: K, score: number } } = {}
	for index, candidate in candidates do
		local score = OutlineRules.score(candidate.distance, candidate.offCentre)
		if held[candidate.key] then
			score *= keep
		end
		ranked[index] = { key = candidate.key, score = score }
	end
	table.sort(ranked, function(a: { key: K, score: number }, b: { key: K, score: number })
		return a.score < b.score
	end)
	local chosen: { [K]: boolean } = {}
	for index = 1, math.min(max, #ranked) do
		chosen[ranked[index].key] = true
	end
	return chosen
end

-- Whether the straight line from `from` to `to` passes through a ball, such as a cloud of dust.
function OutlineRules.crosses(from: Vector3, to: Vector3, center: Vector3, radius: number): boolean
	local line = to - from
	local length = line:Dot(line)
	local along = if length > 0 then math.clamp((center - from):Dot(line) / length, 0, 1) else 0
	return (from + line * along - center).Magnitude <= radius
end

return OutlineRules
