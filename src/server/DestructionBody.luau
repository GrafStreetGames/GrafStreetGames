--!strict
-- The voxels of one structure or chunk: cutting them, replacing their parts, and the part budget. Items keep
-- boxes in the structure's own space; `origin` says where that space is now, so a tilted chunk cuts the same
-- way as a standing wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local Hole = require(ReplicatedStorage.Shared.Destruction.Hole)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

export type Item = {
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	part: BasePart,
	solid: boolean, -- an axis-aligned block that can be cut; other shapes are removed whole
}
export type Budget = { original: number, parts: number, cutUnit: number? }
export type Cut = {
	centre: Vector3,
	radius: number,
	power: number,
	seed: number,
	allow: ((part: BasePart) -> boolean)?, -- parts this cut may touch; nil: all of them
	clear: VoxelCut.Box?, -- emptied exactly, on top of the hole: a doorway
	taken: { Taken }?, -- filled with what solid blocks lost, for the rubble a blast throws
}
export type Taken = {
	centre: Vector3, -- structure space, of the block it came out of
	volume: number,
	color: Color3,
	material: Enum.Material,
	variant: string,
	mat: string,
}

local DestructionBody = {}

local totalExtra = 0
local refusals = 0
-- A doorway may run this far over the part budget, so that it is never left half open.
local DOOR_SLACK = 1.1

export type Broken = (part: BasePart, position: Vector3, player: Player?) -> ()
local listeners: { Broken } = {}
-- Who answers for the cut being made now.
DestructionBody.causer = nil :: Player?

function DestructionBody.onPartBroken(fn: Broken)
	table.insert(listeners, fn)
end

function DestructionBody.tell(part: BasePart, position: Vector3, player: Player?)
	for _, fn in listeners do
		task.spawn(fn, part, position, player)
	end
end

-- Called before a part is destroyed, replaced or reparented. Only parts still in a structure count: rubble has
-- been reported already.
function DestructionBody.leaving(part: BasePart, player: Player?)
	local at = part.Parent
	while at and at ~= workspace do
		if at:HasTag("MapStructure") then
			DestructionBody.tell(part, part.Position, player)
			return
		end
		at = at.Parent
	end
end

function DestructionBody.material(mat: string): Config.Material
	return Config.materials[mat] or Config.defaultMaterial
end

function DestructionBody.matOf(part: BasePart): string
	return (part:GetAttribute("Mat") :: string?) or ""
end

function DestructionBody.world(origin: CFrame, b: VoxelCut.Box): (CFrame, Vector3)
	local centre = Vector3.new(b.x + b.sx / 2, b.y + b.sy / 2, b.z + b.sz / 2)
	return origin * CFrame.new(centre), Vector3.new(b.sx, b.sy, b.sz)
end

function DestructionBody.adjust(budget: Budget, delta: number)
	local before = math.max(budget.parts - budget.original, 0)
	budget.parts += delta
	totalExtra += math.max(budget.parts - budget.original, 0) - before
end

function DestructionBody.forget(budget: Budget)
	DestructionBody.adjust(budget, budget.original - budget.parts)
end

function DestructionBody.extraParts(): number
	return totalExtra
end

local function within(budget: Budget, added: number, slack: number): boolean
	if added <= 0 then
		return true
	end
	local cap = math.max(budget.original * Config.maxExtraShare, Config.minExtraPerStructure)
	return budget.parts + added - budget.original <= cap * slack
		and totalExtra + added <= Config.maxExtraParts * slack
end

function DestructionBody.affordable(budget: Budget, added: number): boolean
	return within(budget, added, 1)
end

-- Cuts and splits that the part budget turned down, since the last reset.
function DestructionBody.refused(): number
	return refusals
end

function DestructionBody.refuse()
	refusals += 1
end

function DestructionBody.resetRefused()
	refusals = 0
end

