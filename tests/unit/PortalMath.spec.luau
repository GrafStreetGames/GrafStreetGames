--!strict
-- Runs in Lune (`lune run test`) and in Studio. Returns the cases; each errors when it fails.
return function(PortalMath: any): { [string]: () -> () }
	local SIZE = Vector2.new(6.5, 9) -- not square, so mixing up the axes fails

	local function near(actual: Vector3, expected: Vector3, message: string)
		assert((actual - expected).Magnitude < 1e-2, `{message}: expected {expected}, got {actual}`)
	end

	-- Two portals linked to each other, each at a position and facing a direction.
	local function pair(a: Vector3, aFacing: Vector3, b: Vector3, bFacing: Vector3): (any, any)
		local first: any = { cframe = CFrame.lookAt(a, a + aFacing), size = SIZE }
		local second: any = { cframe = CFrame.lookAt(b, b + bFacing), size = SIZE }
		first.exit, second.exit = second, first
		return first, second
	end

	local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
	local FACINGS = {
		{ "opposite walls", X, -X },
		{ "the same wall", X, X },
		{ "perpendicular walls", X, Z },
		{ "a tilted wall", X, (Z + Y * 0.2).Unit },
	}

	local function noWalls()
		return nil
	end

	local cases: { [string]: () -> () } = {}

	for _, facing in FACINGS do
		local name, aFacing, bFacing = facing[1] :: string, facing[2] :: Vector3, facing[3] :: Vector3

		cases[`{name}: walking straight in comes straight out`] = function()
			local a, b = pair(Vector3.new(10, 5, 3), aFacing, Vector3.new(-40, 20, 9), bFacing)
			local through = PortalMath.transform(a.cframe, b.cframe)
			near(through * a.cframe.Position, b.cframe.Position, "centre maps to centre")
			near(through:VectorToWorldSpace(-aFacing), bFacing, "inward becomes outward")
			near(through:VectorToWorldSpace(a.cframe.UpVector), b.cframe.UpVector, "up stays up")
		end

		cases[`{name}: speed is kept`] = function()
			local a, b = pair(Vector3.zero, aFacing, Vector3.new(50, 0, 0), bFacing)
			local velocity = Vector3.new(-120, 33, 41)
			local out = PortalMath.transform(a.cframe, b.cframe):VectorToWorldSpace(velocity)
			assert(math.abs(out.Magnitude - velocity.Magnitude) < 1e-2, "speed changed")
		end

		cases[`{name}: there and back is where you started`] = function()
			local a, b = pair(Vector3.new(1, 2, 3), aFacing, Vector3.new(-7, 8, 9), bFacing)
			local point = Vector3.new(4, 5, 6)
			local there = PortalMath.transform(a.cframe, b.cframe) * point
			near(PortalMath.transform(b.cframe, a.cframe) * there, point, "round trip")
		end
	end

	cases["your left stays on your left"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(100, 0, 0), X)
		-- Heading into A means looking along -X. The traveller's left is then +Z; coming out along +X it is -Z.
		near(PortalMath.transform(a.cframe, b.cframe) * Vector3.new(0, 0, 2), Vector3.new(100, 0, -2), "left")
	end

	cases["crossing only counts from the front and inside the opening"] = function()
		local a = pair(Vector3.zero, X, Vector3.new(100, 0, 0), X)
		assert(PortalMath.crossing(a, Vector3.new(4, 0, 0), Vector3.new(-8, 0, 0)) == 0.5, "front")
		assert(PortalMath.crossing(a, Vector3.new(-4, 0, 0), Vector3.new(8, 0, 0)) == nil, "from behind")
		assert(PortalMath.crossing(a, Vector3.new(4, 0, 0), Vector3.new(-3, 0, 0)) == nil, "too short")
		assert(PortalMath.crossing(a, Vector3.new(4, 0, 0), Vector3.new(0, 3, 0)) == nil, "parallel")
		assert(PortalMath.crossing(a, Vector3.new(4, 0, 3.2), Vector3.new(-8, 0, 0)) ~= nil, "just inside")
		assert(PortalMath.crossing(a, Vector3.new(4, 0, 3.3), Vector3.new(-8, 0, 0)) == nil, "beside it")
		assert(
			PortalMath.crossing(a, Vector3.new(4, 4.45, 0), Vector3.new(-8, 0, 0)) ~= nil,
			"just under the top"
		)
		assert(PortalMath.crossing(a, Vector3.new(4, 4.55, 0), Vector3.new(-8, 0, 0)) == nil, "above it")
		-- The oval meets the diagonal of its box at 0.707 of the half width and half height: 2.30 and 3.18.
		assert(
			PortalMath.crossing(a, Vector3.new(4, 3.15, -2.27), Vector3.new(-8, 0, 0)) ~= nil,
			"in the curve"
		)
		assert(
			PortalMath.crossing(a, Vector3.new(4, 3.21, -2.33), Vector3.new(-8, 0, 0)) == nil,
			"past the curve"
		)
	end

	cases["signed distance is positive in front"] = function()
		local a = pair(Vector3.zero, X, Vector3.new(100, 0, 0), X)
		assert(math.abs(PortalMath.signedDistance(a, Vector3.new(3, 9, 9)) - 3) < 1e-4)
		assert(math.abs(PortalMath.signedDistance(a, Vector3.new(-2, 0, 0)) + 2) < 1e-4)
	end

	cases["a shot keeps going out of the other portal"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(100, 0, 0), Z)
		local result = PortalMath.cast({ a, b }, Vector3.new(10, 0, 0), Vector3.new(-30, 0, 0), noWalls, 4)
		near(result.position, Vector3.new(100, 0, 20), "end point")
		near(result.direction, Z, "direction")
		assert(#result.segments == 2, "two segments")
		assert(math.abs(result.distance - 30) < 1e-2, "range is not extended by the jump")
	end

	cases["the wall a portal is on doesn't block it, but one in front does"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(100, 0, 0), Z)
		local function wallAt(distance: number)
			local calls = 0
			return function(): any
				calls += 1
				return if calls == 1 then { Distance = distance } else nil
			end
		end
		local start, shot = Vector3.new(10, 0, 0), Vector3.new(-30, 0, 0)
		assert(PortalMath.cast({ a, b }, start, shot, wallAt(10), 4).hit == nil, "same surface")
		local blocked = PortalMath.cast({ a, b }, start, shot, wallAt(6), 4)
		assert(blocked.hit ~= nil and #blocked.segments == 1, "blocked in front")
		near(blocked.position, Vector3.new(4, 0, 0), "stops at the blocker")
	end

	cases["a grazing shot still gets in when the wall sticks out a little"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(100, 0, 0), Z)
		local angle = math.rad(80)
		local shot = Vector3.new(-math.cos(angle), 0, math.sin(angle)) * 40
		local calls = 0
		local function wall(): any -- 0.02 studs proud of the portal
			calls += 1
			return if calls == 1 then { Distance = (2 - 0.02) / math.cos(angle) } else nil
		end
		local start = Vector3.new(2, 0, -2 * math.tan(angle))
		assert(#PortalMath.cast({ a, b }, start, shot, wall, 4).segments == 2, "blocked by its own wall")
	end

	cases["an unlinked portal is just wall"] = function()
		local a = pair(Vector3.zero, X, Vector3.new(100, 0, 0), Z)
		a.exit = nil
		local result = PortalMath.cast({ a }, Vector3.new(10, 0, 0), Vector3.new(-30, 0, 0), noWalls, 4)
		near(result.position, Vector3.new(-20, 0, 0), "unchanged path")
	end

	cases["facing portals stop at the hop limit"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(10, 0, 0), -X)
		local result = PortalMath.cast({ a, b }, Vector3.new(5, 0, 0), Vector3.new(-1000, 0, 0), noWalls, 3)
		assert(#result.segments == 4, `expected 4 segments, got {#result.segments}`)
	end

	cases["a zero-length cast goes nowhere"] = function()
		local result = PortalMath.cast({}, Vector3.new(1, 2, 3), Vector3.zero, noWalls, 4)
		near(result.position, Vector3.new(1, 2, 3), "stays put")
		assert(result.hit == nil and result.distance == 0)
	end

	cases["every portal passed is listed, with the distance flown so far"] = function()
		-- Two facing walls 40 apart: a ray goes round and round.
		local a, b = pair(Vector3.zero, X, Vector3.new(40, 0, 0), -X)
		local result = PortalMath.cast({ a, b }, Vector3.new(10, 0, 0), Vector3.new(-200, 0, 0), noWalls, 4)
		assert(#result.crossings == 4, `{#result.crossings} crossings`)
		for index, distance in { 10, 50, 90, 130 } do
			local crossing = result.crossings[index]
			assert(math.abs(crossing.distance - distance) < 1e-2, `crossing {index} at {crossing.distance}`)
			assert(crossing.entry.exit == crossing.exit, "not a pair")
		end
		local straight = PortalMath.cast({ a, b }, Vector3.new(10, 50, 0), Vector3.new(-20, 0, 0), noWalls, 4)
		assert(#straight.crossings == 0, "crossed nothing")
	end

	cases["portals out of reach change nothing"] = function()
		local a, b = pair(Vector3.zero, X, Vector3.new(100, 0, 0), X)
		local portals = { a, b }
		for index = 1, 30 do
			local c, d = pair(Vector3.new(0, 0, 100 * index), X, Vector3.new(500, 0, 100 * index), X)
			table.insert(portals, c)
			table.insert(portals, d)
		end
		local result = PortalMath.cast(portals, Vector3.new(10, 0, 0), Vector3.new(-30, 0, 0), noWalls, 4)
		assert(#result.crossings == 1, "one hop")
		near(result.position, Vector3.new(120, 0, 0), "end point")
		-- The very top of the oval, grazed from the side, is still found.
		local edge = PortalMath.cast(portals, Vector3.new(4, 4.45, 0), Vector3.new(-8, 0, 0), noWalls, 4)
		assert(#edge.crossings == 1, "the edge of the opening")
	end

	return cases
end
