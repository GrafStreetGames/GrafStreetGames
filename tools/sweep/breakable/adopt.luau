--!strict
-- Walls that are already built, made breakable as they look: the street kit's end faces (so that their colours,
-- windows, signs and marks stay) and the walls between the end rooms and the hall. Their parts move into a
-- structure's pieces, cut at the frame's posts and floor edges. The frame stands behind them.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Pen = require("./pen")

local V, CF = r.Vector3, r.CFrame

local Adopt = {}

local LOW, TOP = 28, 70
local half = Pen.half

-- One stretch of a face that breaks: a piece, `x0..x1` along it and `y0..y1` up.
type Cell = { id: string, storey: number, x0: number, x1: number, y0: number, y1: number, model: any? }
type Item = { part: any, lo: { number }, hi: { number } } -- its box in the face's frame

local function itemOf(frame: any, part: any): Item
	local at = frame:ToObjectSpace(part.CFrame)
	local a, b, c, s = at.XVector, at.YVector, at.ZVector, part.Size
	local size = {
		math.abs(a.X) * s.X + math.abs(b.X) * s.Y + math.abs(c.X) * s.Z,
		math.abs(a.Y) * s.X + math.abs(b.Y) * s.Y + math.abs(c.Y) * s.Z,
		math.abs(a.Z) * s.X + math.abs(b.Z) * s.Y + math.abs(c.Z) * s.Z,
	}
	local p = { at.Position.X, at.Position.Y, at.Position.Z }
	local lo, hi = {}, {}
	for i = 1, 3 do
		lo[i], hi[i] = p[i] - size[i] / 2, p[i] + size[i] / 2
	end
	return { part = part, lo = lo, hi = hi }
end

-- A copy of an axis-aligned part that fills `lo..hi` of the face's frame.
local function fit(frame: any, part: any, lo: { number }, hi: { number }): any
	local copy = part:Clone()
	local at = frame:ToObjectSpace(part.CFrame)
	local size = {}
	for n, axis in { at.XVector, at.YVector, at.ZVector } do
		local i = if math.abs(axis.X) > 0.9 then 1 elseif math.abs(axis.Y) > 0.9 then 2 else 3
		size[n] = hi[i] - lo[i]
	end
	copy.Size = V.new(size[1], size[2], size[3])
	local middle = frame * V.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2)
	copy.CFrame = part.CFrame - part.CFrame.Position + middle
	copy.Parent = part.Parent
	return copy
end

local function square(frame: any, part: any): boolean
	if part.ClassName ~= "Part" or part.Shape.Name ~= "Block" then
		return false
	end
	local at = frame:ToObjectSpace(part.CFrame)
	for _, axis in { at.XVector, at.YVector, at.ZVector } do
		if math.max(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)) < 0.999 then
			return false
		end
	end
	return true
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

local function copyTags(from: any, detail: boolean, mat: string)
	from:SetAttribute("Mat", mat)
	if detail then
		from:SetAttribute("Detail", true)
	end
end

-- Cuts a box along x (`axis` 1) or along z (3) and y over the cells; what lies in no cell is handed to `rest`.
-- `along` is the face's long axis.
local function share(
	item: Item,
	along: number,
	cells: { Cell },
	take: (cell: Cell, lo: { number }, hi: { number }) -> (),
	rest: (lo: { number }, hi: { number }) -> ()
)
	local left: { { { number } } } = { { item.lo, item.hi } }
	for _, cell in cells do
		local next_: { { { number } } } = {}
		for _, box in left do
			local lo, hi = box[1], box[2]
			local u0, u1 = math.max(lo[along], cell.x0), math.min(hi[along], cell.x1)
			local v0, v1 = math.max(lo[2], cell.y0), math.min(hi[2], cell.y1)
			if u1 - u0 < 0.01 or v1 - v0 < 0.01 then
				table.insert(next_, box)
				continue
			end
			local function with(a0: number, a1: number, b0: number, b1: number)
				if a1 - a0 < 0.01 or b1 - b0 < 0.01 then
					return nil
				end
				local l, h = table.clone(lo), table.clone(hi)
				l[along], h[along] = a0, a1
				l[2], h[2] = b0, b1
				return { l, h }
			end
			local inside = assert(with(u0, u1, v0, v1))
			take(cell, inside[1], inside[2])
			for _, out in
				{
					with(lo[along], u0, lo[2], hi[2]) :: any,
					with(u1, hi[along], lo[2], hi[2]) :: any,
					with(u0, u1, lo[2], v0) :: any,
					with(u0, u1, v1, hi[2]) :: any,
				}
			do
				table.insert(next_, out)
			end
		end
		left = next_
	end
	for _, box in left do
		rest(box[1], box[2])
	end
