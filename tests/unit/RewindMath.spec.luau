return function(RewindMath)
	local config = { MaxSeconds = 0.3, PingFloor = 0.08, PingCeiling = 0.22, Fallback = 0.14 }

	local function near(actual, expected)
		assert(math.abs(actual - expected) < 1e-5, `got {actual}, wanted {expected}`)
	end
	local function delay(view, ping)
		return RewindMath.delay(view, 100, ping or 0.05, config)
	end
	-- A body of one 2 x 2 x 2 box that moves along X at 20 studs a second, recorded at 60 Hz.
	local function walker(steps, size)
		local history = RewindMath.history(size or 24)
		for step = 0, steps do
			local at = Vector3.new(step / 3, 0, 0)
			local pose = RewindMath.push(history, step / 60, at, 0, 8)
			pose.frames[1] = CFrame.new(at)
		end
		return history
	end
	local half = { Vector3.new(1, 1, 1) }
	local down = Vector3.new(0, 0, 10)
	local function shot(history, x, at)
		return RewindMath.cast(RewindMath.body(history, at), half, 5, Vector3.new(x, 0, -5), down)
	end

	return {
		["a view inside the window is believed"] = function()
			near(delay(99.82), 0.18)
		end,
		["a view from the future or just now gets the floor"] = function()
			near(delay(100), 0.13)
			near(delay(105), 0.13)
			near(delay(1e12), 0.13)
		end,
		["an old view gets the ceiling"] = function()
			near(delay(50), 0.27)
		end,
		["a missing or invalid view gets the fallback"] = function()
			for _, view in { 0 / 0, math.huge, -math.huge, -5, 0, "99", true } do
				near(delay(view), 0.19)
			end
			near(delay(nil), 0.19)
		end,
		["the cap holds whatever the ping claims"] = function()
			near(delay(50, 5), 0.3)
			near(delay(nil, 5), 0.3)
			near(delay(100, math.huge), 0.08)
			near(delay(100, 0 / 0), 0.08)
			near(delay(100, -1), 0.08)
		end,
		["a pose between two steps is interpolated"] = function()
			local older, newer, mix = RewindMath.sample(walker(10), 4.25 / 60)
			near(older.time, 4 / 60)
			near(newer.time, 5 / 60)
			near(mix, 0.25)
		end,
		["outside the history it is the nearest end, also after wrapping"] = function()
			local history = walker(100)
			local older, newer = RewindMath.sample(history, 9)
			assert(older == newer)
			near(older.time, 100 / 60)
			older = RewindMath.sample(history, 0)
			near(older.time, 77 / 60)
			assert(RewindMath.sample(RewindMath.history(24), 1) == nil)
		end,
		["a ray meets the body where it was, not where it is"] = function()
			local history = walker(24)
			local past, index = shot(history, 2, 6 / 60)
			near(past, 0.4)
			assert(index == 1)
			assert(shot(history, 8, 6 / 60) == nil)
			assert(shot(history, 8, 24 / 60) ~= nil)
		end,
		["a new key or a jump forgets the old places"] = function()
			for _, change in { { key = 1, at = 4 }, { key = 0, at = 60 } } do
				local history = walker(10)
				local at = Vector3.new(change.at, 0, 0)
				RewindMath.push(history, 11 / 60, at, change.key, 8).frames[1] = CFrame.new(at)
				local older, newer = RewindMath.sample(history, 0)
				assert(older == newer)
				near(older.center.X, change.at)
			end
		end,
		["the box test knows entering, missing, inside and short"] = function()
			local unit = Vector3.new(1, 1, 1)
			near(RewindMath.box(unit, Vector3.new(0, 0, -5), down), 0.4)
			near(RewindMath.box(unit, Vector3.zero, down), 0)
			assert(RewindMath.box(unit, Vector3.new(2, 0, -5), down) == nil)
			assert(RewindMath.box(unit, Vector3.new(0, 0, -5), Vector3.new(0, 0, 3)) == nil)
			assert(RewindMath.box(unit, Vector3.new(0, 0, 5), down) == nil)
		end,
		["a turned box is tested in its own space"] = function()
			local history = RewindMath.history(4)
			local pose = RewindMath.push(history, 1, Vector3.zero, 0, 8)
			pose.frames[1] = CFrame.Angles(0, math.rad(90), 0)
			local wide = { Vector3.new(0.2, 1, 3) }
			assert(RewindMath.cast(RewindMath.body(history, 1), wide, 5, Vector3.new(2, 0, -5), down) ~= nil)
		end,
		["a point inside is found with no length"] = function()
			local past = RewindMath.body(walker(24), 6 / 60)
			assert(RewindMath.cast(past, half, 5, Vector3.new(2, 0, 0), Vector3.zero) == 0)
			assert(RewindMath.cast(past, half, 5, Vector3.new(8, 0, 0), Vector3.zero) == nil)
		end,
	}
end
