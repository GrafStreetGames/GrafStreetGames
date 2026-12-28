--!strict
-- What a structure needs after it has been cut: slivers beside and under a blast go with it, and a sign that has
-- lost its wall falls as a whole. The rules are in Destruction/Remnants and Config/Destruction.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionChunks = require(script.Parent.DestructionChunks)
local Names = require(ReplicatedStorage.Shared.Signs.Names)
local Remnants = require(ReplicatedStorage.Shared.Destruction.Remnants)
local RubbleDamage = require(ReplicatedStorage.Shared.Destruction.RubbleDamage)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

type Item = DestructionBody.Item
export type Piece = {
	data: any, -- Destruction/Support.Piece
	solids: { Item },
	loose: { Item },
	bounds: VoxelCut.Box,
}
export type Sign = { circuit: Instance, piece: Piece, parts: number, backed: number }
export type Structure = DestructionBody.Budget & {
	id: string,
	origin: CFrame,
	order: { Piece },
}
-- Where a blast struck, in the structure's space.
export type Hole = { centre: Vector3, reach: number, door: VoxelCut.Box? }

local DestructionTidy = {}

-- A wall lies along x or z of its structure; the depth of its plane is on the other.
local function alongX(box: VoxelCut.Box): boolean
	return box.sz <= box.sx
end

local function face(box: VoxelCut.Box, x: boolean): Remnants.Rect
	local u, wide = if x then box.x else box.z, if x then box.sx else box.sz
	return { u0 = u, u1 = u + wide, y0 = box.y, y1 = box.y + box.sy }
end

local function depth(box: VoxelCut.Box, x: boolean): number
	return if x then box.z + box.sz / 2 else box.x + box.sx / 2
end

-- The standing wall pieces, by the plane they are in.
local function planes(structure: Structure): { { x: boolean, depth: number, pieces: { Piece } } }
	local out = {}
	for _, piece in structure.order do
		if piece.data.role ~= "wall" or piece.data.dead or #piece.solids == 0 then
			continue
		end
		local x = alongX(piece.bounds)
		local d = depth(piece.bounds, x)
		local found = false
		for _, plane in out do
			if plane.x == x and math.abs(plane.depth - d) < 3 then
				table.insert(plane.pieces, piece)
				found = true
				break
			end
		end
		if not found then
			table.insert(out, { x = x, depth = d, pieces = { piece } })
		end
	end
	return out
end

local function covers(solids: { Item }, x: boolean, u: number, y: number): boolean
	for _, item in solids do
		local r = face(item, x)
		if u > r.u0 and u < r.u1 and y > r.y0 and y < r.y1 then
			return true
		end
	end
	return false
end

-- Takes the slivers the blasts at `holes` left. True if anything went.
function DestructionTidy.walls(structure: Structure, holes: { Hole }): boolean
	local changed = false
	for _, plane in planes(structure) do
		local x = plane.x
		for _, hole in holes do
			local c = hole.centre
			if math.abs((if x then c.Z else c.X) - plane.depth) > hole.reach + 2 then
				continue
			end
			local u = if x then c.X else c.Z
			local region =
				{ u0 = u - hole.reach, u1 = u + hole.reach, y0 = c.Y - hole.reach, y1 = c.Y + hole.reach }
			if hole.door then
				local door = face(hole.door, x)
				region.u0, region.u1 = math.min(region.u0, door.u0), math.max(region.u1, door.u1)
				region.y0, region.y1 = math.min(region.y0, door.y0), math.max(region.y1, door.y1)
			end
			local walls: { Remnants.Rect }, over: { Remnants.Rect } = {}, {}
			for _, piece in plane.pieces do
				for _, item in piece.solids do
					table.insert(walls, face(item, x))
				end
				local top = face(piece.bounds, x)
				table.insert(over, { u0 = top.u0, u1 = top.u1, y0 = top.y1, y1 = top.y1 + Config.leastBlock })
			end
			local rects = Remnants.find(walls, over, region, Config.leastBlock)
			for _, rect in rects do
				-- Through the whole wall: both its layers, and the reveals just behind it.
				local wide, high = rect.u1 - rect.u0, rect.y1 - rect.y0
				local box: VoxelCut.Box = if x
					then { x = rect.u0, y = rect.y0, z = plane.depth - 3, sx = wide, sy = high, sz = 6 }
					else { x = plane.depth - 3, y = rect.y0, z = rect.u0, sx = 6, sy = high, sz = wide }
				for _, piece in plane.pieces do
					for _, item in table.clone(piece.solids) do
						if
							not ChunkPlan.overlaps(item, box)
							or DestructionBody.material(DestructionBody.matOf(item.part)).pane
						then
							continue
						end
						local rest = ChunkPlan.subtract(item, box)
						if #rest == 0 then
							DestructionBody.remove(structure, piece.solids, item)
						else
							DestructionBody.replace(structure, piece.solids, item, structure.origin, rest, {})
						end
						changed = true
					end
				end
			end
			-- What was painted or fixed on the slivers: gone where no wall is left under any of it.
			for _, piece in plane.pieces do
				for _, item in table.clone(piece.loose) do
					if (item.part.Parent :: Instance):HasTag(Names.circuitTag) then
						continue
					end
					local on = face(item, x)
					local taken, held = false, false
					for _, rect in rects do
						taken = taken
							or (on.u0 < rect.u1 and on.u1 > rect.u0 and on.y0 < rect.y1 and on.y1 > rect.y0)
					end
					if not taken then
						continue
					end
					for u0 = on.u0 + 0.25, on.u1, 0.5 do
						for y0 = on.y0 + 0.25, on.y1, 0.5 do
							for _, other in plane.pieces do
								held = held or covers(other.solids, x, u0, y0)
							end
						end
					end
					if not held then
						DestructionBody.remove(structure, piece.loose, item)
						changed = true
					end
				end
			end
		end
	end
	if changed then
		for _, piece in structure.order do
			local left = 0
			for _, item in piece.solids do
				if item.part.Transparency < 1 then
					left += item.sx * item.sy * item.sz
				end
			end
			piece.data.remaining = if piece.data.dead then 0 else left
		end
	end
	return changed
