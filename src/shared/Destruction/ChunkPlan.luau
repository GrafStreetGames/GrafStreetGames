--!strict
-- How failing voxels are split and grouped into chunks. Pure: plain numbers in a structure's local studs.
local VoxelCut = require("./VoxelCut")

export type Box = VoxelCut.Box
export type Side = { kept: { Box }, rim: { Box } }
export type Size = { number } -- x, y, z

local ChunkPlan = {}

local AXES = { { "x", "sx" }, { "y", "sy" }, { "z", "sz" } }

local function get(box: Box, key: string): number
	return (box :: any)[key]
end

-- A copy of `box` covering only `from` to `to` on one axis.
local function span(box: Box, axis: number, from: number, to: number): Box
	local b = { x = box.x, y = box.y, z = box.z, sx = box.sx, sy = box.sy, sz = box.sz }
	local key = AXES[axis]
	local raw = b :: any
	raw[key[1]] = from
	raw[key[2]] = to - from
	return b
end

function ChunkPlan.noise(seed: number, a: number, b: number): number
	local n = math.sin(seed * 4.581 + a * 12.9898 + b * 78.233) * 43758.5453
	return n - math.floor(n)
end

function ChunkPlan.bounds(boxes: { Box }): Box
	local x0: number = math.huge
	local y0: number = math.huge
	local z0: number = math.huge
	local x1: number = -math.huge
	local y1: number = -math.huge
	local z1: number = -math.huge
	for _, b in boxes do
		x0, y0, z0 = math.min(x0, b.x), math.min(y0, b.y), math.min(z0, b.z)
		x1, y1, z1 = math.max(x1, b.x + b.sx), math.max(y1, b.y + b.sy), math.max(z1, b.z + b.sz)
	end
	return {
		x = x0 :: number,
		y = y0 :: number,
		z = z0 :: number,
		sx = (x1 :: number) - (x0 :: number),
		sy = (y1 :: number) - (y0 :: number),
		sz = (z1 :: number) - (z0 :: number),
	}
end

-- Small enough to fade away instead of staying: every side is at most `size`.
function ChunkPlan.isCrumb(box: Box, size: number): boolean
	return box.sx <= size and box.sy <= size and box.sz <= size
end

function ChunkPlan.overlaps(a: Box, b: Box): boolean
	return a.x < b.x + b.sx
		and b.x < a.x + a.sx
		and a.y < b.y + b.sy
		and b.y < a.y + a.sy
		and a.z < b.z + b.sz
		and b.z < a.z + a.sz
end

-- `a` minus `b`, as up to six boxes.
function ChunkPlan.subtract(a: Box, b: Box): { Box }
	if not ChunkPlan.overlaps(a, b) then
		return { a }
	end
	local out: { Box } = {}
	local rest = a
	for axis, key in AXES do
		local low, high = get(rest, key[1]), get(rest, key[1]) + get(rest, key[2])
		local from, to = get(b, key[1]), get(b, key[1]) + get(b, key[2])
		if from > low then
			table.insert(out, span(rest, axis, low, from))
		end
		if to < high then
			table.insert(out, span(rest, axis, to, high))
		end
		rest = span(rest, axis, math.max(low, from), math.min(high, to))
	end
	return out
end

-- The stretch of a floor `box` that a column holds from both sides: one of `columns` stands on it and one ends
-- under it. A floor that fell with such a stretch would hang there, pinned.
function ChunkPlan.clamped(box: Box, columns: { Box }): (Box?, number?)
	for i, above in columns do
		if above.y ~= box.y + box.sy then
			continue
		end
		for _, below in columns do
			if below.y + below.sy ~= box.y then
				continue
			end
			local x0 = math.max(box.x, above.x, below.x)
			local x1 = math.min(box.x + box.sx, above.x + above.sx, below.x + below.sx)
			local z0 = math.max(box.z, above.z, below.z)
			local z1 = math.min(box.z + box.sz, above.z + above.sz, below.z + below.sz)
			if x1 > x0 and z1 > z0 then
				return { x = x0, y = box.y, z = z0, sx = x1 - x0, sy = box.sy, sz = z1 - z0 }, i
			end
		end
	end
	return nil, nil
end

