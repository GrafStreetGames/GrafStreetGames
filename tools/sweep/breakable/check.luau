--!strict
-- What the breakable fronts promise, checked on the baked map (lune run sweep-check): every piece is held by what
-- it names, nothing static stands in a field, and with every weak and normal piece gone the map is still fair.
local r = require("@lune/roblox")

local Attach = require("../../../src/shared/Destruction/Attach")
local ChunkPlan = require("../../../src/shared/Destruction/ChunkPlan")
local Config = require("../../../src/shared/Config/Destruction")
local Contract = require("../../destruction/check")
local Frame = require("../frame")
local Geometry = require("../../city/geometry")
local Hole = require("../../../src/shared/Destruction/Hole")
local Plan = require("./plan")
local Rules = require("../../../src/shared/Config/Strength")
local Sweep = require("../check")
local Views = require("../views")
local VoxelCut = require("../../../src/shared/Destruction/VoxelCut")

local CF = r.CFrame

local BreakCheck = {}

local function box(origin: any, part: any): any
	local at = origin:ToObjectSpace(part.CFrame)
	local r0, u, b, s = at.XVector, at.YVector, at.ZVector, part.Size
	local sx = math.abs(r0.X) * s.X + math.abs(u.X) * s.Y + math.abs(b.X) * s.Z
	local sy = math.abs(r0.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(b.Y) * s.Z
	local sz = math.abs(r0.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(b.Z) * s.Z
	-- Snapped to half studs, as the server does (DestructionService, loadPiece).
	local function snap(n: number): number
		return math.round(n * 2) / 2
	end
	local x, y, z = snap(at.X - sx / 2), snap(at.Y - sy / 2), snap(at.Z - sz / 2)
	return {
		x = x,
		y = y,
		z = z,
		sx = snap(at.X + sx / 2) - x,
		sy = snap(at.Y + sy / 2) - y,
		sz = snap(at.Z + sz / 2) - z,
	}
end

local function structures(models: { any }): { any }
	local list = {}
	for _, model in models do
		for _, item in model:GetDescendants() do
			if item.ClassName == "Model" and item:HasTag("MapStructure") then
				table.insert(list, item)
			end
		end
	end
	return list
end

local function inStructure(part: any): boolean
	local at = part.Parent
	while at do
		if at.ClassName == "Model" and at:HasTag("MapStructure") then
			return true
		end
		at = at.Parent
	end
	return false
end

-- Each piece hangs on what it names, and no static part stands where a hole would open.
local function held(models: { any }, fail: (string) -> ())
	local static = {}
	for _, model in models do
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide and not inStructure(part) then
				table.insert(static, Geometry.solid(part))
			end
		end
	end
	local index = Sweep.index(static)
	for _, model in structures(models) do
		local origin = model:GetAttribute("Origin")
		local pieces = {}
		for _, child in model:GetChildren() do
			local boxes, low = {}, math.huge
			local breaks = child:GetAttribute("Role") ~= "foundation"
			for _, part in child:GetDescendants() do
				if not part:IsA("BasePart") or part:GetAttribute("Detail") == true then
					continue
				end
				local one = box(origin, part)
				table.insert(boxes, one)
				low = math.min(low, one.y)
				if breaks then
					-- Shrunk a little: touching is allowed.
					local probe = Geometry.solid(part)
					probe.half = { probe.half[1] - 0.1, probe.half[2] - 0.1, probe.half[3] - 0.1 }
					local found = Sweep.hits(index, probe)
					if found then
						fail(
							`{model.Name}/{child.Name}: the static part {found.part.Name} ({found.part.Parent.Name}, {found.at}) stands inside {part.Name}`
						)
					end
				end
			end
			-- What a rocket needs to open a doorway (Destruction/Breach), on the floor below.
			if child:GetAttribute("Role") == "wall" then
				local bounds = ChunkPlan.bounds(boxes)
				local door = Rules.rocket.door
				local thick, wide = math.min(bounds.sx, bounds.sz), math.max(bounds.sx, bounds.sz)
				local floor = (bounds.y + origin.Position.Y - 28) % 14
				if
					thick > door.maxThickness
					or wide < door.width
					or bounds.sy < door.height
					or floor ~= 0
				then
					fail(`{model.Name}/{child.Name}: a rocket makes no doorway here`)
				end
			end
			local rests = {}
			for id in string.gmatch(child:GetAttribute("RestsOn") or "", "[^,]+") do
				table.insert(rests, id)
			end
			table.insert(pieces, {
				id = child:GetAttribute("PieceId"),
				restsOn = rests,
				anchor = not breaks,
				boxes = boxes,
				baseY = low,
			})
		end
		for _, fragment in Attach.loose(pieces) do
			fail(`{model.Name}/{pieces[fragment.piece].id}: blocks that nothing holds, before any hit`)
		end
	end
end

-- 400 seeded holes of radius 2 and 3 in the fields, cut as the server cuts them: every one goes through at its
-- centre, and the parts it adds are counted. A partition lies along z (thin in x), a front along x.
local function holes(models: { any }, fail: (string) -> ()): (number, number)
	local fields = {}
	for _, model in structures(models) do
		local origin = model:GetAttribute("Origin")
		for _, child in model:GetChildren() do
			if child:GetAttribute("Role") ~= "wall" then
				continue
			end
			local boxes = {}
			for _, part in child:GetDescendants() do
				if
					part:IsA("BasePart")
					and part:GetAttribute("Detail") ~= true
					and (part.Name == "wall" or part.Name == "partition")
				then
					table.insert(boxes, box(origin, part))
				end
			end
			if #boxes > 0 then
				table.insert(fields, {
					name = `{model.Name}/{child.Name}`,
					boxes = boxes,
					along = model:GetAttribute("StructureId"):match("p$") ~= nil,
				})
			end
		end
	end
	local worst, extra, count = 0, 0, 0
	for seed = 1, 400 do
		local field = fields[(seed - 1) % #fields + 1]
		-- A spot on one of the field's blocks, where a shot would land.
		local target = field.boxes[(seed * 7) % #field.boxes + 1]
		local u = if field.along then "z" else "x"
		local x = target[u] + target[`s{u}`] * ((seed * 0.618) % 1)
		local y = target.y + target.sy * ((seed * 0.377) % 1)
		-- The wall's face, a little inside: the first face the field shows.
		local d = if field.along then target.x + 0.5 else target.z + 0.5
		local radius = 2 + seed % 2
		local classify, bounds = Hole.make(
			if field.along then d else x,
			y,
			if field.along then x else d,
			radius,
			seed,
			Config.roughness,
			Config.rimWidth
		)
		local made, through = 0, true
		for _, one in field.boxes do
			local kept, rim = VoxelCut.cut(one, bounds, classify, 2)
			local after = table.clone(kept)
			table.move(rim, 1, #rim, #after + 1, after)
			made += #after - 1
			for _, b in after do
				if x > b[u] and x < b[u] + b[`s{u}`] and y > b.y and y < b.y + b.sy then
					through = false
				end
			end
		end
		if not through then
			fail(`{field.name}: a hole of radius {radius} does not go through at {x}, {y}`)
		end
		extra += made
		worst = math.max(worst, made)
		count += 1
	end
	return extra / count, worst
end

-- A copy of the models with every breakable piece taken out.
local function broken(models: { any }): { any }
	local list = {}
	for _, model in models do
		local copy = model:Clone()
		for _, structure in structures({ copy }) do
			for _, child in structure:GetChildren() do
				if child:GetAttribute("Role") ~= "foundation" then
					child:Destroy()
				end
			end
		end
		table.insert(list, copy)
	end
	return list
end

-- How many spots 3 behind the plaza fronts, on floors 42 and 56, see over 360.
local function upstairs(models: { any }, layout: any): (number, number, number)
	local over, spots, longest = 0, 0, 0
	for _, y in { 46.5, 60.5 } do
		local field = Views.field(models, y)
		for _, lot in layout.lots("a") do
			for i = 1, lot.n or 0 do
				if not Plan.floors(lot.id, i) then
					continue
				end
				for _, x in { -8, -4, 0, 4, 8 } do
					local at = Frame.piece(lot, i, "in", 0) * CF.new(x, y, 3)
					local best = 0
					for degrees = 0, 358, 2 do
						best = math.max(best, Views.reach(field, at.Position.X, at.Position.Z, degrees))
					end
					spots += 1
					longest = math.max(longest, best)
					over += if best > 360 then 1 else 0
				end
			end
		end
	end
	return over, spots, longest
end

-- `models`: the three teams'. Returns what is wrong and what to tell.
function BreakCheck.run(models: { any }, layout: any): ({ string }, { string })
	local failures: { string }, notes: { string } = {}, {}
	local function fail(why: string)
		table.insert(failures, why)
	end

	local problems, count = Contract.run(models)
	for _, problem in problems do
		fail(`contract: {problem}`)
	end
	held(models, fail)
	local mean, worst = holes(models, fail)
	table.insert(
		notes,
		`400 holes in the fields: {string.format("%.1f", mean)} extra parts each, at most {worst}`
	)
	if mean > 8 then
		fail(`a hole costs {mean} extra parts on average, the most is 8`)
	end

	local gone = broken(models)
	-- Run walls keep their backing, nothing sees a spawn, the promenade's views stay: the map's own checks.
	local after, said = Sweep.run(gone)
	for _, problem in after do
		fail(`with every field gone: {problem}`)
	end
	for _, note in said do
		if note:find("promenade") then
			table.insert(notes, `broken, {note}`)
		end
	end
	local before, spots, long = upstairs(models, layout)
	local open, _, longOpen = upstairs(gone, layout)
	-- The design's target (at most a tenth more spots than whole) is not met once the plaza walls break: a broken
	-- front looks across the whole plaza. With them closed, breaking opens no such spot at all.
	if not Plan.plazaBreaks and open > before then
		fail(`plaza walls are closed, yet {open - before} more upstairs spots see over 360 once broken`)
	end
	if open - before > spots * 0.1 then
		table.insert(notes, `TARGET MISSED upstairs: {open - before} more spots see over 360 once broken`)
	end
	table.insert(
		notes,
		`{count} structures; floors 42 and 56: {before} of {spots} spots see over 360 whole (longest {math.round(
			long
		)}), {open} broken ({math.round(longOpen)})`
	)
	return failures, notes
end

return BreakCheck