function DestructionBody.radiusFor(mat: string, radius: number, power: number): number
	local ratio = power / DestructionBody.material(mat).strength
	if ratio < Config.minRatio then
		return 0
	end
	local scale = math.clamp(ratio ^ Config.radiusExponent, Config.radiusScaleMin, Config.radiusScaleMax)
	return radius * scale
end

function DestructionBody.touchesSphere(item: Item, c: Vector3, radius: number): boolean
	local x = math.max(item.x - c.X, 0, c.X - item.x - item.sx)
	local y = math.max(item.y - c.Y, 0, c.Y - item.y - item.sy)
	local z = math.max(item.z - c.Z, 0, c.Z - item.z - item.sz)
	return x * x + y * y + z * z <= radius * radius
end

function DestructionBody.remove(budget: Budget, list: { Item }, item: Item)
	local index = table.find(list, item)
	if index then
		table.remove(list, index)
		DestructionBody.leaving(item.part, DestructionBody.causer)
		item.part:Destroy()
		DestructionBody.adjust(budget, -1)
	end
end

-- Puts `kept` and `broken` boxes where `item` was. Broken ones are painted in the material's inner colour.
function DestructionBody.replace(
	budget: Budget,
	list: { Item },
	item: Item,
	origin: CFrame,
	kept: { VoxelCut.Box },
	broken: { VoxelCut.Box },
	made: { [BasePart]: boolean }?
): { Item }
	local inner = DestructionBody.material(DestructionBody.matOf(item.part)).inner
	local all: { VoxelCut.Box } = {}
	for _, b in kept do
		table.insert(all, b)
	end
	for _, b in broken do
		table.insert(all, b)
	end
	local biggest, most = 0, 0
	for i, b in all do
		if b.sx * b.sy * b.sz > most then
			biggest, most = i, b.sx * b.sy * b.sz
		end
	end
	local out: { Item } = {}
	for i, b in all do
		local part = item.part:Clone()
		local cframe, size = DestructionBody.world(origin, b)
		part.Anchored = true -- a chunk welds and frees it again in the same frame
		part.Size = size
		part.CFrame = cframe
		local face = inner ~= nil and i > #kept
		if face then
			local c = inner :: { number }
			-- The wall's own colour, a little darker, where the structure asks for that (`jagged`).
			part.Color = if item.part:GetAttribute("OwnColour")
				then item.part.Color:Lerp(Color3.new(), 0.12)
				else Color3.fromRGB(c[1], c[2], c[3])
		end
		-- Lamps and emitters stay on the biggest fragment only, so one hit never multiplies them. A broken
		-- face has no facade images. Nested parts are items of their own.
		for _, child in part:GetChildren() do
			local image = child:IsA("Decal") or child:IsA("SurfaceAppearance")
			if child:IsA("BasePart") or (image and face) or (not image and i ~= biggest) then
				child:Destroy()
			end
		end
		part.Parent = item.part.Parent
		if made then
			made[part] = true
		end
		local new = { x = b.x, y = b.y, z = b.z, sx = b.sx, sy = b.sy, sz = b.sz, part = part, solid = true }
		table.insert(list, new)
		table.insert(out, new)
		DestructionBody.adjust(budget, 1)
	end
	DestructionBody.remove(budget, list, item)
	return out
end

-- Notes what `item` is about to lose: everything but the `left` boxes.
local function note(cut: Cut, item: Item, left: { { VoxelCut.Box } })
	local part = item.part
	local taken = cut.taken
	if not taken or not item.solid or not part.CanCollide or part.Transparency >= 0.5 then
		return
	end
	local volume = item.sx * item.sy * item.sz
	for _, boxes in left do
		volume -= VoxelCut.volume(boxes)
	end
	if volume > 0 then
		table.insert(taken, {
			centre = Vector3.new(item.x + item.sx / 2, item.y + item.sy / 2, item.z + item.sz / 2),
			volume = volume,
			color = part.Color,
			material = part.Material,
			variant = part.MaterialVariant,
			mat = DestructionBody.matOf(part),
		})
	end