-- Cuts a box across `axis` near `at`, on whole studs, with a ragged seeded edge. `rim` studs next to the break
-- are returned apart, to be painted as broken faces. Nothing is added or lost.
function ChunkPlan.split(box: Box, axis: number, at: number, seed: number, rim: number): (Side, Side)
	local near: Side, far: Side = { kept = {}, rim = {} }, { kept = {}, rim = {} }
	local key = AXES[axis]
	local low, high = get(box, key[1]), get(box, key[1]) + get(box, key[2])
	-- The ragged edge runs along the longer of the other two sides.
	local first, second = axis % 3 + 1, (axis + 1) % 3 + 1
	local along = if get(box, AXES[first][2]) >= get(box, AXES[second][2]) then first else second
	local start, length = get(box, AXES[along][1]), get(box, AXES[along][2])
	local bands = math.clamp(math.floor(length / 4), 1, 3)
	local from = start
	for band = 1, bands do
		local to = if band == bands then start + length else start + math.floor(length * band / bands)
		local jitter = if bands > 1 then math.floor(ChunkPlan.noise(seed, at, band) * 3) - 1 else 0
		local cut = math.floor(at + 0.5) + jitter
		if cut <= low or cut >= high then
			cut = math.clamp(math.floor(at + 0.5), low, high)
		end
		local part = span(box, along, from, to)
		if cut > low then
			local paint = math.min(rim, cut - low)
			if cut - paint > low then
				table.insert(near.kept, span(part, axis, low, cut - paint))
			end
			if paint > 0 then
				table.insert(near.rim, span(part, axis, cut - paint, cut))
			end
		end
		if high > cut then
			local paint = math.min(rim, high - cut)
			if paint > 0 then
				table.insert(far.rim, span(part, axis, cut, cut + paint))
			end
			if cut + paint < high then
				table.insert(far.kept, span(part, axis, cut + paint, high))
			end
		end
		from = to
	end
	return near, far
end

-- Splits a box until every part fits in `maxSize`. Returns the parts and which of them are broken faces.
function ChunkPlan.tile(box: Box, maxSize: Size, seed: number, rim: number): ({ Box }, { Box })
	local kept: { Box }, broken: { Box } = {}, {}
	local function visit(b: Box, painted: boolean)
		local axis, over = 0, 1
		for i, key in AXES do
			local share = get(b, key[2]) / maxSize[i]
			if share > over then
				axis, over = i, share
			end
		end
		if axis == 0 then
			table.insert(if painted then broken else kept, b)
			return
		end
		local key = AXES[axis]
		local size = get(b, key[2])
		local at = get(b, key[1]) + size / 2
		local near, far = ChunkPlan.split(b, axis, at, seed, if painted then 0 else rim)
		local made = #near.kept + #near.rim + #far.kept + #far.rim
		if made < 2 then
			table.insert(if painted then broken else kept, b)
			return
		end
		for _, side in { near, far } do
			for _, part in side.kept do
				visit(part, painted)
			end
			for _, part in side.rim do
				visit(part, true)
			end
		end
	end
	visit(box, false)
	return kept, broken
end

