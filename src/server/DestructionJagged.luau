--!strict
-- Server only. Opens a wall the jagged way (Destruction/Jagged, Config/Destruction `jagged`): the whole stretch of
-- wall that was struck, over all its pieces, in one go.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionBody = require(script.Parent.DestructionBody)
local Jagged = require(ReplicatedStorage.Shared.Destruction.Jagged)
local Names = require(ReplicatedStorage.Shared.Signs.Names)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

type Item = DestructionBody.Item
type Box = VoxelCut.Box
export type Piece = { data: any, solids: { Item }, loose: { Item }, bounds: Box, baseY: number }
export type Structure = DestructionBody.Budget & { id: string, origin: CFrame, order: { Piece } }
export type Opened = {
	pieces: { Piece }, -- every piece that changed
	made: { [BasePart]: boolean },
	passage: Box?, -- the clear way through, in structure space
	centre: Vector3, -- of what was opened
	reach: number, -- from `centre` to the farthest edge of it
}

local settings = Config.jagged

local DestructionJagged = {}

function DestructionJagged.is(id: string): boolean
	return settings.walls[id] == true
end

local function alongX(box: Box): boolean
	return box.sz <= box.sx
end

-- The wall pieces that make up the stretch struck at `centre`: one plane, one storey.
local function stretch(structure: Structure, centre: Vector3): ({ Piece }, boolean)
	local best: Piece? = nil
	local least = 4
	for _, piece in structure.order do
		if piece.data.role ~= "wall" or piece.data.dead or piece.data.unbreakable then
			continue
		end
		local b = piece.bounds
		local d = Vector3.new(
			math.max(b.x - centre.X, 0, centre.X - b.x - b.sx),
			math.max(b.y - centre.Y, 0, centre.Y - b.y - b.sy),
			math.max(b.z - centre.Z, 0, centre.Z - b.z - b.sz)
		).Magnitude
		if d < least then
			best, least = piece, d
		end
	end
	if not best then
		return {}, true
	end
	local found = best :: Piece
	local x = alongX(found.bounds)
	local function depth(b: Box): number
		return if x then b.z + b.sz / 2 else b.x + b.sx / 2
	end
	local out = {}
	for _, piece in structure.order do
		if
			piece.data.role == "wall"
			and not piece.data.dead
			and not piece.data.unbreakable
			and piece.data.storey == found.data.storey
			and alongX(piece.bounds) == x
			and math.abs(depth(piece.bounds) - depth(found.bounds)) < 3
		then
			table.insert(out, piece)
		end
	end
	return out, x
end

local function volumeOf(boxes: { Box }): number
	return VoxelCut.volume(boxes)
end

