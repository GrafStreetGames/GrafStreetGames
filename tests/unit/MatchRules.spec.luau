--!strict
return function(Rules: any): { [string]: () -> () }
	local capture = { captureTime = 10, speed = { 1, 4 / 3, 5 / 3, 2 }, decayTime = 20 }

	-- Seconds until the event, stepping at 0.1.
	local function time(objective: any, north: number, south: number, event: string): number
		for tick = 1, 1000 do
			if Rules.stepObjective(objective, north, south, 0.1, capture) == event then
				return tick / 10
			end
		end
		error(`{event} never happened`)
	end

	local function near(actual: number, expected: number)
		assert(math.abs(actual - expected) <= 0.1 + 1e-6, `expected {expected}, got {actual}`)
	end

	local function held(owner: string): any
		return { owner = owner, progress = if owner == "North" then 1 else -1, contested = false }
	end

	local cases: { [string]: () -> () } = {}

	cases["capture time by number of players, capped at four"] = function()
		near(time(Rules.newObjective(), 1, 0, "captured"), 10)
		near(time(Rules.newObjective(), 0, 4, "captured"), 5)
		near(time(Rules.newObjective(), 15, 0, "captured"), 5)
	end

	cases["an enemy objective goes neutral first"] = function()
		local objective = held("South")
		near(time(objective, 1, 0, "neutralized"), 10)
		assert(objective.owner == "" and objective.progress == 0)
		near(time(objective, 1, 0, "captured"), 10)
		assert(objective.owner == "North" and objective.progress == 1)
	end

	cases["contested freezes progress"] = function()
		local objective = Rules.newObjective()
		Rules.stepObjective(objective, 1, 0, 3, capture)
		local before = objective.progress
		Rules.stepObjective(objective, 1, 5, 3, capture)
		assert(objective.contested and objective.progress == before)
	end

	cases["an empty zone returns to its owner"] = function()
		local objective = held("North")
		Rules.stepObjective(objective, 0, 1, 5, capture)
		assert(objective.owner == "North" and objective.progress == 0.5)
		Rules.stepObjective(objective, 0, 0, 20, capture)
		assert(objective.progress == 1)
		local neutral = Rules.newObjective()
		Rules.stepObjective(neutral, 0, 1, 5, capture)
		Rules.stepObjective(neutral, 0, 0, 20, capture)
		assert(neutral.progress == 0 and neutral.owner == "")
	end

	cases["zones leave out the storeys above and below"] = function()
		local a = { center = Vector3.new(-384, 28, 0), radius = 28, height = 12 }
		local b = { center = Vector3.new(0, -24, 0), radius = 48, height = 12 }
		assert(Rules.inZone(Vector3.new(-384, 31, 27), a))
		assert(not Rules.inZone(Vector3.new(-384, 31, 29), a))
		assert(not Rules.inZone(Vector3.new(-384, 3, 0), a), "street below")
		assert(not Rules.inZone(Vector3.new(-384, 43, 0), a), "terrace")
		assert(Rules.inZone(Vector3.new(0, -21, 40), b))
		assert(not Rules.inZone(Vector3.new(0, -5, 40), b), "gallery")
	end

	cases["score per held objective, shown only up to the target"] = function()
		local score = Rules.newScore()
		for _ = 1, 100 do
			Rules.stepScore(score, { "North", "North", "South" }, 0.1, { every = 2 })
		end
		assert(score.north == 10 and score.south == 5, `{score.north} {score.south}`)
		assert(Rules.shown(score.north, 8) == 8 and Rules.shown(score.south, 8) == 5)
	end

	cases["winner, both at the target, and draws"] = function()
		assert(Rules.winner({ north = 10, south = 3 }, 10, false) == "North")
		assert(Rules.winner({ north = 9, south = 10 }, 10, false) == "South")
		assert(Rules.winner({ north = 10, south = 10 }, 10, false) == "Draw")
		assert(Rules.winner({ north = 4, south = 4 }, 10, true) == "Draw")
		assert(Rules.winner({ north = 4, south = 3 }, 10, true) == "North")
		assert(Rules.winner({ north = 4, south = 3 }, 10, false) == nil)
	end

	cases["both pass the target in one tick: more points win"] = function()
		local score = { north = 599, south = 599, clock = 0 }
		Rules.stepScore(score, { "North", "North", "South" }, 2, { every = 2 })
		assert(Rules.winner(score, 600, false) == "North")
		assert(Rules.shown(score.north, 600) == 600 and Rules.shown(score.south, 600) == 600)
	end

	cases["phases"] = function()
		assert(Rules.stepPhase("Warmup", 0, nil, 0, 1) == nil)
		assert(Rules.stepPhase("Warmup", 1, nil, 1, 1) == nil)
		assert(Rules.stepPhase("Warmup", 0, nil, 1, 1) == "Live")
		assert(Rules.stepPhase("Live", 100, nil, 1, 1) == nil)
		assert(Rules.stepPhase("Live", 100, "North", 1, 1) == "End")
		assert(Rules.stepPhase("Live", 100, nil, 0, 1) == "Reset")
		assert(Rules.stepPhase("End", 1, nil, 2, 1) == nil)
		assert(Rules.stepPhase("End", 0, nil, 2, 1) == "Reset")
	end

	cases["the same result at 30, 60 and 120 steps a second, and through a hitch"] = function()
		for _, rate in { 30, 60, 120 } do
			local objective, score = Rules.newObjective(), Rules.newScore()
			local saved, at, captured = 0, 0, nil
			local function step(dt: number)
				local count
				count, saved = Rules.ticks(saved, dt, 0.1, 1)
				for _ = 1, count do
					at += 0.1
					if Rules.stepObjective(objective, 1, 0, 0.1, capture) == "captured" then
						captured = at
					end
					Rules.stepScore(score, { objective.owner }, 0.1, { every = 2 })
				end
			end
			step(1) -- the hitch
			for _ = 1, rate * 19 do
				step(1 / rate)
			end
			near(captured, 10)
			assert(score.north == 6, `{rate}: {score.north}`)
		end
	end

	cases["a recent hit keeps the kill, an old or missing one does not"] = function()
		assert(Rules.creditedAttacker(-2, 10, 18, 8) == -2)
		assert(Rules.creditedAttacker(-2, 10, 18.1, 8) == nil)
		assert(Rules.creditedAttacker(nil, 10, 11, 8) == nil)
		assert(Rules.creditedAttacker(-2, nil, 11, 8) == nil)
	end

	cases["the end screen stays under the top bar"] = function()
		-- A 1096x660 window: the gui is 58 shorter than the screen, and the bar ends at about 54.
		for _, area in { { 1096, 602 }, { 1920, 1022 }, { 844, 332 }, { 390, 786 } } do
			local scale, bottom = Rules.placeBoard(area[1], area[2], 620, 396, 58)
			local top = area[2] - bottom - 396 * scale
			assert(top >= 58 - 1e-6, `{area[1]}x{area[2]}: top {top}`)
			assert(bottom >= 8 - 1e-6 and 620 * scale <= area[1] - 16 + 1e-6)
		end
	end

	local rotation = { sets = { { "A", "B", "C" }, { "D", "B", "E" } }, every = 300, warning = 30 }
	local names = { "A", "B", "C", "D", "E" }

	local function set(elapsed: number): string
		return table.concat(Rules.turn(rotation, elapsed, 900).open, "")
	end

	cases["open points change set every interval, the first set first"] = function()
		assert(set(0) == "ABC" and set(299.9) == "ABC")
		assert(set(300) == "DBE" and set(599.9) == "DBE")
		assert(set(600) == "ABC" and set(900) == "ABC", "the last tick keeps its set")
		assert(set(299.99999999) == "DBE", "a float just short of the change counts")
	end

	cases["the next set is announced in the warning time, and not at the match's end"] = function()
		assert(Rules.turn(rotation, 269.9, 900).upcoming == nil)
		local soon = Rules.turn(rotation, 270, 900)
		assert(table.concat(soon.upcoming, "") == "DBE" and soon.nextAt == 300)
		assert(Rules.turn(rotation, 300, 900).upcoming == nil)
		assert(table.concat(Rules.turn(rotation, 580, 900).upcoming, "") == "ABC")
		assert(Rules.turn(rotation, 880, 900).upcoming == nil)
	end

	cases["a closing point loses owner and a capture in progress, B keeps both"] = function()
		local objectives =
			{ held("North"), Rules.newObjective(), held("South"), Rules.newObjective(), held("North") }
		objectives[2] = held("South")
		Rules.stepObjective(objectives[2], 1, 0, 3, capture)
		Rules.stepObjective(objectives[1], 0, 1, 3, capture)
		local b, progress = objectives[2], objectives[2].progress
		Rules.applyOpen(objectives, names, { "D", "B", "E" })
		assert(objectives[2] == b and b.owner == "South" and b.progress == progress)
		for _, index in { 1, 3 } do
			assert(objectives[index].owner == "" and objectives[index].progress == 0)
		end
		assert(objectives[5].owner == "North", "an open point is left alone")
	end

	cases["closed points give no score"] = function()
		local objectives = { held("North"), held("North"), held("North"), held("South"), held("South") }
		Rules.applyOpen(objectives, names, { "D", "B", "E" })
		local owners = {}
		for index, objective in objectives do
			owners[index] = objective.owner
		end
		local score = Rules.newScore()
		Rules.stepScore(score, owners, 2, { every = 2 })
		assert(score.north == 1 and score.south == 2)
	end

	return cases
end