end

local function contains(cells: { Cell }, u: number, y: number): Cell?
	for _, cell in cells do
		if u >= cell.x0 and u <= cell.x1 and y >= cell.y0 and y <= cell.y1 then
			return cell
		end
	end
	return nil
end

-- Moves the parts of `items` into the cells' pieces. Parts of one sign stay together. `head`: a stretch that goes to
-- the frame (a doorway's head). `solid`: which parts are the wall itself.
local function move(
	frame: any,
	items: { Item },
	along: number,
	cells: { Cell },
	heads: { Cell },
	solid: (part: any) -> string?
)
	local signs: { [string]: { Item } } = {}
	local all = table.clone(cells)
	table.move(heads, 1, #heads, #all + 1, all)
	for _, item in items do
		local part = item.part
		local key = part:GetAttribute("SignKey")
		if key then
			signs[key] = signs[key] or {}
			table.insert(signs[key], item)
			continue
		end
		local mat = if square(frame, part) then solid(part) else nil
		if mat then
			-- The wall itself and its glass, on half studs.
			local lo, hi = table.clone(item.lo), table.clone(item.hi)
			for i = 1, 3 do
				lo[i], hi[i] = half(lo[i]), half(hi[i])
			end
			-- Glass flush in the wall is thinner than the grid: half a stud. A sliver of wall the grid cannot hold goes
			-- (its neighbours meet in its place).
			local depth = if along == 1 then 3 else 1
			if hi[depth] - lo[depth] < 0.5 then
				hi[depth] = lo[depth] + 0.5
			end
			if hi[along] - lo[along] < 0.5 or hi[2] - lo[2] < 0.5 then
				part:Destroy()
				continue
			end
			share({ part = part, lo = lo, hi = hi }, along, all, function(cell, l, h)
				local copy = fit(frame, part, l, h)
				copy.Parent = cell.model
				copyTags(copy, false, mat)
			end, function(l, h)
				fit(frame, part, l, h)
			end)
			part:Destroy()
		elseif part.Name == "print" and square(frame, part) then
			share(item, along, all, function(cell, l, h)
				local copy = fit(frame, part, l, h)
				copy.Parent = cell.model
				copyTags(copy, true, "cladding")
			end, function(l, h)
				fit(frame, part, l, h)
			end)
			part:Destroy()
		else
			local u = (item.lo[along] + item.hi[along]) / 2
			local cell = contains(all, u, (item.lo[2] + item.hi[2]) / 2)
			if cell then
				part.Parent = cell.model
				copyTags(part, true, "cladding")
			end
		end
	end
	for _, list in signs do
		local u, y = 0, 0
		for _, item in list do
			u += (item.lo[along] + item.hi[along]) / 2 / #list
			y += (item.lo[2] + item.hi[2]) / 2 / #list
		end
		local cell = contains(all, u, y)
		if cell then
			for _, item in list do
				item.part.Parent = cell.model
				copyTags(item.part, true, "sign")
			end
		end
	end
end

-- The parts of the piece's group (and the signs) whose middle lies in the box.
local function gather(model: any, frame: any, group: string, lo: { number }, hi: { number }): { Item }
	local list = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or inStructure(part) then
			continue
		end
		if part.Parent.Name ~= group and not part:GetAttribute("SignKey") then
			continue
		end
		local p = frame:PointToObjectSpace(part.CFrame.Position)
		if
			p.X >= lo[1]
			and p.X <= hi[1]
			and p.Y >= lo[2]
			and p.Y <= hi[2]
			and p.Z >= lo[3]
			and p.Z <= hi[3]
		then
			table.insert(list, itemOf(frame, part))
		end
	end
	return list
end

local DEEP = Pen.tone({ 40, 44, 54 }, "SmoothPlastic")
local HIDDEN = Pen.tone({ 40, 44, 54 }, "SmoothPlastic", 1)
local FLOOR = { 150, 146, 138 }

-- The parts of a wall's group, and the glass panes set into it: within 2 of the face's plane.
local function gatherAll(model: any, frame: any, group: string): { Item }
	local list = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or inStructure(part) then
			continue
		end
		if part.Parent.Name ~= group and part.Name ~= "breakable glass" then
			continue
		end
		local p = frame:PointToObjectSpace(part.CFrame.Position)
		if p.Z > -0.5 and p.Z < 2.1 and square(frame, part) then
			table.insert(list, itemOf(frame, part))
		end
	end
	return list
end

-- The ring street face of an end piece, as the street kit built it.
function Adopt.front(k: any, model: any, lot: any, i: number)
	local s = if i == 1 then 1 else -1
	local frame = Frame.piece(lot, i, "out", 0)
	local w1 = Frame.chord(lot.r1, lot.step) / 2
	local b = math.floor(w1 * 2) / 2 - 1.5
	local a = -b
	local new = Pen.structure(k, `{lot.id}/{i}`, frame)
	local f, foundation = new("f", "foundation", 0)
	for _, x in { a - 1.5, b } do
		f("post", x, LOW - 1, 2, x + 1.5, TOP, 4, DEEP, "concrete")
	end
	for _, y in { { 40.5, 42 }, { 54.5, 56 }, { 68.5, TOP } } do
		f("floor edge", a, y[1], 2, b, y[2], 4, DEEP, "concrete")
	end
	f("strip", a, LOW - 1, 0, b, LOW, 2, HIDDEN, "concrete")
	-- The slots between the static floors (4 deep on this side) and the face, beside the posts.
	local static = Frame.put(k, frame, "breakable static")
	for _, y in { 42, 56, TOP } do
		for _, x in { { -w1, a - 1.5 }, { b + 1.5, w1 } } do
			if x[2] - x[1] >= 0.3 then
				static("floor", x[1], if y == TOP then y - 1 else y - 1.5, 2, x[2], y, 4, FLOOR)
			end
		end
	end

	local door = s -- the middle of the street door
	local cells: { Cell } = {}
	local function cell(n: number, c: number, x0: number, x1: number)
		local y0 = LOW + (n - 1) * 14
		local _, piece = new(`out{n}{c}`, "wall", n, "f")
		table.insert(
			cells,
			{ id = `out{n}{c}`, storey = n, x0 = x0, x1 = x1, y0 = y0, y1 = y0 + 14, model = piece }
		)
	end
	cell(1, 1, a, door - 5)
	cell(1, 3, door + 5, b)
	for n = 2, 3 do
		cell(n, 1, a, -5.5)
		cell(n, 2, -5.5, 5.5)
		cell(n, 3, 5.5, b)
	end
	local head = {
		{ id = "f", storey = 0, x0 = door - 5, x1 = door + 5, y0 = LOW, y1 = LOW + 14, model = foundation },
	}
	local items = gather(model, frame, `{lot.id}/{i}`, { -w1 - 0.5, LOW, -14 }, { w1 + 0.5, TOP - 0.05, 3.9 })
	move(frame, items, 1, cells, head, function(part)
		return if part.Name == "wall" then "concrete" elseif part.Name == "glass" then "glass" else nil
	end)
end

-- Depth along the joint where the field starts: nearer the plaza the hall's side wall stands in the joint.
local FROM, TO = 36, 72
local WIDEST = 12

-- The wall between an end room and the hall, as Ring.luau built it.
function Adopt.partition(k: any, model: any, lot: any, i: number)
	local joint = lot.a0 + (if i == 1 then 1 else lot.n - 1) * lot.step
	local frame = Frame.at(lot.c, joint) * CF.new(0, 0, lot.r0)
	local group = `{lot.id}/{i}`
	local items = gather(model, frame, group, { -0.6, LOW, 1 }, { 0.6, TOP, 75 })
	for n = #items, 1, -1 do
		if items[n].part.Name ~= "partition" then
			table.remove(items, n)
		end
	end
	local new = Pen.structure(k, `{lot.id}/{i}p`, frame)
	local f, foundation = new("f", "foundation", 0)
	for _, z in { { FROM - 2, FROM }, { TO, TO + 2 } } do
		f("post", -0.5, LOW - 1, z[1], 0.5, TOP, z[2], DEEP, "concrete")
	end
	local heads, cells = {}, {}
	f("strip", -0.5, LOW - 1, FROM, 0.5, LOW, TO, HIDDEN, "concrete")
	for n, storey in { { LOW, 40.5 }, { 42, 54.5 }, { 56, 69 } } do
		local y0, y1 = storey[1], storey[2]
		f("floor edge", -0.5, y1, FROM, 0.5, if n == 3 then TOP else y1 + 1.5, TO, DEEP, "concrete")
		-- The doorway, if this storey has one: what is lower than the wall beside it.
		local d0, d1: number? = nil, nil
		for _, item in items do
			if item.lo[2] > y0 + 5 and item.lo[2] < y1 and item.hi[2] > y0 + 5 then
				d0, d1 = half(item.lo[3]), half(item.hi[3])
			end
		end
		-- A doorway before the field stays as it is.
		if d0 and d1 then
			d0, d1 = math.max(d0, FROM), math.max(d1, FROM)
			if d1 - d0 < 0.5 then
				d0, d1 = nil, nil
			end
		end
		local runs = if d0 then { { FROM, d0 }, { d1 :: number, TO } } else { { FROM, TO } }
		if d0 then
			table.insert(
				heads,
				{ id = "f", storey = 0, x0 = d0, x1 = d1 :: number, y0 = y0, y1 = y1, model = foundation }
			)
		end
		local c = 0
		for _, run in runs do
			local long = run[2] - run[1]
			-- Too narrow for a doorway: it stays.
			if long < 4 then
				if long > 0 then
					table.insert(heads, {
						id = "f",
						storey = 0,
						x0 = run[1],
						x1 = run[2],
						y0 = y0,
						y1 = y1,
						model = foundation,
					})
				end
				continue
			end
			local count = math.ceil(long / WIDEST)
			for j = 1, count do
				c += 1
				local x0 = half(run[1] + long * (j - 1) / count)
				local x1 = half(run[1] + long * j / count)
				local _, piece = new(`p{n}{c}`, "wall", n, "f")
				table.insert(
					cells,
					{ id = `p{n}{c}`, storey = n, x0 = x0, x1 = x1, y0 = y0, y1 = y1, model = piece }
				)
			end
		end
	end
	move(frame, items, 3, cells, heads, function()
		return "concrete"
	end)
end

-- A wall that is already built, with stretches of it breaking: the `group`'s walls and the glass in them, cut over
-- `cells`, with a frame 2 deep behind them (posts at the cells' sides, a strip under and floor edges inside the
-- floors). `frame` is the wall's face at height 0, z into the building; a cell is `x0..x1` on one `storey`.
export type Stretch = {
	x0: number,
	x1: number,
	storey: number,
	-- How high it breaks (14, floor to floor, if left out: then a floor edge lies behind its top).
	high: number?,
	-- How far the posts reach in behind the wall (2 if left out; less where a stair runs along it).
	post: number?,
}

function Adopt.face(k: any, model: any, id: string, frame: any, group: string, cells: { Stretch })
	local new = Pen.structure(k, id, frame)
	local f, _ = new("f", "foundation", 0)
	local list: { Cell } = {}
	local posts: { [number]: number } = {}
	local deep = 2
	for n, stretch in cells do
		local y0 = LOW + (stretch.storey - 1) * 14
		local pieceId = `w{stretch.storey}{n}`
		local _, piece = new(pieceId, "wall", stretch.storey, "f")
		table.insert(list, {
			id = pieceId,
			storey = stretch.storey,
			x0 = stretch.x0,
			x1 = stretch.x1,
			y0 = y0,
			y1 = y0 + (stretch.high or 14),
			model = piece,
		})
		deep = math.min(deep, stretch.post or 2)
		for _, x in { stretch.x0, stretch.x1 } do
			posts[x] = math.max(posts[x] or 0, stretch.storey)
		end
		-- Inside the floor over it, so that no face lies on one of the floor's.
		if not stretch.high then
			f("floor edge", stretch.x0 + 0.5, y0 + 12.5, 2, stretch.x1 - 0.5, y0 + 13.5, 3, DEEP, "concrete")
		end
		if stretch.storey == 1 then
			f("strip", stretch.x0, LOW - 1, 0, stretch.x1, LOW, 2, HIDDEN, "concrete")
		end
	end
	for x, top in posts do
		f("post", x - 0.5, LOW - 1, 2, x + 0.5, LOW + top * 14 - 0.5, 2 + deep, DEEP, "concrete")
	end
	local items = {}
	for _, item in gatherAll(model, frame, group) do
		local part = item.part
		for _, cell in list do
			if
				item.lo[1] < cell.x1 - 0.1
				and item.hi[1] > cell.x0 + 0.1
				and item.lo[2] < cell.y1 - 0.1
				and item.hi[2] > cell.y0 + 0.1
			then
				-- Two layers of one wall (outside colour, lining): a stud each, so that a small hole goes through both.
				if part.Name == "lining" then
					item.lo[3] = 1
				elseif part.Name == "wall" and math.abs(item.hi[3] - 1.6) < 0.11 then
					item.hi[3] = 1
				end
				if part.Name == "breakable glass" then
					part:RemoveTag("BreakablePane")
					part.Name = "glass"
				elseif part.Name == "lining" or part.Name == "sill" then
					part.Name = "wall"
				end
				table.insert(items, item)
				break
			end
		end
	end
	move(frame, items, 1, list, {}, function(part)
		return if part.Name == "wall" then "concrete" elseif part.Name == "glass" then "glass" else nil
	end)
end

return Adopt