-- `tile`, unless the extra parts cannot be afforded: then nil, and the box stays whole.
function ChunkPlan.tileWithin(
	box: Box,
	maxSize: Size,
	seed: number,
	rim: number,
	afford: (added: number) -> boolean
): ({ Box }?, { Box }?)
	local kept, broken = ChunkPlan.tile(box, maxSize, seed, rim)
	if not afford(#kept + #broken - 1) then
		return nil, nil
	end
	return kept, broken
end

-- Pairs of boxes that share a face or overlap.
function ChunkPlan.neighbours(boxes: { Box }, breathe: (() -> ())?): { { number } }
	local cell = 8
	local grid: { [string]: { number } } = {}
	local pairs_: { { number } } = {}
	for i, b in boxes do
		if breathe then
			breathe()
		end
		local seen: { [number]: boolean } = {}
		for x = math.floor(b.x / cell), math.floor((b.x + b.sx) / cell) do
			for y = math.floor(b.y / cell), math.floor((b.y + b.sy) / cell) do
				for z = math.floor(b.z / cell), math.floor((b.z + b.sz) / cell) do
					local key = `{x},{y},{z}`
					local list = grid[key]
					if not list then
						list = {}
						grid[key] = list
					end
					for _, j in list :: { number } do
						if not seen[j] then
							seen[j] = true
							if VoxelCut.touching(b, boxes[j]) then
								table.insert(pairs_, { j, i })
							end
						end
					end
					table.insert(list :: { number }, i)
				end
			end
		end
	end
	return pairs_
end

local function finder(count: number): ({ number }, (number) -> number)
	local parent = table.create(count, 0)
	for i = 1, count do
		parent[i] = i
	end
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	return parent, find
end

local function ordered(count: number, find: (number) -> number): { { number } }
	local groups: { { number } } = {}
	local at: { [number]: number } = {}
	for i = 1, count do
		local root = find(i)
		if not at[root] then
			table.insert(groups, {} :: { number })
			at[root] = #groups
		end
		table.insert(groups[at[root]], i)
	end
	return groups
end

-- Connected groups of boxes (indices).
function ChunkPlan.components(boxes: { Box }): { { number } }
	local parent, find = finder(#boxes)
	for _, pair in ChunkPlan.neighbours(boxes) do
		parent[find(pair[1])] = find(pair[2])
	end
	return ordered(#boxes, find)
end

-- Splits items into storeys, lowest first, so the bottom can fall while the rest is still being cut up.
-- A storey without anything that can carry a chunk goes along with the nearest one that has.
function ChunkPlan.batches(storeys: { number }, carries: { boolean }): { { number } }
	local levels: { number }, at: { [number]: { number } } = {}, {}
	for i, storey in storeys do
		if carries[i] and not at[storey] then
			at[storey] = {}
			table.insert(levels, storey)
		end
	end
	if #levels == 0 then
		levels[1] = 0
		at[0] = {}
	end
	table.sort(levels)
	for i, storey in storeys do
		local best = levels[1]
		for _, level in levels do
			if math.abs(level - storey) < math.abs(best - storey) then
				best = level
			end
		end
		table.insert(at[best], i)
	end
	local out = {}
	for i, level in levels do
		out[i] = at[level]
	end
	return out
end

-- Joins touching boxes into chunks: within a storey, no bigger than `maxSize`. While there are more than
-- `budget` chunks the size limit grows. Every box ends up in exactly one group. `breathe` may pause the work.
function ChunkPlan.group(
	boxes: { Box },
	storeys: { number },
	maxSize: Size,
	budget: number,
	breathe: (() -> ())?
): { { number } }
	local parent, find = finder(#boxes)
	local extent: { Box } = table.clone(boxes)
	local count = #boxes
	local edges: { { number } } = {}
	for _, pair in ChunkPlan.neighbours(boxes, breathe) do
		local a, b = boxes[pair[1]], boxes[pair[2]]
		local joined = ChunkPlan.bounds({ a, b })
		-- Overlapping solids first: apart, physics would throw them away from each other.
		local rank = if ChunkPlan.overlaps(a, b) then 0 else joined.sx * joined.sy * joined.sz
		table.insert(edges, { pair[1], pair[2], rank })
	end
	table.sort(edges, function(a: { number }, b: { number })
		if a[3] ~= b[3] then
			return a[3] < b[3]
		end
		return if a[1] == b[1] then a[2] < b[2] else a[1] < b[1]
	end)
	local function pass(scale: number, anyStorey: boolean)
		for _, edge in edges do
			if anyStorey and count <= budget then
				return
			end
			local a, b = find(edge[1]), find(edge[2])
			if a == b or (not anyStorey and storeys[a] ~= storeys[b]) then
				continue
			end
			local joined = ChunkPlan.bounds({ extent[a], extent[b] })
			if
				joined.sx <= maxSize[1] * scale
				and joined.sy <= maxSize[2] * scale
				and joined.sz <= maxSize[3] * scale
			then
				parent[a] = b
				extent[b] = joined
				storeys[b] = math.min(storeys[a], storeys[b])
				count -= 1
			end
		end
	end
	storeys = table.clone(storeys)
	pass(1, false)
	for _, scale in { 1, 1.5, 2 } do
		if count > budget then
			pass(scale, true)
		end
	end
	return ordered(#boxes, find)
end

return ChunkPlan
