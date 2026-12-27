--!strict
return function(Collapse: any): { [string]: () -> () }
	local cases: { [string]: () -> () } = {}

	cases["a piece falls, lands on the floor and stays"] = function()
		local start, velocity = Vector3.new(0, 10, 0), Vector3.new(4, 8, 0)
		local landing = Collapse.landing(10, 8, 70)
		for step = 0, 200 do
			local at = Collapse.at(start, velocity, 70, 0, step / 100)
			assert(at.Y >= -1e-6, `below the floor: {at.Y}`)
		end
		local first, left = Collapse.at(start, velocity, 70, 0, landing)
		local later = Collapse.at(start, velocity, 70, 0, landing + 5)
		assert(first == later and later.Y == 0 and left == 0)
		assert(math.abs(later.X - 4 * landing) < 1e-4)
	end

	cases["pieces fade only after the hold"] = function()
		assert(Collapse.faded(0, 1.2, 0.8) == 0)
		assert(Collapse.faded(1.2, 1.2, 0.8) == 0)
		assert(math.abs(Collapse.faded(1.6, 1.2, 0.8) - 0.5) < 1e-6)
		assert(Collapse.faded(9, 1.2, 0.8) == 1)
	end

	return cases
end
