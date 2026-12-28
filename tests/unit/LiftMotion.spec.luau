return function(LiftMotion)
	local rule = { speed = 60, accel = 30, doorTime = 0.6, patience = 20 }
	local stops = { 1, 28, 342, 356.4 }

	-- Rides one trip in steps of `dt` and returns the sum of the steps, the fastest one and the last pose.
	local function ride(from, to, dt)
		local state = { from = from, to = to, leaveAt = 1 }
		local last = LiftMotion.pose(stops, state, 0, rule)
		local sum, fastest, now = 0, 0, 0
		while now < LiftMotion.arrival(stops, state, rule) + 1 do
			now += dt
			local pose = LiftMotion.pose(stops, state, now, rule)
			local step = pose.y - last.y
			sum += step
			fastest = math.max(fastest, math.abs(step) / dt)
			assert(pose.stop ~= nil or pose.open == 0, "a door is open away from a stop")
			last = pose
		end
		return sum, fastest, last
	end

	-- A stand-in for a Vector3: Lune has none, and only x and z are read.
	local function at(x, z)
		return { X = x, Z = z }
	end

	return {
		["a body in the car keeps it from leaving, one beside it does not"] = function()
			assert(LiftMotion.aboard(at(0, 0), 0, 5, 9))
			assert(LiftMotion.aboard(at(4.9, -4.9), 3, 5, 9))
			assert(not LiftMotion.aboard(at(5.5, 0), 0, 5, 9))
			assert(not LiftMotion.aboard(at(0, 0), 20, 5, 9))
			assert(not LiftMotion.aboard(at(0, 0), -20, 5, 9))
		end,
		["a body in the shaft outside the car is put on its floor"] = function()
			assert(math.abs(LiftMotion.rescue(at(0, 0), -5, 5, 9, 300) + -5 - 0.05) < 1e-6)
			assert(math.abs(LiftMotion.rescue(at(0, 0), 40, 5, 9, 300) + 40 - 0.05) < 1e-6)
			assert(LiftMotion.rescue(at(0, 0), 2, 5, 9, 300) == nil)
			assert(LiftMotion.rescue(at(8, 0), -5, 5, 9, 300) == nil)
			assert(LiftMotion.rescue(at(0, 0), 301, 5, 9, 300) == nil)
		end,
		["every trip is continuous, no faster than allowed and ends on its stop"] = function()
			for _, dt in { 1 / 30, 1 / 60, 1 / 120 } do
				for from = 1, #stops do
					for to = 1, #stops do
						if from == to then
							continue
						end
						local sum, fastest, last = ride(from, to, dt)
						assert(last.y == stops[to], `ended at {last.y}`)
						assert(math.abs(sum - (stops[to] - stops[from])) < 0.01, "carry does not add up")
						assert(fastest <= rule.speed + 0.01, `went {fastest}`)
					end
				end
			end
		end,
		["the roof is within 14 seconds of the street"] = function()
			assert(LiftMotion.travelTime(stops[4] - stops[2], rule) + 1.5 + 1.4 < 11)
		end,
		["down goes home, and from there to the lowest stop"] = function()
			assert(LiftMotion.down(4, 2) == 2 and LiftMotion.down(3, 2) == 2)
			assert(LiftMotion.down(2, 2) == 1 and LiftMotion.down(1, 2) == 1)
			assert(LiftMotion.down(3, 1) == 1 and LiftMotion.down(2, 1) == 1)
		end,
		["up passes the stops between home and the top that lie ahead"] = function()
			-- The towers: the gallery, from under the hall and from the street, not from the gallery or above.
			for at, expected in { "3", "3", "", "" } do
				assert(table.concat(LiftMotion.passes(at, 2, 4), ",") == expected, `from {at}`)
			end
			assert(table.concat(LiftMotion.passes(1, 1, 4), ",") == "2,3")
			assert(#LiftMotion.passes(1, 1, 2) == 0)
		end,
		["a call that has waited too long goes first"] = function()
			assert(LiftMotion.choose(3, 1, { [4] = 30, [1] = 0 }, 31, rule) == 1)
			assert(LiftMotion.choose(3, 1, { [4] = 30, [1] = 29 }, 31, rule) == 4)
			assert(LiftMotion.choose(3, 1, {}, 31, rule) == nil)
		end,
		["a street caller who just missed a car to the roof has it back within 20 seconds"] = function()
			-- The worst of it: the car was already bound for the gallery, stands the short times, then goes to the roof
			-- and comes back. Each leg is announced 0.7 s ahead.
			local function leg(a, b)
				return 0.7 + LiftMotion.travelTime(stops[b] - stops[a], rule)
			end
			local wait = leg(2, 3) + 0.6 + leg(3, 4) + 1 + leg(4, 2)
			assert(wait <= 20, `waited {wait}`)
		end,
		["no caller waits longer than 75 seconds, even with every button pressed"] = function()
			local random = 1
			local function roll(n)
				random = (random * 1103515245 + 12345) % 2147483648
				return math.floor(random / 65536) % n
			end
			local worst = 0
			for _ = 1, 400 do
				local calls, at, way, free, now = {}, 2, 1, 0, 0
				while now < 200 do
					now += 0.5
					if roll(5) == 0 then
						local stop = 1 + roll(4)
						if stop ~= at then
							calls[stop] = calls[stop] or now
						end
					end
					if now >= free then
						local nextStop = LiftMotion.choose(at, way, calls, now, rule)
						if nextStop then
							way = if nextStop > at then 1 else -1
							free = now + 0.7 + LiftMotion.travelTime(stops[nextStop] - stops[at], rule)
							if calls[nextStop] then
								worst = math.max(worst, free - calls[nextStop])
								calls[nextStop] = nil
							end
							at = nextStop
							free += 3
						end
					end
				end
			end
			assert(worst <= 75, `someone waited {worst}`)
		end,
	}
end
