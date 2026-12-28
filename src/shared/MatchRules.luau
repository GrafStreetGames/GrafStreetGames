--!strict
-- The rules of the match as plain functions: no engine services and no require, so `lune run test` runs them.
-- Teams are the strings "North" and "South"; "" is nobody. Config comes in as an argument.
export type Zone = { center: Vector3, radius: number, height: number }
export type Capture = { captureTime: number, speed: { number }, decayTime: number }
-- progress runs from -1 (held by South) through 0 (neutral) to 1 (held by North).
export type Objective = { owner: string, progress: number, contested: boolean }
export type Score = { north: number, south: number, clock: number }

local EPSILON = 1e-6

local MatchRules = {}

function MatchRules.inZone(position: Vector3, zone: Zone): boolean
	local x, z = position.X - zone.center.X, position.Z - zone.center.Z
	local up = position.Y - zone.center.Y
	return x * x + z * z <= zone.radius * zone.radius and up >= -1 and up <= zone.height
end

function MatchRules.newObjective(): Objective
	return { owner = "", progress = 0, contested = false }
end

local function toward(value: number, target: number, step: number): number
	if value < target then
		value = math.min(target, value + step)
	else
		value = math.max(target, value - step)
	end
	return if math.abs(value - target) < EPSILON then target else value
end

-- Advances one objective by dt with that many players of each team inside.
-- Returns "captured" or "neutralized" in the step where it happens.
function MatchRules.stepObjective(
	objective: Objective,
	north: number,
	south: number,
	dt: number,
	config: Capture
): string?
	objective.contested = north > 0 and south > 0
	if objective.contested then
		return nil
	end
	local rest = if objective.owner == "North" then 1 elseif objective.owner == "South" then -1 else 0
	if north == 0 and south == 0 then
		objective.progress = toward(objective.progress, rest, dt / config.decayTime)
		return nil
	end
	local count = math.max(north, south)
	local speed = config.speed[math.min(count, #config.speed)]
	local side = if north > 0 then "North" else "South"
	local goal = if north > 0 then 1 else -1
	local before = objective.progress
	objective.progress = toward(before, goal, speed * dt / config.captureTime)
	if objective.owner ~= "" and objective.owner ~= side and objective.progress * goal >= -EPSILON then
		objective.owner = ""
		objective.progress = 0
		return "neutralized"
	end
	if objective.owner ~= side and objective.progress == goal then
		objective.owner = side
		return "captured"
	end
	return nil
end

-- Which points are open, `elapsed` seconds into live play. Without a rotation every point is open for the whole match.
-- `sets` take turns every `every` seconds, the first one first. `total` is the length of a match: a change that would
-- fall on or after its end is not announced. `nextAt` is in live seconds.
export type Rotation = { sets: { { string } }, every: number, warning: number }
export type Turn = { open: { string }, upcoming: { string }?, nextAt: number? }

function MatchRules.turn(rotation: Rotation, elapsed: number, total: number): Turn
	-- The last tick of a match, at `total`, still belongs to the set before it.
	local index = math.floor((math.min(elapsed, total - 0.001) + EPSILON) / rotation.every)
	local nextAt = (index + 1) * rotation.every
	local turn: Turn = { open = rotation.sets[index % #rotation.sets + 1] }
	if nextAt < total - EPSILON and nextAt - elapsed <= rotation.warning + EPSILON then
		turn.upcoming = rotation.sets[(index + 1) % #rotation.sets + 1]
		turn.nextAt = nextAt
	end
	return turn
end

-- A closed point loses its owner and progress. `names` and `objectives` are in the same order. A point that stays
-- open keeps both.
function MatchRules.applyOpen(objectives: { Objective }, names: { string }, open: { string })
	for index, name in names do
		if not table.find(open, name) then
			objectives[index] = MatchRules.newObjective()
		end
	end
end

function MatchRules.newScore(): Score
	return { north = 0, south = 0, clock = 0 }
end

-- One point per held objective every `every` seconds. Not capped here, so that the winner is whoever earned more
-- in the last tick; the published score is capped with `shown`.
function MatchRules.stepScore(score: Score, owners: { string }, dt: number, config: { every: number })
	score.clock += dt
	while score.clock >= config.every - EPSILON do
		score.clock -= config.every
		for _, owner in owners do
			if owner == "North" then
				score.north += 1
			elseif owner == "South" then
				score.south += 1
			end
		end
	end
end

function MatchRules.shown(points: number, target: number): number
	return math.min(target, points)
end

-- "North", "South", "Draw", or nil while the match goes on. Takes the uncapped points: when both pass the target in
-- the same tick, more points win, and only equal points are a draw.
function MatchRules.winner(score: Score, target: number, timeUp: boolean): string?
	local reached = score.north >= target or score.south >= target
	if not reached and not timeUp then
		return nil
	end
	if score.north > score.south then
		return "North"
	elseif score.south > score.north then
		return "South"
	end
	return "Draw"
end

-- The phase that follows, or nil to stay. "Reset" is the moment between the end screen and the next warm-up.
function MatchRules.stepPhase(
	phase: string,
	remaining: number,
	winner: string?,
	players: number,
	minPlayers: number
): string?
	if phase == "Warmup" then
		return if remaining <= 0 and players >= minPlayers then "Live" else nil
	elseif phase == "Live" then
		if players == 0 then
			return "Reset"
		end
		return if winner then "End" else nil
	elseif phase == "End" then
		return if remaining <= 0 or players == 0 then "Reset" else nil
	end
	return nil
end

-- Who a death without a lethal shot goes to: the last one to hit, if that was at most `window` seconds ago.
function MatchRules.creditedAttacker(by: number?, at: number?, now: number, window: number): number?
	if by and at and now - at <= window then
		return by
	end
	return nil
end

-- Where a board of width x height goes in an area, leaving `clear` at the top free. Returns its scale and how far
-- its bottom edge is above the area's bottom: in the middle where there is room.
function MatchRules.placeBoard(
	areaWidth: number,
	areaHeight: number,
	width: number,
	height: number,
	clear: number
): (number, number)
	local scale = math.min(1.2, (areaWidth - 16) / width, (areaHeight - clear - 8) / height)
	local tall = height * scale
	return scale, math.max(8, math.min((areaHeight - tall) / 2, areaHeight - clear - tall))
end

-- Whole ticks in the saved time plus dt. A long hitch is cut down to maxCatchUp.
function MatchRules.ticks(saved: number, dt: number, tick: number, maxCatchUp: number): (number, number)
	local total = saved + math.min(dt, maxCatchUp)
	local count = math.floor((total + EPSILON) / tick)
	return count, total - count * tick
end

return MatchRules
