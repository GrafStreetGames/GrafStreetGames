--!strict
-- The jagged way a blast opens a wall (Config/Destruction, `jagged`): a clear passage, a stepped outline round it
-- with stumps of different heights, and the wall beyond split into slabs, blocks and cubes. Pure: plain numbers on
-- the face of a wall, `u` along it and `y` up, on half studs. Run by the server only, which replicates the parts.
local Jagged = {}

export type Rect = { u0: number, u1: number, y0: number, y1: number }
-- A block of the wall beyond the hole, moved `shift` studs towards the blast (negative: pushed in) and darkened
-- to `shade` of the wall's colour.
export type Shard = { u0: number, u1: number, y0: number, y1: number, shift: number, shade: number }
export type Rules = {
	aim: number, -- a hit up to this high over the wall's foot opens a passage
	width: number, -- the passage, kept wholly clear
	height: number,
	lintel: { number }, -- how far the cut over the passage may reach above it
	lowStumps: { number }, -- heights of what stays standing beside the passage, low and high in turn
	highStumps: { number },
	sideColumns: { number }, -- fewest and most columns cut away on each side
	columnWidths: { number },
	notches: number,
	highRadius: number, -- a hit too high for a passage
	ring: number, -- how far past the hole the wall splits
	shardWidths: { number },
	shardHeights: { number },
	shifts: { number },
	shades: { number },
	moved: number, -- share of the blocks that are moved
	crack: {
		radius: number,
		widths: { number },
		heights: { number },
		shifts: { number },
		shades: { number },
		moved: number,
	},
}
export type Plan = { passage: Rect?, cuts: { Rect }, shards: { Shard } }

local function half(n: number): number
	return math.floor(n * 2 + 0.5) / 2
end

local function source(seed: number): () -> number
	local n = 0
	return function(): number
		n += 1
		local v = math.sin(seed * 12.9898 + n * 78.233) * 43758.5453
		return v - math.floor(v)
	end
end

local function pick(random: () -> number, list: { number }): number
	return list[math.min(math.floor(random() * #list) + 1, #list)]
end

-- `wall` is the whole stretch of wall hit, `(u, y)` where. `crack`: nothing is cut, the wall only splits.
function Jagged.plan(wall: Rect, u: number, y: number, seed: number, rules: Rules, crack: boolean?): Plan
	local random = source(seed)
	local cuts: { Rect } = {}
	local passage: Rect? = nil
	local function cut(u0: number, u1: number, y0: number, y1: number)
		u0, u1 = math.max(u0, wall.u0), math.min(u1, wall.u1)
		y0, y1 = math.max(y0, wall.y0), math.min(y1, wall.y1)
		if u1 - u0 >= 0.5 and y1 - y0 >= 0.5 then
			table.insert(cuts, { u0 = u0, u1 = u1, y0 = y0, y1 = y1 })
		end
	end
	local around: Rect
	-- Splits `area` into columns of blocks and moves a share of them.
	local shards: { Shard } = {}
	local function split(
		area: Rect,
		widths: { number },
		heights: { number },
		shifts: { number },
		shades: { number },
		moved: number,
		keep: ((number, number) -> boolean)?
	)
		local at = math.max(half(area.u0), wall.u0)
		local last = math.min(area.u1, wall.u1)
		while at < last - 0.5 do
			local wide = math.min(pick(random, widths), last - at)
			local low = math.max(half(area.y0), wall.y0)
			local high = math.min(area.y1, wall.y1)
			while low < high - 0.5 do
				local tall = math.min(pick(random, heights), high - low)
				if random() < moved and (not keep or keep(at + wide / 2, low + tall / 2)) then
					table.insert(shards, {
						u0 = at,
						u1 = at + wide,
						y0 = low,
						y1 = low + tall,
						shift = pick(random, shifts),
						shade = pick(random, shades),
					})
				end
				low += tall
			end
			at += wide
		end
	end
	if crack then
		local c = rules.crack
		local r = c.radius
		-- The hit may lie at the wall's foot: the patch sits a little up, where it is seen.
		local cy = math.max(y, wall.y0 + r)
		split(
			{ u0 = u - r, u1 = u + r, y0 = cy - r, y1 = cy + r },
			c.widths,
			c.heights,
			c.shifts,
			c.shades,
			c.moved,
			function(su: number, sy: number): boolean
				return (su - u) ^ 2 + (sy - cy) ^ 2 <= r * r
			end
		)
		return { passage = nil, cuts = cuts, shards = shards }
	end
	if y - wall.y0 <= rules.aim and wall.u1 - wall.u0 >= rules.width then
		local foot = wall.y0
		local from = half(math.clamp(u - rules.width / 2, wall.u0, wall.u1 - rules.width))
		local to = from + rules.width
		passage = { u0 = from, u1 = to, y0 = foot, y1 = foot + rules.height }
		cut(from, to, foot, foot + rules.height)
		-- Over the passage: teeth.
		local at = from
		while at < to do
			local wide = math.min(pick(random, rules.columnWidths), to - at)
			cut(at, at + wide, foot, foot + rules.height + pick(random, rules.lintel))
			at += wide
		end
		-- Beside it: columns that reach less high the further out, over stumps.
		for _, side in { -1, 1 } do
			local edge = if side < 0 then from else to
			local columns = rules.sideColumns[1]
				+ math.floor(random() * (rules.sideColumns[2] - rules.sideColumns[1] + 1))
			local top = rules.height + pick(random, rules.lintel)
			local high = random() < 0.5
			for _ = 1, columns do
				local wide = pick(random, rules.columnWidths)
				local stump = pick(random, if high then rules.highStumps else rules.lowStumps)
				high = not high
				top -= random() * 3 - 0.5
				local u0 = if side < 0 then edge - wide else edge
				cut(u0, u0 + wide, foot + stump, foot + half(math.max(top, stump + 2)))
				edge += side * wide
			end
		end
		around = { u0 = from - 3, u1 = to + 3, y0 = foot, y1 = foot + rules.height + 2 }
	else
		local r = rules.highRadius
		local at = half(u - r)
		while at < u + r do
			local wide = pick(random, rules.columnWidths)
			local reach = math.sqrt(math.max(r * r - (at + wide / 2 - u) ^ 2, 1))
			cut(
				at,
				at + wide,
				half(y - reach * (0.6 + random() * 0.8)),
				half(y + reach * (0.6 + random() * 0.8))
			)
			at += wide
		end
		around = { u0 = u - r, u1 = u + r, y0 = y - r, y1 = y + r }
	end
	-- Notches bitten out past the outline.
	for _ = 1, rules.notches do
		local side = if random() < 0.5 then -1 else 1
		local edge = if side < 0 then around.u0 + 2 else around.u1 - 2
		local u0 = half(edge + side * random() * 2)
		local y0 = half(around.y0 + 1 + random() * math.max(around.y1 - around.y0 - 2, 1))
		cut(u0, u0 + pick(random, { 0.5, 1, 1.5 }), y0, y0 + pick(random, { 1, 1.5, 2.5 }))
	end
	-- The wall round the hole splits: columns of slabs, blocks and cubes, some moved.
	local reach = rules.ring
	split(
		{ u0 = around.u0 - reach + random(), u1 = around.u1 + reach, y0 = wall.y0, y1 = around.y1 + reach },
		rules.shardWidths,
		rules.shardHeights,
		rules.shifts,
		rules.shades,
		rules.moved
	)
	return { passage = passage, cuts = cuts, shards = shards }
end

return Jagged
