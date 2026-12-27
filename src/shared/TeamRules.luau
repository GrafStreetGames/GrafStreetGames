--!strict
-- Who joins which team and which pad they spawn on. Plain functions: see MatchRules.
export type Counts = { North: number, South: number }

local TeamRules = {}

local function other(side: string): string
	return if side == "North" then "South" else "North"
end
TeamRules.other = other

-- The smaller team; on a tie the one with fewer points, then the one that did not get the last player.
function TeamRules.pickTeam(counts: Counts, scores: Counts, last: string): string
	if counts.North ~= counts.South then
		return if counts.North < counts.South then "North" else "South"
	end
	if scores.North ~= scores.South then
		return if scores.North < scores.South then "North" else "South"
	end
	return other(last)
end

-- The team that should give up a player, or nil while the difference is below the gap.
function TeamRules.needsMove(counts: Counts, gap: number): string?
	if counts.North - counts.South >= gap then
		return "North"
	elseif counts.South - counts.North >= gap then
		return "South"
	end
	return nil
end

-- Which of these players to move: the first not moved within `sameAgain`, else the one moved longest ago.
function TeamRules.pickMover(movedAt: { number }, now: number, sameAgain: number): number
	local oldest = 1
	for index, at in movedAt do
		if now - at >= sameAgain then
			return index
		end
		if at < movedAt[oldest] then
			oldest = index
		end
	end
	return oldest
end

-- A returning player gets the old team back unless that would leave a difference of `gap` or more.
function TeamRules.canRejoin(old: string, counts: Counts, gap: number): boolean
	local mine = if old == "North" then counts.North else counts.South
	local theirs = if old == "North" then counts.South else counts.North
	return mine + 1 - theirs < gap
end

local function nearest(point: Vector3, others: { Vector3 }): number
	local best = math.huge
	for _, position in others do
		best = math.min(best, (position - point).Magnitude)
	end
	return best
end

-- The index of the pad to use: free of bodies and recent use, then farthest from the enemies, then from anyone.
-- With every pad taken it still returns one.
function TeamRules.pickPad(
	pads: { Vector3 },
	bodies: { Vector3 },
	enemies: { Vector3 },
	reserved: { [number]: boolean },
	radius: number
): number
	local best, bestFree, bestEnemy, bestBody = 1, false, -1, -1
	for index, pad in pads do
		local body = nearest(pad, bodies)
		local free = not reserved[index] and body > radius
		local enemy = nearest(pad, enemies)
		local better = if free ~= bestFree
			then free
			elseif enemy ~= bestEnemy then enemy > bestEnemy
			else body > bestBody
		if better then
			best, bestFree, bestEnemy, bestBody = index, free, enemy, body
		end
	end
	return best
end

return TeamRules