end

local function cutItem(
	budget: Budget,
	list: { Item },
	item: Item,
	origin: CFrame,
	cut: Cut,
	made: { [BasePart]: boolean }
): boolean
	if cut.allow and not cut.allow(item.part) then
		return false
	end
	local mat = DestructionBody.matOf(item.part)
	local radius = DestructionBody.radiusFor(mat, cut.radius, cut.power)
	local c = cut.centre
	if radius <= 0 or not DestructionBody.touchesSphere(item, c, radius * (1 + Config.roughness)) then
		return false
	end
	local info = DestructionBody.material(mat)
	if not item.solid then
		if not DestructionBody.touchesSphere(item, c, radius) then
			return false
		end
		DestructionBody.remove(budget, list, item)
		return true
	end
	-- Glass goes as the one part that was hit, never as everything it touches.
	if info.pane then
		DestructionBody.remove(budget, list, item)
		return true
	end
	local rimWidth = if info.inner then Config.rimWidth else 0
	local foot = if cut.clear then cut.clear.y else nil
	local classify, bounds = Hole.make(c.X, c.Y, c.Z, radius, cut.seed, Config.roughness, rimWidth, foot)
	local unit = budget.cutUnit or Config.cutUnit
	local kept, rim, removed = VoxelCut.cut(item, bounds, classify, unit)
	if removed == 0 then
		return false
	end
	if not DestructionBody.affordable(budget, #kept + #rim - 1) then
		-- Fall back: coarser cells and no painted rim.
		local coarse, plain = Hole.make(c.X, c.Y, c.Z, radius, cut.seed, Config.roughness, 0, foot)
		kept, rim, removed = VoxelCut.cut(item, plain, coarse, math.max(Config.fallbackUnit, unit))
		if removed == 0 then
			return false
		end
		if not DestructionBody.affordable(budget, #kept - 1) then
			if item.sx * item.sy * item.sz > Config.removeWholeVolume then
				refusals += 1
				return false
			end
			kept = {}
		end
	end
	note(cut, item, { kept, rim })
	DestructionBody.replace(budget, list, item, origin, kept, rim, made)
	return true
end

-- Empties `box` exactly: blocks are trimmed to it, everything else in it goes. All of it or nothing.
local function clearBox(
	budget: Budget,
	list: { Item },
	origin: CFrame,
	cut: Cut,
	box: VoxelCut.Box,
	made: { [BasePart]: boolean }
): boolean
	local trims: { { item: Item, rest: { VoxelCut.Box } } } = {}
	local added = 0
	for _, item in list do
		if not ChunkPlan.overlaps(item, box) or (cut.allow and not cut.allow(item.part)) then
			continue
		end
		local whole = not item.solid or DestructionBody.material(DestructionBody.matOf(item.part)).pane
		local rest: { VoxelCut.Box } = if whole then {} else ChunkPlan.subtract(item, box)
		added += #rest - 1
		table.insert(trims, { item = item, rest = rest })
	end
	if not within(budget, added, DOOR_SLACK) then
		refusals += 1
		return false
	end
	for _, trim in trims do
		note(cut, trim.item, { trim.rest })
		if #trim.rest == 0 then
			DestructionBody.remove(budget, list, trim.item)
		else
			DestructionBody.replace(budget, list, trim.item, origin, trim.rest, {}, made)
		end
	end
	return #trims > 0
end

-- Cuts a hole into a list of items. Returns true if anything changed; `made` collects the new parts.
function DestructionBody.cut(
	budget: Budget,
	list: { Item },
	origin: CFrame,
	cut: Cut,
	made: { [BasePart]: boolean }
): boolean
	local changed = false
	for _, item in table.clone(list) do
		changed = cutItem(budget, list, item, origin, cut, made) or changed
	end
	if cut.clear then
		changed = clearBox(budget, list, origin, cut, cut.clear, made) or changed
	end
	return changed
end

return DestructionBody
