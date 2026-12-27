--!strict
return function(Rules: any): { [string]: () -> () }
	local even = { North = 0, South = 0 }
	local cases: { [string]: () -> () } = {}

	cases["thirty joins end fifteen against fifteen, never more than one apart"] = function()
		local counts, last = { North = 0, South = 0 }, "South"
		for _ = 1, 30 do
			last = Rules.pickTeam(counts, even, last)
			counts[last] += 1
			assert(math.abs(counts.North - counts.South) <= 1)
		end
		assert(counts.North == 15 and counts.South == 15)
	end

	cases["a tie goes to the team with fewer points"] = function()
		assert(Rules.pickTeam(even, { North = 20, South = 3 }, "South") == "South")
	end

	cases["balance only from a difference of two"] = function()
		assert(Rules.needsMove({ North = 3, South = 2 }, 2) == nil)
		assert(Rules.needsMove({ North = 4, South = 2 }, 2) == "North")
		assert(Rules.needsMove({ North = 0, South = 2 }, 2) == "South")
	end

	cases["rejoining cannot stack a team"] = function()
		assert(Rules.canRejoin("North", { North = 3, South = 3 }, 2))
		assert(not Rules.canRejoin("North", { North = 4, South = 3 }, 2))
		assert(Rules.canRejoin("South", { North = 4, South = 3 }, 2))
	end

	cases["fifteen spawning at once get fifteen pads"] = function()
		local pads = {}
		for x = 1, 5 do
			for z = 1, 3 do
				table.insert(pads, Vector3.new(x * 20, 0, z * 12))
			end
		end
		local reserved, used = {}, 0
		for _ = 1, 15 do
			local pick = Rules.pickPad(pads, {}, {}, reserved, 6)
			assert(not reserved[pick], "the same pad twice")
			reserved[pick] = true
			used += 1
		end
		assert(used == 15)
		assert(Rules.pickPad(pads, {}, {}, reserved, 6) ~= nil, "a full base still spawns")
	end

	cases["the pad farthest from the enemy, not one with a body on it"] = function()
		local pads = { Vector3.new(0, 0, 0), Vector3.new(50, 0, 0), Vector3.new(100, 0, 0) }
		local enemy = { Vector3.new(-10, 0, 0) }
		assert(Rules.pickPad(pads, {}, enemy, {}, 6) == 3)
		assert(Rules.pickPad(pads, { Vector3.new(101, 0, 0) }, enemy, {}, 6) == 2)
	end

	cases["a reset moves someone who was not moved recently"] = function()
		assert(Rules.pickMover({ 90, -math.huge, -math.huge }, 100, 180) == 2)
		assert(Rules.pickMover({ 90, 50, 70 }, 100, 180) == 2, "everyone recent: the oldest move")
		assert(Rules.pickMover({ -100 }, 100, 180) == 1)
	end

	return cases
end
