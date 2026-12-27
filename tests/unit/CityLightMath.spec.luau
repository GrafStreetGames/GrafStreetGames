--!strict
return function(Math: any): { [string]: () -> () }
	local cases: { [string]: () -> () } = {}
	local rule = { on = 90, off = 110, closer = 12, switches = 2 }
	local function lamp(distance: number, lit: boolean?)
		return { rank = distance, distance = distance, lit = lit == true }
	end

	cases["the lower level is under, the deck is day, the stairs are between"] = function()
		assert(Math.smoothstep(5.5, 16, 31) == 0)
		assert(Math.smoothstep(33, 16, 31) == 1)
		assert(math.abs(Math.smoothstep(23.5, 16, 31) - 0.5) < 1e-6)
	end

	cases["the blend eases, and jumps after a portal"] = function()
		local eased = Math.ease(0, 1, 0.35, 0.35, 1, 25)
		assert(eased > 0.6 and eased < 0.65, tostring(eased))
		assert(Math.ease(0, 1, 0.016, 0.35, 200, 25) == 1)
	end

	cases["the nearest lamps get shadows, two at a time"] = function()
		local on, off = Math.shadows({ lamp(50), lamp(20), lamp(30), lamp(95) }, 4, rule)
		assert(#off == 0 and #on == 2 and on[1] == 2 and on[2] == 3)
	end

	cases["no lamp beyond the reach, and a lit one stays until farther out"] = function()
		local on, off = Math.shadows({ lamp(100, true), lamp(100), lamp(111, true) }, 4, rule)
		assert(#on == 0 and #off == 1 and off[1] == 3)
	end

	cases["a new lamp must be clearly closer to take a place"] = function()
		local on, off = Math.shadows({ lamp(50, true), lamp(40) }, 1, rule)
		assert(#on == 0 and #off == 0)
		on, off = Math.shadows({ lamp(50, true), lamp(30) }, 1, rule)
		assert(on[1] == 2 and off[1] == 1)
	end

	cases["a budget of nothing switches them off, two at a time"] = function()
		local on, off = Math.shadows({ lamp(10, true), lamp(20, true), lamp(30, true) }, 0, rule)
		assert(#on == 0 and #off == 2 and off[1] == 3 and off[2] == 2)
	end

	cases["the saved quality gives a tier, Automatic the highest"] = function()
		assert(Math.tier(0) == 3 and Math.tier(1) == 1 and Math.tier(3) == 1)
		assert(Math.tier(4) == 2 and Math.tier(6) == 2 and Math.tier(7) == 3 and Math.tier(10) == 3)
	end

	return cases
end
