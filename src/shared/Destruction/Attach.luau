--!strict
-- Which voxels of a structure are still fixed to its frame. Only for structures that ask for it with
-- `ContactSupport`. Pure: plain numbers in the structure's local studs.
--
-- Support is followed block by block, from the frame outwards: inside a piece across any shared face, and from a
-- piece into a piece that names it in `RestsOn`. So a block hangs on what it really touches, never on a
-- neighbour it does not name. The unbreakable pieces are the frame. A piece that names nothing stands on its
-- own lowest face.
local ChunkPlan = require("./ChunkPlan")
local VoxelCut = require("./VoxelCut")

export type Piece = {
	id: string,
	restsOn: { string },
	anchor: boolean, -- the frame: it holds and never falls
	boxes: { VoxelCut.Box },
	baseY: number, -- where it stood when whole
}
export type Fragment = { piece: number, boxes: { number } } -- indices into `pieces` and its `boxes`

local Attach = {}

-- Whether two boxes could share anything: overlapping or touching.
local function near(a: VoxelCut.Box, b: VoxelCut.Box): boolean
	return a.x <= b.x + b.sx
		and b.x <= a.x + a.sx
		and a.y <= b.y + b.sy
		and b.y <= a.y + a.sy
		and a.z <= b.z + b.sz
		and b.z <= a.z + a.sz
end

-- The connected groups of blocks that nothing holds. Each group lies in one piece.
function Attach.loose(pieces: { Piece }): { Fragment }
	local byId: { [string]: number } = {}
	for p, piece in pieces do
		byId[piece.id] = p
	end
	local above: { { number } } = {} -- the pieces that name this one
	local stands: { boolean } = {} -- names no piece that is still there to be named
	for p in pieces do
		above[p] = {}
	end
	for p, piece in pieces do
		local named = false
		for _, id in piece.restsOn do
			local host = byId[id]
			if host then
				named = true
				table.insert(above[host], p)
			end
		end
		stands[p] = not named
	end

	-- A block is only compared with the blocks of a piece it is near at all: the frame reaches most of them.
	local around: { VoxelCut.Box } = {}
	for p, piece in pieces do
		around[p] = ChunkPlan.bounds(piece.boxes)
	end

	local held: { { boolean } } = {}
	local queue: { { number } } = {}
	local function hold(p: number, b: number)
		if not held[p][b] then
			held[p][b] = true
			table.insert(queue, { p, b })
		end
	end
	for p in pieces do
		held[p] = {}
	end
	for p, piece in pieces do
		for b, box in piece.boxes do
			if piece.anchor or (stands[p] and box.y <= piece.baseY) then
				hold(p, b)
			end
		end
	end
	local head = 1
	while head <= #queue do
		local p, b = queue[head][1], queue[head][2]
		head += 1
		local box = pieces[p].boxes[b]
		for i, other in pieces[p].boxes do
			if not held[p][i] and VoxelCut.touching(box, other) then
				hold(p, i)
			end
		end
		for _, q in above[p] do
			if not near(box, around[q]) then
				continue
			end
			for i, other in pieces[q].boxes do
				if not held[q][i] and VoxelCut.touching(box, other) then
					hold(q, i)
				end
			end
		end
	end

	local out: { Fragment } = {}
	for p, piece in pieces do
		local seen: { boolean } = {}
		for start in piece.boxes do
			if held[p][start] or seen[start] then
				continue
			end
			seen[start] = true
			local group = { start }
			local at = 1
			while at <= #group do
				local box = piece.boxes[group[at]]
				at += 1
				for i, other in piece.boxes do
					if not seen[i] and not held[p][i] and VoxelCut.touching(box, other) then
						seen[i] = true
						table.insert(group, i)
					end
				end
			end
			table.insert(out, { piece = p, boxes = group })
		end
	end
	return out
end

return Attach
