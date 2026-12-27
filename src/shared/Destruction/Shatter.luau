--!strict
-- How a chunk breaks when it lands: into a mix of a few big pieces, more middling ones and some small ones, the
-- small ones where it hit. Pure: plain numbers in the chunk's own studs.
--
-- The voxels are divided into cells of uneven size. Pieces then grow cell by cell, from the contact point
-- outwards, each until it holds its share of the volume, so their edges follow the voxels and are ragged.
-- Nothing is added or lost.
local ChunkPlan = require("./ChunkPlan")
local VoxelCut = require("./VoxelCut")

export type Box = VoxelCut.Box
export type Kind = "large" | "medium" | "small"
export type Mix = { large: number, medium: number, small: number }
export type Rules = {
	fineShares: Mix,
	coarseShares: Mix,
	pieceVolume: Mix,
	sizeSpread: number,
	minVolume: number,
	maxCells: number,
	paintShare: number,
	scatter: number,
	largestPiece: number,
	turnCost: number,
}
-- One box of a piece. `from` is the box it was cut out of; `broken` ones are painted as broken faces.
export type Bit = { from: number, box: Box, broken: boolean }
export type Piece = { kind: Kind, volume: number, bits: { Bit } }
export type Plan = {
	pieces: { Piece },
	whole: { [number]: boolean }, -- boxes that stay as they are, in one piece
	parts: number, -- boxes afterwards
}

type Cell = {
	box: Box,
	from: number,
	volume: number,
	x: number,
	y: number,
	z: number,
	next: { number },
	owner: number,
}
type Grid = { first: number, xs: { number }, ys: { number }, zs: { number } }

local Shatter = {}

local noise = ChunkPlan.noise

-- Uneven steps of 1 to 3 studs times `scale`; `ragged`: mostly 1 and 2. A side of up to 2 studs is never cut, so a wall does not split
-- into thin layers.
local function edges(low: number, size: number, seed: number, scale: number, ragged: boolean): { number }
	local list = { low }
	local at = 0
	local index = 0
	local ones, twos = if ragged then 0.45 else 0.2, if ragged then 0.9 else 0.65
	while size - at > (if ragged then 2 else 3) * scale do
		index += 1
		local roll = noise(seed, index, low)
		local step = (if roll < ones then 1 elseif roll < twos then 2 else 3) * scale
		if size - at - step < 1 then
			break
		end
		at += step
		table.insert(list, low + at)
	end
	table.insert(list, low + size)
	return list
end

local function link(cells: { Cell }, a: number, b: number)
	table.insert(cells[a].next, b)
	table.insert(cells[b].next, a)
end

