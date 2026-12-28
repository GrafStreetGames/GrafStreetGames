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

-- The cheapest set of one storey's supports that takes a support on a storey above with it (without the storey
-- itself being paid for) must cost a team minutes. Tries every set under `least` points.
local function cheapUpper(
	pieces: { any },
	list: { any },
	pools: { [string]: number },
	least: number
): { string }?
	local frame = {}
	for _, piece in pieces do
		if
			piece.role == "pier"
			or piece.role == "core"
			or piece.role == "ring"
			or piece.role == "foundation"
		then
			table.insert(frame, piece)
		end
	end
	local chosen: { any } = {}
	local function try(from: number, cost: number): { string }?
		for i = from, #list do
			local piece = list[i]
			local total = cost + pools[piece.id]
			if piece.unbreakable or total >= least then
				continue
			end
			table.insert(chosen, piece)
			local ids = {}
			for _, one in chosen do
				ids[one.id] = true
			end
			local failed = without(frame, function(one)
				return ids[one.id] == true
			end)
			for _, id in failed do
				for _, other in frame do
					if other.id == id and other.storey > piece.storey and not ids[id] then
						local names = {}
						for _, one in chosen do
							table.insert(names, one.id)
						end
						return names
					end
				end
			end
			local found = try(i + 1, total)
			if found then
				return found
			end
			table.remove(chosen)
		end
		return nil
	end
	return try(1, 0)
end

-- Every solid part of a structure with its box and piece, and which of them share a face.
local function solidsOf(model: any): ({ any }, { { number } })
	local origin = model:GetAttribute("Origin")
	local solids: { any } = {}
	for _, child in model:GetChildren() do
		for _, part in child:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Detail") ~= true then
				local low, high = boxOf(origin, part)
				table.insert(solids, { low = low, high = high, piece = child:GetAttribute("PieceId") })
			end
		end
	end
	local touching: { { number } } = {}
	for i = 1, #solids do
		touching[i] = {}
	end
	for i, a in solids do
		for j = i + 1, #solids do
			local b = solids[j]
			local over, meet = 0, true
			for k = 1, 3 do
				local depth = math.min(a.high[k], b.high[k]) - math.max(a.low[k], b.low[k])
				meet = meet and depth > -0.02
				over += if depth > 0.02 then 1 else 0
			end
			if meet and over >= 2 then
				table.insert(touching[i], j)
				table.insert(touching[j], i)
			end
		end
	end
	return solids, touching
end

-- Whether `a` stands on `b`: their faces meet and `b` is underneath.
local function under(a: any, b: any): boolean
	return math.abs(a.low[2] - b.high[2]) < 0.02
end

-- A standing piece left hanging: a part with no way, face to face through standing parts, down to the foundation;
-- or, for what stands rather than hangs (not a floor or roof bay, not the frame), a lowest part over nothing.
local function floating(
	solids: { any },
	touching: { { number } },
	fallen: { [string]: boolean },
	foundation: string,
	stands: { [string]: boolean }
): string?
	local reached, queue = {}, {}
	for i, solid in solids do
		if solid.piece == foundation then
			reached[i] = true
			table.insert(queue, i)
		end
	end
	local at = 1
	while at <= #queue do
		for _, j in touching[queue[at]] do
			if not reached[j] and not fallen[solids[j].piece] then
				reached[j] = true
				table.insert(queue, j)
			end
		end
		at += 1
	end
	local lowest: { [string]: number } = {}
	for _, solid in solids do
		lowest[solid.piece] = math.min(lowest[solid.piece] or math.huge, solid.low[2])
	end
	for i, solid in solids do
		if fallen[solid.piece] or solid.piece == foundation then
			continue
		end
		if not reached[i] then
			return solid.piece
		end
		if stands[solid.piece] and solid.low[2] < lowest[solid.piece] + 0.02 then
			local held = false
			for _, j in touching[i] do
				held = held or (not fallen[solids[j].piece] and under(solid, solids[j]))
			end
			if not held then
				return solid.piece
			end
		end
	end
	return nil
end