-- `position` is the blast's point on the wall and `from` where the blast was, both in the world. `crack`: the wall
-- only splits. `taken` collects what went, for the rubble.
function DestructionJagged.open(
	structure: Structure,
	position: Vector3,
	from: Vector3,
	seed: number,
	crack: boolean,
	allow: ((BasePart) -> boolean)?,
	taken: { DestructionBody.Taken }?
): Opened?
	local centre = structure.origin:PointToObjectSpace(position)
	local pieces, x = stretch(structure, centre)
	if #pieces == 0 then
		return nil
	end
	local u0: number, u1: number, y0: number, y1: number, d0: number, d1: number =
		math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, piece in pieces do
		local b = piece.bounds
		u0 = math.min(u0, if x then b.x else b.z)
		u1 = math.max(u1, if x then b.x + b.sx else b.z + b.sz)
		y0, y1 = math.min(y0, b.y), math.max(y1, b.y + b.sy)
		d0 = math.min(d0, if x then b.z else b.x)
		d1 = math.max(d1, if x then b.z + b.sz else b.x + b.sx)
	end
	local u = if x then centre.X else centre.Z
	local plan = Jagged.plan(
		{ u0 = u0 :: number, u1 = u1 :: number, y0 = y0 :: number, y1 = y1 :: number },
		u,
		centre.Y,
		seed,
		settings.shape,
		crack
	)

	-- A face rectangle as a box through the whole wall.
	local function through(r: { u0: number, u1: number, y0: number, y1: number }): Box
		local deep, at = (d1 :: number) - (d0 :: number) + 2, (d0 :: number) - 1
		return if x
			then { x = r.u0, y = r.y0, z = at, sx = r.u1 - r.u0, sy = r.y1 - r.y0, sz = deep }
			else { x = at, y = r.y0, z = r.u0, sx = deep, sy = r.y1 - r.y0, sz = r.u1 - r.u0 }
	end
	local cuts, shards: { Box } = {}, {}
	for _, r in plan.cuts do
		table.insert(cuts, through(r))
	end
	for _, r in plan.shards do
		table.insert(shards, through(r))
	end
	-- Which side of the wall the blast was on: moved blocks go along that axis.
	local source = structure.origin:PointToObjectSpace(from)
	local side = if (if x then source.Z else source.X) >= ((d0 :: number) + (d1 :: number)) / 2 then 1 else -1

	local opened: Opened = {
		pieces = {},
		made = {},
		passage = if plan.passage then through(plan.passage) else nil,
		centre = centre,
		reach = 0,
	}
	if opened.passage then
		-- Only a little deeper than the wall, for the rubble's sake.
		local p = opened.passage :: Box
		if x then
			p.z, p.sz = (d0 :: number) - 0.5, (d1 :: number) - (d0 :: number) + 1
		else
			p.x, p.sx = (d0 :: number) - 0.5, (d1 :: number) - (d0 :: number) + 1
		end
	end
	for _, rect in plan.cuts do
		local far = math.max(math.abs(rect.u0 - u), math.abs(rect.u1 - u))
		local up = math.max(math.abs(rect.y0 - centre.Y), math.abs(rect.y1 - centre.Y))
		opened.reach = math.max(opened.reach, far, up)
	end

	for _, piece in pieces do
		local changed = false
		for _, item in table.clone(piece.solids) do
			local part = item.part
			if (allow and not allow(part)) or DestructionBody.material(DestructionBody.matOf(part)).pane then
				continue
			end
			local rest: { Box } = { item }
			for _, cut in cuts do
				local next: { Box } = {}
				for _, box in rest do
					for _, left in ChunkPlan.subtract(box, cut) do
						table.insert(next, left)
					end
				end
				rest = next
			end
			local whole = #rest == 1 and rest[1] == (item :: any)
			local lost = volumeOf({ item }) - volumeOf(rest)
			if not whole then
				rest = VoxelCut.merge(rest)
			end
			-- Split what is left into its blocks. A block that moved once stays where it is.
			local plain: { Box }, moved: { { box: Box, shard: Jagged.Shard } } = {}, {}
			if part:GetAttribute("Shard") then
				plain = rest
			else
				for _, box in rest do
					local left: { Box } = { box }
					for i, shard in shards do
						local next: { Box } = {}
						for _, b in left do
							if not ChunkPlan.overlaps(b, shard) then
								table.insert(next, b)
								continue
							end
							local kept = ChunkPlan.subtract(b, shard)
							for _, k in kept do
								table.insert(next, k)
							end
							local nx, ny, nz =
								math.max(b.x, shard.x), math.max(b.y, shard.y), math.max(b.z, shard.z)
							local inner: Box = {
								x = nx,
								y = ny,
								z = nz,
								sx = math.min(b.x + b.sx, shard.x + shard.sx) - nx,
								sy = math.min(b.y + b.sy, shard.y + shard.sy) - ny,
								sz = math.min(b.z + b.sz, shard.z + shard.sz) - nz,
							}
							table.insert(moved, { box = inner, shard = plan.shards[i] })
						end
						left = next
					end
					for _, b in left do
						table.insert(plain, b)
					end
				end
			end
			if whole and #moved == 0 then
				continue
			end
			if not DestructionBody.affordable(structure, #plain + #moved - 1) then
				-- Without the splitting; without even the hole when that is too much too.
				if whole or not DestructionBody.affordable(structure, #rest - 1) then
					DestructionBody.refuse()
					continue
				end
				plain, moved = rest, {}
			end
			if lost > 0 and taken and part.CanCollide and part.Transparency < 0.5 then
				table.insert(taken, {
					centre = Vector3.new(item.x + item.sx / 2, item.y + item.sy / 2, item.z + item.sz / 2),
					volume = lost,
					color = part.Color,
					material = part.Material,
					variant = part.MaterialVariant,
					mat = DestructionBody.matOf(part),
				})
			end
			local all = table.clone(plain)
			for _, one in moved do
				table.insert(all, one.box)
			end
			local out =
				DestructionBody.replace(structure, piece.solids, item, structure.origin, all, {}, opened.made)
			for i, one in moved do
				local new = out[#plain + i]
				local shift = one.shard.shift * side
				if x then
					new.z += shift
				else
					new.x += shift
				end
				new.part.CFrame = DestructionBody.world(structure.origin, new)
				local shade = one.shard.shade
				new.part.Color = if shade <= 1
					then new.part.Color:Lerp(Color3.new(), 1 - shade)
					else new.part.Color:Lerp(Color3.new(1, 1, 1), shade - 1)
				new.part:SetAttribute("Shard", true)
			end
			changed = true
		end
		-- What was painted or fixed on what went.
		for _, item in table.clone(piece.loose) do
			local parent = item.part.Parent
			if parent and parent:HasTag(Names.circuitTag) then
				continue
			end
			for _, cut in cuts do
				if ChunkPlan.overlaps(item, cut) then
					DestructionBody.remove(structure, piece.loose, item)
					changed = true
					break
				end
			end
		end
		if changed then
			table.insert(opened.pieces, piece)
		end
	end
	return opened
end

return DestructionJagged
