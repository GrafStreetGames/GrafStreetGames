--!strict
-- The rubble a blast throws out of a wall: how many pieces, where they land, how they fly and which go when
-- there are too many. Pure: plain numbers, for the server, the client and the Lune tests.
--
-- A landing is planned in the opening's own two directions: `u` along the wall from the middle of the opening,
-- `v` through the wall, positive away from the blast.

export type Size = { number }
export type Rules = {
	share: number,
	minVolume: number,
	bigFrom: number,
	twoBigFrom: number,
	maxBig: number,
	maxSmall: number,
	bigSizes: { Size },
	smallSizes: { Size },
	solidVolume: number,
	awayShare: number,
	near: number,
	far: number,
	spread: number,
	margin: number,
	rise: number,
	hardSpeed: number,
	breakSpread: number,
	maxLying: number,
	maxPerPlace: number,
	place: number,
}
-- `random` returns 0 to 1.
export type Random = () -> number
export type Piece = { size: Size, big: boolean }
export type Spot = { u: number, v: number }
export type Flight = { seconds: number, up: number, speed: number }
export type Lying = { volume: number, born: number, x: number, y: number, z: number }

local Debris = {}

function Debris.volume(size: Size): number
	return size[1] * size[2] * size[3]
end

function Debris.solid(size: Size, rules: Rules): boolean
	return Debris.volume(size) >= rules.solidVolume
end

-- The pieces for `taken` cubic studs of wall: one or two big ones first, then small ones.
function Debris.pieces(taken: number, rules: Rules, random: Random): { Piece }
	local out: { Piece } = {}
	if taken < rules.minVolume then
		return out
	end
	local left = taken * rules.share
	local function pick(sizes: { Size }): Size
		return sizes[math.min(math.floor(random() * #sizes) + 1, #sizes)]
	end
	-- How many vary from blast to blast, or every hole would leave the same litter.
	local bigs = if taken >= rules.twoBigFrom then 2 elseif taken >= rules.bigFrom then 1 else 0
	local smalls = 1 + math.floor(random() * rules.maxSmall)
	local big = 0
	while big < math.min(bigs, rules.maxBig) and left > 6 do
		local size = pick(rules.bigSizes)
		table.insert(out, { size = size, big = true })
		left -= Debris.volume(size)
		big += 1
	end
	local small = 0
	while small < math.min(smalls, rules.maxSmall) do
		local size = pick(rules.smallSizes)
		table.insert(out, { size = size, big = false })
		left -= Debris.volume(size)
		small += 1
	end
	return out
end

-- The two halves of a big piece, cut across its longest side on the half-stud grid.
function Debris.halves(size: Size): { Size }
	local axis = 1
	for i = 2, 3 do
		if size[i] > size[axis] then
			axis = i
		end
	end
	local first = math.round(size[axis]) / 2
	local a, b = table.clone(size), table.clone(size)
	a[axis], b[axis] = first, size[axis] - first
	return { a, b }
end

-- Half the widest reach of a piece on the ground, however it is turned.
function Debris.reach(size: Size): number
	return math.sqrt(size[1] * size[1] + size[3] * size[3]) / 2
end

-- Whether a piece lying at `spot` would stand in the way through an opening `halfWidth` wide each side.
function Debris.blocks(spot: Spot, reach: number, halfWidth: number, depth: number): boolean
	return math.abs(spot.u) < halfWidth + reach and math.abs(spot.v) < depth + reach
end

-- Where a thrown piece lands. A solid one always lands beside the opening.
function Debris.spot(size: Size, halfWidth: number, rules: Rules, random: Random): Spot
	local reach = Debris.reach(size)
	local v = rules.near + random() * (rules.far - rules.near)
	if random() >= rules.awayShare then
		v = -v
	end
	local side = if random() < 0.5 then -1 else 1
	local u
	if Debris.solid(size, rules) then
		u = side * (halfWidth + reach + rules.margin + random() * rules.spread)
	else
		-- Out of the middle of the way, so that the opening reads as open.
		u = side * (halfWidth / 2 + random() * (halfWidth / 2 + rules.spread))
	end
	return { u = u, v = v }
end

-- A throw that climbs `rise` over the higher end: how long it takes, how fast it starts upwards, and how fast
-- it is falling when it lands.
function Debris.flight(from: number, to: number, rise: number, gravity: number): Flight
	local top = math.max(from, to) + rise
	local up, down = math.sqrt(2 * (top - from) / gravity), math.sqrt(2 * (top - to) / gravity)
	return { seconds = up + down, up = gravity * up, speed = gravity * down }
end

-- Height `t` seconds into it.
function Debris.height(from: number, flight: Flight, gravity: number, t: number): number
	return from + flight.up * t - gravity * t * t / 2
end

-- Which lying pieces must go: first what is too much in one place, then what is too much altogether. Small ones
-- go before big ones, old ones before new ones. Returns their indices.
function Debris.evict(list: { Lying }, rules: Rules): { number }
	local order: { number } = {}
	for i = 1, #list do
		order[i] = i
	end
	-- Newest and biggest first: they are the ones kept.
	table.sort(order, function(a: number, b: number)
		local p, q = list[a], list[b]
		local bigP, bigQ = p.volume >= rules.solidVolume, q.volume >= rules.solidVolume
		if bigP ~= bigQ then
			return bigP
		end
		if p.born ~= q.born then
			return p.born > q.born
		end
		return a > b
	end)
	local kept: { Lying }, out: { number } = {}, {}
	for _, index in order do
		local one = list[index]
		local around = 0
		for _, other in kept do
			local x, y, z = other.x - one.x, other.y - one.y, other.z - one.z
			if x * x + y * y + z * z <= rules.place * rules.place then
				around += 1
			end
		end
		if around >= rules.maxPerPlace or #kept >= rules.maxLying then
			table.insert(out, index)
		else
			table.insert(kept, one)
		end
	end
	return out
end

return Debris
