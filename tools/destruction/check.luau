--!strict
-- The destruction tagging contract, checked on Lune instances. See lune/destruction-check.luau.
local roblox = require("@lune/roblox") :: any

local Config = require("../../src/shared/Config/Destruction")
local Rules = require("../../src/shared/Config/Strength")
local Strength = require("../../src/shared/Destruction/Strength")
local Support = require("../../src/shared/Destruction/Support")

local Check = {}

local ROLES = {
	foundation = true,
	pier = true,
	girder = true,
	core = true,
	ring = true,
	slab = true,
	wall = true,
	roof = true,
	stair = true,
	facade = true,
	prop = true,
}
local MATS = {
	concrete = true,
	brick = true,
	cladding = true,
	steel = true,
	wood = true,
	glass = true,
	sign = true,
	prop = true,
}
local SURFACES =
	{ "TopSurface", "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface" }
local PER_BUILDING, ALL_BUILDINGS = 900, 4500

local function insideStructure(instance: any): boolean
	local at = instance.Parent
	while at do
		if at.ClassName == "Model" and at:HasTag("MapStructure") then
			return true
		end
		at = at.Parent
	end
	return false
end

-- Low and high corner in the structure's space, and whether the box is square to it.
local function boxOf(origin: any, part: any): ({ number }, { number }, boolean)
	local rel = origin:ToObjectSpace(part.CFrame)
	local r, u, b, s = rel.XVector, rel.YVector, rel.ZVector, part.Size
	local size = {
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(b.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(b.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(b.Z) * s.Z,
	}
	local at = { rel.Position.X, rel.Position.Y, rel.Position.Z }
	local low, high = {}, {}
	for i = 1, 3 do
		low[i], high[i] = at[i] - size[i] / 2, at[i] + size[i] / 2
	end
	local square = true
	for _, axis in { r, u, b } do
		local biggest = math.max(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z))
		square = square and biggest > 0.999
	end
	return low, high, square
end

-- The pieces of a structure as Support sees them, whole, with the class and pool of each.
function Check.pieces(model: any): ({ any }, { [string]: string }, { [string]: number })
	local pieces, classes, pools = {}, {}, {}
	for _, child in model:GetChildren() do
		local id = child:GetAttribute("PieceId")
		if type(id) ~= "string" then
			continue
		end
		local role = child:GetAttribute("Role")
		local class =
			Strength.classOf(child:GetAttribute("Strength"), role, child:GetAttribute("Unbreakable") == true)
		local restsOn = {}
		for other in string.gmatch(child:GetAttribute("RestsOn") or "", "[^,]+") do
			table.insert(restsOn, other)
		end
		classes[id] = class
		pools[id] = Strength.pool(Rules, role, child:GetAttribute("Toughness"))
		table.insert(pieces, {
			id = id,
			role = role,
			storey = child:GetAttribute("Storey"),
			intact = 1,
			remaining = 1,
			restsOn = restsOn,
			unbreakable = class == "unbreakable",
		})
	end
	return pieces, classes, pools
end

-- What fails when the pieces picked by `gone` are taken away, and the lowest storey that falls as a whole.
local function without(pieces: { any }, gone: (any) -> boolean): ({ string }, number?)
	local copy = {}
	for _, piece in pieces do
		local one = table.clone(piece)
		one.dead = gone(piece) or nil
		table.insert(copy, one)
	end
	return Support.evaluate(copy, Config)
end

-- The rules for a building laid out with strength classes (its `Reinforced` attribute).
local function reinforced(model: any, fail: (string) -> ())
	local name = model.Name
	local pieces, classes, pools = Check.pieces(model)
	local byId, storeys = {}, {}
	for _, piece in pieces do
		byId[piece.id] = piece
		if piece.role == "pier" or piece.role == "core" then
			local list = storeys[piece.storey] or {}
			storeys[piece.storey] = list
			table.insert(list, piece)
		end
	end
	local function support(piece: any): boolean
		return piece.role == "pier" or piece.role == "core" or piece.role == "ring"
	end
	for storey, list in storeys do
		local cores, breakable = 0, {}
		for _, piece in list do
			cores += if piece.role == "core" then 1 else 0
			if not piece.unbreakable then
				table.insert(breakable, pools[piece.id])
			end
		end
		if #list < 6 or #list > 12 or cores < 3 then
			fail(`{name}: storey {storey} has {#list} supports, {cores} in the core (6-12 and 3 wanted)`)
		end
		if model:GetAttribute("CanFall") ~= false then
			table.sort(breakable)
			local cheapest, lost = 0, 0
			for _, pool in breakable do
				cheapest += pool
				lost += 1
				if (#list - lost) / #list < Config.storeyPierShare then
					break
				end
			end
			if cheapest < 120000 or cheapest > 200000 then
				fail(`{name}: storey {storey} falls for {cheapest} points (120000-200000 wanted)`)
			end
		end
	end
	local soft = without(pieces, function(piece)
		return classes[piece.id] == "weak" or classes[piece.id] == "normal"
	end)
	for _, id in soft do
		if support(byId[id]) then
			fail(`{name}: {id} falls without any reinforced piece broken`)
		end
	end
	for _, list in storeys do
		for _, gone in list do
			local failed = without(pieces, function(piece)
				return piece == byId[gone.id] or piece.id == gone.id
			end)
			for _, id in failed do
				if byId[id].role == "slab" or byId[id].role == "roof" then
					fail(`{name}: losing only {gone.id} drops the bay {id}`)
				end
			end
		end
	end
	if model:GetAttribute("CanFall") == false then
		local _, fallen = without(pieces, function(piece)
			return classes[piece.id] == "reinforced"
		end)
		if fallen then
			fail(`{name}: CanFall is false but storey {fallen} falls with every reinforced piece gone`)
		end
	end
end

-- Returns the problems found, and how many structures and panes there are.
function Check.run(roots: { any }): ({ string }, number, number)
	local problems: { string } = {}
	local structures, panes, total = {}, 0, 0
	local function fail(what: string)
		table.insert(problems, what)
	end
	for _, root in roots do
		local all = root:GetDescendants()
		table.insert(all, root)
		for _, item in all do
			if item.ClassName == "Model" and item:HasTag("MapStructure") then
				table.insert(structures, item)
			elseif item:HasTag("BreakablePane") then
				panes += 1
				if not item:IsA("BasePart") then
					fail(`pane {item.Name} is not a part`)
				elseif insideStructure(item) then
					fail(`pane {item.Name} is inside a structure`)
				end
			elseif
				item:HasTag("RubbleFree") and (not item:IsA("BasePart") or item.CanCollide or item.CanQuery)
			then
				fail(`RubbleFree {item.Name} must be a part that neither collides nor is queried`)
			end
		end
	end
	-- A control room has three entries or more, each at least 5 wide and 7 high (a hatch: 5 x 7 across).
	local rooms, entries = {}, {}
	for _, root in roots do
		local all = root:GetDescendants()
		table.insert(all, root)
		for _, item in all do
			if item:HasTag("ControlRoom") then
				table.insert(rooms, item:GetAttribute("RoomId"))
			elseif item:HasTag("RoomEntry") then
				local sides = { item.Size.X, item.Size.Y, item.Size.Z }
				table.sort(sides)
				if sides[3] < 7 or sides[2] < 5 then
					fail(`entry {item.Name} is smaller than 5 x 7`)
				end
				local id = item:GetAttribute("RoomId") or ""
				entries[id] = (entries[id] or 0) + 1
			end
		end
	end
	for _, id in rooms do
		if (entries[id] or 0) < 3 then
			fail(`control room {id} has fewer than three entries`)
		end
	end
	local ids: { [string]: boolean } = {}
	for _, model in structures do
		local name = model.Name
		local id = model:GetAttribute("StructureId")
		if type(id) ~= "string" then
			fail(`{name}: no StructureId`)
		elseif ids[id] then
			fail(`{name}: StructureId {id} used twice`)
		else
			ids[id] = true
		end
		if model:GetAttribute("Kind") == nil then
			fail(`{name}: no Kind`)
		end
		local origin = model:GetAttribute("Origin")
		if origin == nil then
			fail(`{name}: no Origin`)
			continue
		end
		if math.abs(origin.YVector.Y) < 0.999 then
			fail(`{name}: Origin is tilted`)
		end
		local pieces: { [string]: boolean }, rests = {}, {}
		local solids: { { any } } = {}
		local count = 0
		for _, child in model:GetChildren() do
			local pieceId = child:GetAttribute("PieceId")
			if child.ClassName ~= "Model" or type(pieceId) ~= "string" then
				fail(`{name}: {child.Name} is not a piece model with a PieceId`)
				continue
			end
			if pieces[pieceId] then
				fail(`{name}: PieceId {pieceId} used twice`)
			end
			pieces[pieceId] = true
			local where = `{name}/{pieceId}`
			if not ROLES[child:GetAttribute("Role")] then
				fail(`{where}: bad Role`)
			end
			if type(child:GetAttribute("Storey")) ~= "number" then
				fail(`{where}: no Storey`)
			end
			local restsOn = child:GetAttribute("RestsOn") or ""
			if #restsOn > 50 then
				fail(`{where}: RestsOn is longer than 50 characters`)
			end
			for other in string.gmatch(restsOn, "[^,]+") do
				table.insert(rests, { where, other })
			end
			for _, part in child:GetDescendants() do
				if not part:IsA("BasePart") then
					continue
				end
				count += 1
				if not part.Anchored then
					fail(`{where}: {part.Name} is not anchored`)
				end
				for _, face in SURFACES do
					if part[face] ~= roblox.Enum.SurfaceType.Smooth then
						fail(
							`{where}: {part.Name} has a {face} that is not Smooth, so Studio joins it to others`
						)
						break
					end
				end
				if not MATS[part:GetAttribute("Mat")] then
					fail(`{where}: {part.Name} has a bad Mat`)
				end
				if part:GetAttribute("Detail") == true then
					continue
				end
				local low, high, square = boxOf(origin, part)
				if part.ClassName ~= "Part" or part.Shape ~= roblox.Enum.PartType.Block or not square then
					fail(`{where}: {part.Name} is turned or not a block, and not marked Detail`)
					continue
				end
				for i = 1, 3 do
					for _, v in { low[i], high[i] } do
						if math.abs(v * 2 - math.round(v * 2)) > 0.02 then
							fail(`{where}: {part.Name} is off the half stud grid`)
						end
					end
				end
				table.insert(solids, { low, high, where })
			end
		end
		for _, pair in rests do
			if not pieces[pair[2]] then
				fail(`{pair[1]}: rests on {pair[2]}, which does not exist`)
			end
		end
		for i, a in solids do
			for j = i + 1, #solids do
				local b = solids[j]
				local over = true
				for k = 1, 3 do
					over = over and a[1][k] < b[2][k] - 0.02 and b[1][k] < a[2][k] - 0.02
				end
				if over then
					fail(`{a[3]} and {b[3]}: solid boxes overlap`)
				end
			end
		end
		if model:GetAttribute("Reinforced") then
			reinforced(model, fail)
		end
		if count > PER_BUILDING then
			fail(`{name}: {count} parts, over {PER_BUILDING}`)
		end
		total += count
	end
	if total > ALL_BUILDINGS then
		fail(`all buildings: {total} parts, over {ALL_BUILDINGS}`)
	end
	return problems, #structures, panes
end

return Check
