--!strict
return function(Closing: any): { [string]: () -> () }
	local cases: { [string]: () -> () } = {}
	local a, b = CFrame.new(1, 2, 3), CFrame.new(40, 2, 3)
	local away = CFrame.identity

	cases["a free pair closes at once"] = function()
		assert(Closing.mayClose({ a, b }, { away, away }, 0, 1))
		assert(Closing.mayClose({ a, b }, {}, 0, 1))
	end

	cases["it waits for a body in either opening"] = function()
		assert(not Closing.mayClose({ a, b }, { away, a }, 0, 1))
		assert(not Closing.mayClose({ a, b }, { b }, 0.5, 1))
	end

	cases["nobody can hold it open past the limit"] = function()
		assert(Closing.mayClose({ a, b }, { a, b }, 1, 1))
	end

	cases["a single portal has nobody travelling through it"] = function()
		assert(Closing.mayClose({ a }, { a }, 0, 1))
		assert(Closing.mayClose({}, {}, 0, 1))
	end

	return cases
end