-- Which 2-stud cells of air can be got to from outside a building.
local function outsideAir(solids: { any }): (number, number, number) -> boolean
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, solid in solids do
		for k = 1, 3 do
			low[k], high[k] = math.min(low[k], solid.low[k]), math.max(high[k], solid.high[k])
		end
	end
	-- Cell centres are on odd studs.
	local first, count = {}, {}
	for k = 1, 3 do
		first[k] = 2 * math.floor(low[k] / 2) - 3
		count[k] = math.ceil((high[k] + 4 - first[k]) / 2)
	end
	local function key(x: number, y: number, z: number): number
		return x + count[1] * (y + count[2] * z)
	end
	local shut, seen = {}, {}
	for _, solid in solids do
		local from, to = {}, {}
		for k = 1, 3 do
			from[k] = math.ceil((solid.low[k] - first[k]) / 2)
			to[k] = math.floor((solid.high[k] - first[k]) / 2)
		end
		for x = from[1], to[1] do
			for y = from[2], to[2] do
				for z = from[3], to[3] do
					shut[key(x, y, z)] = true
				end
			end
		end
	end
	local queue = { { 0, 0, 0 } }
	seen[0] = true
	local at = 1
	while at <= #queue do
		local cell = queue[at]
		for k = 1, 3 do
			for _, step in { -1, 1 } do
				local next = table.clone(cell)
				next[k] += step
				if next[k] >= 0 and next[k] < count[k] then
					local id = key(next[1], next[2], next[3])
					if not shut[id] and not seen[id] then
						seen[id] = true
						table.insert(queue, next)
					end
				end
			end
		end
		at += 1
	end
	return function(x: number, y: number, z: number): boolean
		return seen[key(
			math.floor((x - first[1]) / 2 + 0.5),
			math.floor((y - first[2]) / 2 + 0.5),
			math.floor((z - first[3]) / 2 + 0.5)
		)] == true
	end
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
	if model:GetAttribute("CanFall") ~= false then
		for storey, list in storeys do
			local cheap = cheapUpper(pieces, list, pools, 120000)
			if cheap then
				fail(`{name}: losing {table.concat(cheap, " ")} takes supports above storey {storey}`)
			end
		end
	end
	-- Nothing is left hanging after any one or two supports.
	local solids, touching = solidsOf(model)
	local foundation = ""
	local targets = {}
	local stands: { [string]: boolean } = {}
	for _, piece in pieces do
		stands[piece.id] = piece.role ~= "slab" and piece.role ~= "roof" and piece.role ~= "ring"
		if piece.role == "foundation" then
			foundation = piece.id
		elseif (piece.role == "pier" or piece.role == "core") and not piece.unbreakable then
			table.insert(targets, piece.id)
		end
	end
	local reported: { [string]: boolean } = {}
	for i, a in targets do
		for j = i, #targets do
			local b = targets[j]
			local failed, down = without(pieces, function(piece)
				return piece.id == a or piece.id == b
			end)
			-- The ways up and the reinforced floors stay, as long as no storey falls.
			for _, id in failed do
				local role = byId[id].role
				local floor = (role == "slab" or role == "roof") and classes[id] == "reinforced"
				local key = `way {id}`
				if down == nil and (role == "stair" or floor) and not reported[key] then
					reported[key] = true
					fail(`{name}: losing {a} and {b} takes {id}, a way up or a reinforced floor`)
				end
			end
			local fallen = { [a] = true, [b] = true }
			for _, id in failed do
				fallen[id] = true
			end
			local left = floating(solids, touching, fallen, foundation, stands)
			if left and not reported[left] then
				reported[left] = true
				fail(`{name}: {left} is left hanging without {a} and {b}`)
			end
		end
	end
	-- Every storey can be got into from outside, through openings.
	local reach = outsideAir(solids)
	local spans: { [number]: { number } } = {}
	local wide = { math.huge, -math.huge, math.huge, -math.huge }
	for _, solid in solids do
		local piece = byId[solid.piece]
		if piece and piece.role == "wall" then
			local span = spans[piece.storey] or { math.huge, -math.huge }
			spans[piece.storey] = span
			span[1], span[2] = math.min(span[1], solid.low[2]), math.max(span[2], solid.high[2])
			wide[1], wide[2] = math.min(wide[1], solid.low[1]), math.max(wide[2], solid.high[1])
			wide[3], wide[4] = math.min(wide[3], solid.low[3]), math.max(wide[4], solid.high[3])
		end
	end
	for storey, span in spans do
		local found = false
		for x = wide[1] + 6, wide[2] - 6, 2 do
			for y = span[1] + 1, span[2] - 1, 2 do
				for z = wide[3] + 6, wide[4] - 6, 2 do
					found = found or reach(x, y, z)
				end
			end
		end
		if not found then
			fail(`{name}: storey {storey} is shut: nothing gets in but by breaking through`)
		end
	end
	local soft = without(pieces, function(piece)
		return classes[piece.id] == "weak" or classes[piece.id] == "normal"
	end)
	for _, id in soft do
		if support(byId[id]) or byId[id].role == "stair" then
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