local function divide(boxes: { Box }, seed: number, scale: number, ragged: boolean): ({ Cell }, { Grid })
	local cells: { Cell }, grids: { Grid } = {}, {}
	for i, b in boxes do
		local xs = edges(b.x, b.sx, seed + i * 3, scale, ragged)
		local ys = edges(b.y, b.sy, seed + i * 3 + 1, scale, ragged)
		local zs = edges(b.z, b.sz, seed + i * 3 + 2, scale, ragged)
		local first = #cells
		local nx, nz = #xs - 1, #zs - 1
		grids[i] = { first = first, xs = xs, ys = ys, zs = zs }
		for iy = 1, #ys - 1 do
			for iz = 1, nz do
				for ix = 1, nx do
					local sx, sy, sz = xs[ix + 1] - xs[ix], ys[iy + 1] - ys[iy], zs[iz + 1] - zs[iz]
					local cell: Cell = {
						box = { x = xs[ix], y = ys[iy], z = zs[iz], sx = sx, sy = sy, sz = sz },
						from = i,
						volume = sx * sy * sz,
						x = xs[ix] + sx / 2,
						y = ys[iy] + sy / 2,
						z = zs[iz] + sz / 2,
						next = {},
						owner = 0,
					}
					table.insert(cells, cell)
					local index = #cells
					if ix > 1 then
						link(cells, index, index - 1)
					end
					if iz > 1 then
						link(cells, index, index - nx)
					end
					if iy > 1 then
						link(cells, index, index - nx * nz)
					end
				end
			end
		end
	end
	-- Between boxes: only cells at the shared face can touch.
	for i, a in boxes do
		for j = i + 1, #boxes do
			local b = boxes[j]
			if not VoxelCut.touching(a, b) then
				continue
			end
			local lastA, lastB = (grids[i + 1] or { first = #cells }).first, 0
			lastB = if grids[j + 1] then grids[j + 1].first else #cells
			local near = {}
			for k = grids[j].first + 1, lastB do
				if VoxelCut.touching(a, cells[k].box) then
					table.insert(near, k)
				end
			end
			for k = grids[i].first + 1, lastA do
				local c = cells[k].box
				if VoxelCut.touching(c, b) then
					for _, other in near do
						if VoxelCut.touching(c, cells[other].box) then
							link(cells, k, other)
						end
					end
				end
			end
		end
	end
	return cells, grids
end

-- How big each piece should get: smallest kinds first. With fewer pieces allowed than the usual sizes would
-- give, all sizes grow by the same factor.
function Shatter.targets(
	volume: number,
	count: number,
	shares: Mix,
	rules: Rules,
	seed: number
): { { kind: Kind, volume: number } }
	local kinds: { Kind } = { "small", "medium", "large" }
	local numbers: { [string]: number } = {}
	local scale = 1
	repeat
		local total = 0
		for _, kind in kinds do
			local share = (shares :: any)[kind] * volume
			local size = (rules.pieceVolume :: any)[kind] * scale
			numbers[kind] = if share <= 0 then 0 else math.max(math.round(share / size), 1)
			total += numbers[kind]
		end
		scale *= 1.15
	until total <= math.max(count, 3) or scale > 100
	-- However few pieces are asked for, none is meant to hold more than the largest size.
	numbers.large = math.max(numbers.large, math.ceil(shares.large * volume / rules.largestPiece))
	local out = {}
	for _, kind in kinds do
		local weights, sum = {}, 0
		for i = 1, numbers[kind] do
			weights[i] = 1 + (noise(seed, i, #kind) * 2 - 1) * rules.sizeSpread
			sum += weights[i]
		end
		for _, weight in weights do
			table.insert(out, { kind = kind, volume = (shares :: any)[kind] * volume * weight / sum })
		end
	end
	return out
end

local function distance(cell: Cell, x: number, y: number, z: number): number
	local dx, dy, dz = cell.x - x, cell.y - y, cell.z - z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Breaks touching `boxes` into about `count` pieces around the contact point. `paint[i]` false: box i has no
-- broken-face colour, so none is spent on it.
function Shatter.plan(
	boxes: { Box },
	contact: { number },
	count: number,
	fine: boolean,
	paint: { boolean },
	rules: Rules,
	seed: number,
	ragged: boolean? -- finer teeth along the breaks, for more parts
): Plan
	local scale = if fine then 1 else 2
	local volume = VoxelCut.volume(boxes)
	while volume / (8 * scale ^ 3) > rules.maxCells do
		scale += 1
	end
	local cells, grids = divide(boxes, seed, scale, ragged == true and scale == 1)
	local bounds = ChunkPlan.bounds(boxes)
	local reach = math.max(bounds.sx, bounds.sy, bounds.sz) * rules.scatter
	-- How early each cell is taken: near the contact first, but scattered, so small pieces are not all in one spot.
	local early: { number } = {}
	for i, cell in cells do
		early[i] = distance(cell, contact[1], contact[2], contact[3]) + noise(seed, i, 7) * reach
	end
	-- Which way each box is thin. Pieces rather follow one wall or floor than go round a corner: they come out as
	-- slabs, which lie flat, and not as hollow boxes.
	local flat: { number } = {}
	for i, b in boxes do
		flat[i] = if b.sx <= b.sy and b.sx <= b.sz then 1 elseif b.sy <= b.sz then 2 else 3
	end
	local kinds: { Kind }, volumes: { number } = {}, {}
	local shares = if fine then rules.fineShares else rules.coarseShares
	local left = volume

	local function grow(start: number, kind: Kind, target: number)
		table.insert(kinds, kind)
		local owner = #kinds
		volumes[owner] = 0
		local first = cells[start]
		local lie = flat[first.from]
		local edge: { [number]: number } = { [start] = 0 }
		while volumes[owner] < target do
			local best, least = 0, math.huge
			for index, cost in edge do
				if cost < least or (cost == least and index < best) then
					best, least = index, cost
				end
			end
			-- Stop short rather than overshoot by more than half a cell.
			if best == 0 or (volumes[owner] > 0 and volumes[owner] + cells[best].volume / 2 > target) then
				break
			end
			edge[best] = nil
			cells[best].owner = owner
			volumes[owner] += cells[best].volume
			left -= cells[best].volume
			for _, other in cells[best].next do
				if cells[other].owner == 0 and not edge[other] then
					edge[other] = distance(cells[other], first.x, first.y, first.z)
							* (0.7 + 0.6 * noise(seed, other, owner))
						+ (if flat[cells[other].from] == lie then 0 else rules.turnCost)
				end
			end
		end
	end

	-- Small and medium pieces come mixed, not all the small ones first.
	local order = Shatter.targets(volume, count, shares, rules, seed)
	local rank: { [any]: number } = {}
	for i, target in order do
		local base = if target.kind == "small" then 0 elseif target.kind == "medium" then 0.4 else 2
		rank[target] = base + noise(seed, i, 3)
	end
	table.sort(order, function(a, b)
		return rank[a] < rank[b]
	end)
	local function nextStart(): number
		local start, least = 0, math.huge
		for index, cell in cells do
			if cell.owner == 0 and early[index] < least then
				start, least = index, early[index]
			end
		end
		return start
	end
	local biggest = 0
	for _, target in order do
		biggest = math.max(biggest, target.volume)
		local start = nextStart()
		if start == 0 then
			break
		end
		grow(start, target.kind, target.volume)
	end
	-- Pieces that were boxed in came out short. What is left over breaks up too, instead of going to one piece.
	while left > biggest do
		local start = nextStart()
		if start == 0 then
			break
		end
		grow(start, "large", biggest)
	end

	-- What the pieces cut off from the rest: joins the smallest neighbour, or is a piece itself if big enough.
	for index, cell in cells do
		if cell.owner ~= 0 then
			continue
		end
		local group, seen = { index }, { [index] = true }
		local size, head = 0, 1
		local host = 0
		while head <= #group do
			local at = cells[group[head]]
			head += 1
			size += at.volume
			for _, other in at.next do
				local owner = cells[other].owner
				if owner ~= 0 then
					if host == 0 or volumes[owner] < volumes[host] then
						host = owner
					end
				elseif not seen[other] then
					seen[other] = true
					table.insert(group, other)
				end
			end
		end
		if host == 0 or size >= rules.pieceVolume.medium / 2 then
			local kind: Kind = if size >= rules.pieceVolume.large / 2 then "large" else "medium"
			table.insert(kinds, kind)
			host = #kinds
			volumes[host] = 0
		end
		for _, member in group do
			cells[member].owner = host
		end
		volumes[host] += size
	end
	-- Never sand: whatever came out below the smallest size joins its smallest neighbour.
	for owner = 1, #kinds do
		if volumes[owner] == 0 or volumes[owner] >= rules.minVolume then
			continue
		end
		local host = 0
		for _, cell in cells do
			if cell.owner == owner then
				for _, other in cell.next do
					local o = cells[other].owner
					if o ~= owner and (host == 0 or volumes[o] < volumes[host]) then
						host = o
					end
				end
			end
		end
		if host ~= 0 then
			for _, cell in cells do
				if cell.owner == owner then
					cell.owner = host
				end
			end
			volumes[host] += volumes[owner]
			volumes[owner] = 0
		end
	end

	-- Back to as few boxes as possible.
	local pieces: { Piece } = {}
	for i, kind in kinds do
		pieces[i] = { kind = kind, volume = volumes[i], bits = {} }
	end
	local whole: { [number]: boolean } = {}
	local parts = 0
	for i, grid in grids do
		local last = if grids[i + 1] then grids[i + 1].first else #cells
		local codes: { number }, used: { [number]: boolean } = {}, {}
		local different = 0
		for index = grid.first + 1, last do
			local cell = cells[index]
			local open = false
			if paint[i] then
				for _, other in cell.next do
					open = open or cells[other].owner ~= cell.owner
				end
				open = open and noise(seed, index, 11) < rules.paintShare
			end
			local code = cell.owner * 2 + (if open then 1 else 0)
			codes[index - grid.first] = code
			if not used[code] then
				used[code] = true
				different += 1
			end
		end
		for code in used do
			local broken = code % 2 == 1
			local made = if different == 1
				then { boxes[i] }
				else VoxelCut.greedy(codes, grid.xs, grid.ys, grid.zs, code)
			for _, box in made do
				table.insert(pieces[code // 2].bits, { from = i, box = box, broken = broken })
				parts += 1
			end
			whole[i] = different == 1 and not broken
		end
	end
	for i = #pieces, 1, -1 do
		if #pieces[i].bits == 0 then
			table.remove(pieces, i)
		end
	end
	return { pieces = pieces, whole = whole, parts = parts }
end

return Shatter
