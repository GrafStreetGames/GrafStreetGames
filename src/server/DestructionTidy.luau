--!strict
-- What a structure needs after it has been cut: slivers beside and under a blast go with it, and a sign that has
-- lost its wall falls as a whole. The rules are in Destruction/Remnants and Config/Destruction.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionChunks = require(script.Parent.DestructionChunks)
local DestructionGuards = require(script.Parent.DestructionGuards)
local Names = require(ReplicatedStorage.Shared.Signs.Names)
local Remnants = require(ReplicatedStorage.Shared.Destruction.Remnants)
local SignFall = require(ReplicatedStorage.Shared.Destruction.SignFall)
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

-- The faces of the blocks of `pieces`, for Remnants.share.
local function faces(pieces: { Piece }, x: boolean): { Remnants.Rect }
	local out = {}
	for _, piece in pieces do
		for _, item in piece.solids do
			table.insert(out, face(item, x))
		end
	end
	return out
end

-- Takes the slivers the blasts at `holes` left. True if anything went.
function DestructionTidy.walls(structure: Structure, holes: { Hole }): boolean
	local changed = false
	local struck = Remnants.distinct(holes)
	for _, plane in planes(structure) do
		local x = plane.x
		for _, hole in struck do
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
			local walls, over: { Remnants.Rect } = faces(plane.pieces, x), {}
			for _, piece in plane.pieces do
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
			local left = faces(plane.pieces, x)
			for _, piece in plane.pieces do
				for _, item in table.clone(piece.loose) do
					if (item.part.Parent :: Instance):HasTag(Names.circuitTag) then
						continue
					end
					local on = face(item, x)
					local taken = false
					for _, rect in rects do
						taken = taken
							or (on.u0 < rect.u1 and on.u1 > rect.u0 and on.y0 < rect.y1 and on.y1 > rect.y0)
					end
					if taken and Remnants.share(on, left) == 0 then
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
	local walls = {}
	for _, piece in structure.order do
		if not piece.data.dead and piece.data.role == "wall" then
			table.insert(walls, piece)
		end
	end
	return Remnants.share(
		{ u0 = u0 :: number, u1 = u1 :: number, y0 = y0 :: number, y1 = y1 :: number },
		faces(walls, x)
	)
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

-- Sends one sign to the ground (Destruction/SignFall says where).
local function lay(structure: Structure, sign: Sign, items: { Item }, cause: any)
	local x = alongX(sign.piece.bounds)
	local box = ChunkPlan.bounds(items :: any)
	local outline = face(box, x)
	local u0, u1, y0, y1 = outline.u0, outline.u1, outline.y0, outline.y1
	local d0 = if x then box.z else box.x
	local d1 = d0 + (if x then box.sz else box.sx)

	-- The wall behind it.
	local walls: { SignFall.Behind }, base = {}, math.huge
	for _, piece in structure.order do
		if piece.data.role ~= "wall" or piece.data.dead then
			continue
		end
		for _, item in piece.solids do
			base = math.min(base, item.y)
			local at = depth(item, x)
			if math.abs(at - (d0 + d1) / 2) < 3 then
				local r = face(item, x)
				table.insert(walls, { u0 = r.u0, u1 = r.u1, y0 = r.y0, y1 = r.y1, at = at })
			end
		end
	end
	local out, plane = SignFall.back(d0, d1, u0, u1, walls, depth(sign.piece.bounds, x))
	if base == math.huge then
		base = 0
	end

	local origin = structure.origin
	local function point(u: number, d: number, y: number): Vector3
		local at = plane + out * d
		local world: Vector3 =
			origin:PointToWorldSpace(if x then Vector3.new(u, y, at) else Vector3.new(at, y, u))
		return world
	end
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	for _, name in { "DestructionRubble" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	local guards = DestructionGuards.folder()
	if guards then
		table.insert(ignore, guards)
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.FilterDescendantsInstances = ignore
	rays.CollisionGroup = DestructionGuards.rubble
	rays.RespectCanCollide = true
	local boxes = OverlapParams.new()
	boxes.FilterType = Enum.RaycastFilterType.Exclude
	boxes.FilterDescendantsInstances = ignore
	boxes.CollisionGroup = DestructionGuards.rubble
	boxes.RespectCanCollide = true

	local shape = { u = (u0 + u1) / 2, y = (y0 + y1) / 2, wide = u1 - u0, high = y1 - y0, thick = d1 - d0 }
	local others = DestructionChunks.SignGoals()
	local spot = SignFall.spot(shape, base, {
		ground = function(u, d, from)
			local hit = workspace:Raycast(point(u, d, from), -Vector3.yAxis * 300, rays)
			return if hit then origin:PointToObjectSpace(hit.Position).Y else nil
		end,
		clear = function(a, b, low, high, near, far)
			local centre = point((a + b) / 2, (near + far) / 2, (low + high) / 2)
			local wide, deep = b - a - 0.2, far - near - 0.2
			local size = if x
				then Vector3.new(wide, high - low, deep)
				else Vector3.new(deep, high - low, wide)
			local reach = math.max(wide, deep)
			for _, other in others do
				local apart = other.Position - centre
				if math.abs(apart.Y) < 1 and Vector3.new(apart.X, 0, apart.Z).Magnitude < reach then
					return false
				end
			end
			return #workspace:GetPartBoundsInBox(origin.Rotation + centre, size, boxes) == 0
		end,
		wall = function(a, b, low, high)
			return Remnants.share({ u0 = a, u1 = b, y0 = low, y1 = high }, walls :: any)
		end,
	})

	local from = origin.Rotation + point(shape.u, shape.thick / 2, shape.y)
	-- Nowhere to lie: straight down the face of the wall, which the next look for a floor takes over.
	local goal = from
	if spot then
		local normal = origin:VectorToWorldSpace(if x then Vector3.zAxis * out else Vector3.xAxis * out)
		-- On its back: what faced out of the wall faces up, and its top points at the wall.
		local turn = CFrame.fromAxisAngle(normal:Cross(Vector3.yAxis), math.pi / 2)
		goal = turn * origin.Rotation + point(spot.u, spot.d, spot.y)
	end
	local fell = math.max(from.Position.Y - goal.Position.Y, 0)
	local seconds = Config.sign.fallSeconds
	DestructionChunks.DropSign(
		structure.id,
		structure,
		items,
		origin,
		sign.piece.data.storey,
		from,
		goal,
		math.clamp(math.sqrt(2 * fell / Config.sign.fallGravity), seconds[1], seconds[2]),
		cause
	)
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
		for _, item in items do
			table.remove(sign.piece.loose, table.find(sign.piece.loose, item) :: number)
		end
		lay(structure, sign, items, cause)
	end
end

return DestructionTidy
