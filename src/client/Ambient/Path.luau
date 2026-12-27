--!strict
-- A flight lane as straight pieces and round corners. Plain numbers only, so tools/look can use it too.

type Piece = {
	from: number,
	long: number,
	x: number,
	z: number,
	dx: number,
	dz: number,
	-- Corners only: signed turn in radians over the piece.
	turn: number?,
}
export type Path = { pieces: { Piece }, length: number }

local Path = {}

function Path.new(points: { { number } }, corner: number): Path
	local path: Path = { pieces = {}, length = 0 }
	local function add(long: number, x: number, z: number, dx: number, dz: number, turn: number?)
		if long > 0 then
			table.insert(
				path.pieces,
				{ from = path.length, long = long, x = x, z = z, dx = dx, dz = dz, turn = turn }
			)
			path.length += long
		end
	end
	local x, z = points[1][1], points[1][2]
	for index = 2, #points do
		local tx, tz = points[index][1] - x, points[index][2] - z
		local long = math.sqrt(tx * tx + tz * tz)
		local dx, dz = tx / long, tz / long
		local after = points[index + 1]
		if not after or corner <= 0 then
			add(long, x, z, dx, dz)
			x, z = points[index][1], points[index][2]
			continue
		end
		local ax, az = after[1] - points[index][1], after[2] - points[index][2]
		local size = math.sqrt(ax * ax + az * az)
		ax, az = ax / size, az / size
		local angle = math.atan2(dx * az - dz * ax, dx * ax + dz * az)
		local cut = corner * math.tan(math.abs(angle) / 2)
		add(long - cut, x, z, dx, dz)
		add(corner * math.abs(angle), points[index][1] - dx * cut, points[index][2] - dz * cut, dx, dz, angle)
		x, z = points[index][1] + ax * cut, points[index][2] + az * cut
	end
	return path
end

-- Place and direction at a distance along the lane: x, z, dx, dz.
function Path.at(path: Path, distance: number): (number, number, number, number)
	local s = distance % path.length
	for _, piece in path.pieces do
		local t = s - piece.from
		if t > piece.long then
			continue
		end
		local turn = piece.turn
		if not turn then
			return piece.x + piece.dx * t, piece.z + piece.dz * t, piece.dx, piece.dz
		end
		local radius = piece.long / turn
		local angle = t / radius
		local c, w = math.cos(angle), math.sin(angle)
		local dx, dz = piece.dx, piece.dz
		return piece.x + dx * radius * w - dz * radius * (1 - c),
			piece.z + dz * radius * w + dx * radius * (1 - c),
			dx * c - dz * w,
			dz * c + dx * w
	end
	local last = path.pieces[#path.pieces]
	return last.x + last.dx * last.long, last.z + last.dz * last.long, last.dx, last.dz
end

-- Uneven places for `count` vehicles, never inside a corner. The same seed always gives the same places.
function Path.spread(path: Path, count: number, seed: number): { number }
	local places = {}
	local state = (seed * 7919 + 104729) % 2147483647
	for index = 0, count - 1 do
		state = (state * 48271) % 2147483647
		local at = path.length * (index + 0.15 + 0.7 * state / 2147483647) / count
		for _, piece in path.pieces do
			if piece.turn and at >= piece.from and at <= piece.from + piece.long then
				at = piece.from + piece.long + 1
			end
		end
		table.insert(places, at)
	end
	return places
end

return Path