end

-- The share of the sign's outline that has wall behind it.
local function backing(structure: Structure, items: { Item }, x: boolean): number
	local u0: number, u1: number, y0: number, y1: number = math.huge, -math.huge, math.huge, -math.huge
	for _, item in items do
		local r = face(item, x)
		u0, u1 = math.min(u0, r.u0), math.max(u1, r.u1)
		y0, y1 = math.min(y0, r.y0), math.max(y1, r.y1)
	end
	local total, held = 0, 0
	for u = (u0 :: number) + 0.25, u1 :: number, 0.5 do
		for y = (y0 :: number) + 0.25, y1 :: number, 0.5 do
			total += 1
			for _, piece in structure.order do
				if not piece.data.dead and piece.data.role == "wall" and covers(piece.solids, x, u, y) then
					held += 1
					break
				end
			end
		end
	end
	return if total == 0 then 0 else held / total
end

local function itemsOf(sign: Sign): { Item }
	local items = {}
	for _, item in sign.piece.loose do
		if item.part.Parent == sign.circuit then
			table.insert(items, item)
		end
	end
	return items
end

-- The structure's signs and the wall behind each, taken while it is whole.
function DestructionTidy.signs(structure: Structure): { Sign }
	local out: { Sign }, seen: { [Instance]: boolean } = {}, {}
	for _, piece in structure.order do
		for _, item in piece.loose do
			local circuit = item.part.Parent :: Instance
			if seen[circuit] or not CollectionService:HasTag(circuit, Names.circuitTag) then
				continue
			end
			seen[circuit] = true
			local sign: Sign = { circuit = circuit, piece = piece, parts = 0, backed = 0 }
			local items = itemsOf(sign)
			sign.parts = #items
			sign.backed = backing(structure, items, alongX(piece.bounds))
			if sign.backed > 0 then
				table.insert(out, sign)
			end
		end
	end
	return out
end

-- Drops every sign that has been broken into or has lost its wall. Leaving its building puts it out.
function DestructionTidy.drop(structure: Structure, signs: { Sign }, cause: any)
	for index = #signs, 1, -1 do
		local sign = signs[index]
		local items = itemsOf(sign)
		local x = alongX(sign.piece.bounds)
		if #items >= sign.parts and backing(structure, items, x) >= sign.backed * Config.signHold then
			continue
		end
		table.remove(signs, index)
		if #items == 0 then
			continue
		end
		-- A chunk is carried by solid blocks: the sign's biggest ones.
		local biggest: Item? = nil
		local most = 0
		for _, item in items do
			table.remove(sign.piece.loose, table.find(sign.piece.loose, item) :: number)
			table.insert(sign.piece.solids, item)
			if item.part:IsA("Part") and item.sx * item.sy * item.sz > most then
				biggest, most = item, item.sx * item.sy * item.sz
			end
		end
		if biggest then
			biggest.solid = true
			biggest.part.CanCollide, biggest.part.CanQuery = true, true
		end
		DestructionChunks.FromItems(
			structure.id,
			structure,
			sign.piece.solids,
			items,
			structure.origin,
			sign.piece.data.storey,
			Vector3.zero,
			RubbleDamage.newFall(cause)
		)
	end
end

return DestructionTidy
