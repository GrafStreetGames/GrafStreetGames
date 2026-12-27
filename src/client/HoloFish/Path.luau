--!strict
--!native
--!optimize 2
-- The fish's way: a closed cubic spline through the points of Config/HoloFish (centripetal knots), baked into equal
-- steps of arc length, with the time, speed, tuck and curvature at every step. Pure, so that Lune can test it.

export type Path = {
	length: number,
	step: number,
	scale: number, -- the speeds of the config were multiplied by this to fit the period
	places: { Vector3 },
	times: { number },
	speeds: { number },
	tucks: { number },
	turns: { number }, -- signed curvature, plus towards the fish's right
}

local Path = {}

-- Second derivatives of a periodic cubic spline, by Gaussian elimination: the system is small.
local function curves(h: { number }, y: { number }): { number }
	local n = #h
	local rows: { { number } } = {}
	for i = 1, n do
		local p, q = (i - 2) % n + 1, i % n + 1
		local row = table.create(n + 1, 0)
		row[p] += h[p]
		row[i] += 2 * (h[p] + h[i])
		row[q] += h[i]
		row[n + 1] = 6 * ((y[q] - y[i]) / h[i] - (y[i] - y[p]) / h[p])
		rows[i] = row
	end
	for i = 1, n do
		for j = i + 1, n do
			local factor = rows[j][i] / rows[i][i]
			if factor ~= 0 then
				for c = i, n + 1 do
					rows[j][c] -= factor * rows[i][c]
				end
			end
		end
	end
	local out = table.create(n, 0)
	for i = n, 1, -1 do
		local sum = rows[i][n + 1]
		for c = i + 1, n do
			sum -= rows[i][c] * out[c]
		end
		out[i] = sum / rows[i][i]
	end
	return out
end

function Path.new(config: any): Path
	local points = config.points
	local n = #points
	local knots, h = { 0 }, {}
	for i = 1, n do
		local a, b = points[i], points[i % n + 1]
		local far = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
		h[i] = math.sqrt(far)
		knots[i + 1] = knots[i] + h[i]
	end
	local y, m = {}, {}
	for axis = 1, 3 do
		y[axis] = {}
		for i = 1, n do
			y[axis][i] = points[i][axis]
		end
		m[axis] = curves(h, y[axis])
	end
	local function evaluate(i: number, u: number): Vector3
		local q = i % n + 1
		local a, c, long = knots[i + 1] - u, u - knots[i], h[i]
		local out = { 0, 0, 0 }
		for axis = 1, 3 do
			local mi, mq = m[axis][i], m[axis][q]
			out[axis] = (mi * a ^ 3 + mq * c ^ 3) / (6 * long)
				+ (y[axis][i] / long - mi * long / 6) * a
				+ (y[axis][q] / long - mq * long / 6) * c
		end
		return Vector3.new(out[1], out[2], out[3])
	end

	-- A fine pass for the arc length.
	local FINE = 200 -- steps between two points
	local fine, lengths, marks = { evaluate(1, 0) }, { 0 }, { 0 }
	for i = 1, n do
		for k = 1, FINE do
			local at = evaluate(i, knots[i] + h[i] * k / FINE)
			table.insert(lengths, lengths[#lengths] + (at - fine[#fine]).Magnitude)
			table.insert(fine, at)
		end
		marks[i + 1] = lengths[#lengths]
	end

	local count = config.samples
	local length = lengths[#lengths]
	local path: Path = {
		length = length,
		step = length / count,
		scale = 1,
		places = table.create(count + 1) :: { Vector3 },
		times = table.create(count + 1) :: { number },
		speeds = table.create(count + 1) :: { number },
		tucks = table.create(count + 1) :: { number },
		turns = table.create(count + 1) :: { number },
	}
	local at, knot = 1, 1
	for k = 0, count do
		local s = k * path.step
		while at < #lengths - 1 and lengths[at + 1] < s do
			at += 1
		end
		while knot < n and marks[knot + 1] < s do
			knot += 1
		end
		local f = (s - lengths[at]) / math.max(1e-9, lengths[at + 1] - lengths[at])
		path.places[k + 1] = fine[at]:Lerp(fine[at + 1], math.clamp(f, 0, 1))
		local g = math.clamp((s - marks[knot]) / (marks[knot + 1] - marks[knot]), 0, 1)
		g = g * g * (3 - 2 * g)
		local a, b = points[knot], points[knot % n + 1]
		path.speeds[k + 1] = a[4] + (b[4] - a[4]) * g
		path.tucks[k + 1] = a[5] + (b[5] - a[5]) * g
	end
	path.times[1] = 0
	for k = 2, count + 1 do
		path.times[k] = path.times[k - 1] + path.step * 2 / (path.speeds[k] + path.speeds[k - 1])
	end
	path.scale = path.times[count + 1] / config.period
	for k = 1, count + 1 do
		path.times[k] /= path.scale
		path.speeds[k] *= path.scale
	end

	-- Curvature seen from the fish, smoothed so that it rolls into its turns.
	local raw = table.create(count, 0)
	for k = 0, count - 1 do
		local before = path.places[(k - 1) % count + 1]
		local here = path.places[k + 1]
		local after = path.places[(k + 1) % count + 1]
		local t0, t1 = (here - before).Unit, (after - here).Unit
		local right = (after - before):Cross(Vector3.new(0, 1, 0))
		raw[k + 1] = if right.Magnitude > 1e-4 then (t1 - t0):Dot(right.Unit) / path.step else 0
	end
	local wide = config.bankSmooth
	for k = 0, count do
		local sum = 0
		for o = -wide, wide do
			sum += raw[(k + o) % count + 1]
		end
		path.turns[k + 1] = sum / (2 * wide + 1)
	end
	return path
end

local function between(path: Path, q: number): (number, number)
	local s = (q % path.length) / path.step
	local k = math.min(math.floor(s), #path.places - 2)
	return k + 1, s - k
end

function Path.at(path: Path, q: number): Vector3
	local k, f = between(path, q)
	return path.places[k]:Lerp(path.places[k + 1], f)
end

function Path.value(path: Path, list: { number }, q: number): number
	local k, f = between(path, q)
	return list[k] + (list[k + 1] - list[k]) * f
end

-- How far along the path the nose is at time `t` of the lap.
function Path.distance(path: Path, t: number): number
	local times = path.times
	local low, high = 1, #times
	while high - low > 1 do
		local mid = (low + high) // 2
		if times[mid] <= t then
			low = mid
		else
			high = mid
		end
	end
	local f = (t - times[low]) / math.max(1e-9, times[high] - times[low])
	return (low - 1 + math.clamp(f, 0, 1)) * path.step
end

return Path
