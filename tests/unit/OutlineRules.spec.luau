--!strict
return function(Rules: any): { [string]: () -> () }
	local cases: { [string]: () -> () } = {}

	local function at(key: string, distance: number, offCentre: number)
		return { key = key, distance = distance, offCentre = offCentre }
	end

	cases["the nearest and most central get the outlines"] = function()
		local chosen = Rules.pick(
			{ at("far", 120, 0), at("near", 20, 0), at("edge", 60, 1.5), at("mid", 60, 0) },
			{},
			2,
			1
		)
		assert(chosen.near and chosen.mid and not chosen.far and not chosen.edge)
	end

	cases["everyone gets one when there is room"] = function()
		local chosen = Rules.pick({ at("a", 10, 0), at("b", 500, 2) }, {}, 12, 0.8)
		assert(chosen.a and chosen.b)
	end

	cases["a slightly better one does not take over an outline"] = function()
		local people = { at("old", 62, 0), at("new", 60, 0) }
		assert(Rules.pick(people, { old = true }, 1, 0.8).old)
		assert(Rules.pick({ at("old", 100, 0), at("new", 60, 0) }, { old = true }, 1, 0.8).new)
	end

	cases["a cloud on the line of sight hides, one beside or behind does not"] = function()
		local from, to = Vector3.zero, Vector3.new(0, 0, -100)
		assert(Rules.crosses(from, to, Vector3.new(2, 0, -50), 5))
		assert(not Rules.crosses(from, to, Vector3.new(9, 0, -50), 5))
		assert(not Rules.crosses(from, to, Vector3.new(0, 0, -120), 5))
		assert(not Rules.crosses(from, to, Vector3.new(0, 0, 20), 5))
	end

	return cases
end
