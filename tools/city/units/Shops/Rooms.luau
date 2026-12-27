--!strict
-- Walk-in shop rooms of both levels: where one fits into a building, how it gets a second way out, what the solid
-- body keeps around it, and the little that stands inside. Not a unit: units.luau does not list it.
local Kit = require("../../kit")
local Layout = require("../../layout")

export type Rgb = { number }
export type Rect = { number } -- x0, z0, x1, z1
export type Front = { face: string, at: number } -- a wall of a building: "+x" at x = 54, ...
export type Room = {
	front: Front,
	a0: number, -- along the wall
	a1: number,
	depth: number,
	rect: Rect,
	passages: { Rect }, -- cuts through walls that are a second way out
	exit: { number }?, -- x, z of a spot beyond the first passage
}
export type Site = {
	box: Rect, -- the building
	rooms: { Room },
	free: (x: number, z: number) -> boolean, -- open ground outside, where a back or side door may lead
}

local Rooms = {}

local DOOR, WALL, KEEP = 6, 1.5, 2 -- doorway width, least wall between rooms, solid kept behind a run or gate face
local LEAST_DEEP, LEAST_WIDE, MOST_DEEP = 9, 10, 14
Rooms.DOOR = DOOR

local function world(front: Front, a: number, d: number): (number, number)
	local n = Layout.WAY[front.face]
	if n[1] ~= 0 then
		return front.at + n[1] * d, a
	end
	return a, front.at + n[2] * d
end
Rooms.world = world

local function rect(front: Front, a0: number, a1: number, d0: number, d1: number): Rect
	local x0, z0 = world(front, a0, d0)
	local x1, z1 = world(front, a1, d1)
	return { math.min(x0, x1), math.min(z0, z1), math.max(x0, x1), math.max(z0, z1) }
end
Rooms.rect = rect

local function meets(a: Rect, b: Rect, gap: number): boolean
	return a[1] < b[3] + gap and a[3] > b[1] - gap and a[2] < b[4] + gap and a[4] > b[2] - gap
end

-- The strips along the faces of a building that must stay solid and whole: wall runs and portal gates.
function Rooms.strips(box: Rect): { Rect }
	local found = {}
	local x0, z0, x1, z1 = box[1], box[2], box[3], box[4]
	if Layout.busy["-x/" .. x0] then
		table.insert(found, { x0, z0, x0 + KEEP, z1 })
	end
	if Layout.busy["+x/" .. x1] then
		table.insert(found, { x1 - KEEP, z0, x1, z1 })
	end
	if Layout.busy["-z/" .. z0] then
		table.insert(found, { x0, z0, x1, z0 + KEEP })
	end
	if Layout.busy["+z/" .. z1] then
		table.insert(found, { x0, z1 - KEEP, x1, z1 })
	end
	-- Only behind a portal sheet itself, so that a spot does not close a whole front to shops.
	for _, p in Layout.spots do
		if p.y > Layout.UP then
			continue
		end
		local n = Layout.WAY[p.face]
		local half = p.width / 2 + 1
		local ax, az = p.x - math.abs(n[2]) * half, p.z - math.abs(n[1]) * half
		local bx, bz = p.x - n[1] * KEEP + math.abs(n[2]) * half, p.z - n[2] * KEEP + math.abs(n[1]) * half
		local strip = { math.min(ax, bx), math.min(az, bz), math.max(ax, bx), math.max(az, bz) }
		if strip[1] < x1 and strip[3] > x0 and strip[2] < z1 and strip[4] > z0 then
			table.insert(found, strip)
		end
	end
	return found
end

local function allowed(site: Site, r: Rect, others: { Room }, avoid: { Rect }, own: Room?): boolean
	for _, list in { Rooms.strips(site.box), avoid } do
		for _, s in list do
			if meets(r, s, 0) then
				return false
			end
		end
	end
	for _, other in others do
		if other ~= own and meets(r, other.rect, 0.05) then
			return false
		end
	end
	return true
end

-- A room behind the front from a0 to a1, as deep as there is place. `taken` are the rooms of the whole level.
function Rooms.fit(site: Site, front: Front, a0: number, a1: number, taken: { Room }, avoid: { Rect }): Room?
	local b = site.box
	local across = if Layout.WAY[front.face][1] ~= 0 then b[3] - b[1] else b[4] - b[2]
	if a1 - a0 < LEAST_WIDE then
		return nil
	end
	for _, shrink in { { 0, 0 }, { 0, 1 }, { 1, 0 } } do
		-- A corner is shared with the room behind the other face: give way along the wall too.
		local cut = math.min(MOST_DEEP + WALL, a1 - a0 - LEAST_WIDE)
		local from, to = a0 + shrink[1] * cut, a1 - shrink[2] * cut
		local deep = math.min(MOST_DEEP, across - KEEP)
		while deep >= LEAST_DEEP do
			local r = rect(front, from, to, -deep, 0)
			local grown = rect(front, from - WALL + 0.1, to + WALL - 0.1, -deep - WALL + 0.1, 0)
			local ok = allowed(site, r, {}, avoid)
			for _, other in taken do
				ok = ok and not meets(grown, other.rect, 0)
			end
			if ok then
				local room = {
					front = front,
					a0 = from,
					a1 = to,
					depth = deep,
					rect = r,
					passages = {},
					exit = nil,
				}
				table.insert(taken, room)
				table.insert(site.rooms, room)
				return room
			end
			deep -= 1
		end
	end
	return nil
end

-- Doors between rooms that stand back to back or side by side, then back and side doors to the open.
function Rooms.connect(site: Site, taken: { Room }, avoid: { Rect })
	local b = site.box
	for i, p in site.rooms do
		for j = i + 1, #site.rooms do
			local q = site.rooms[j]
			for axis = 1, 2 do
				local other = 3 - axis
				local low, high = p, q
				if p.rect[axis] > q.rect[axis] then
					low, high = q, p
				end
				local gap0, gap1 = low.rect[axis + 2], high.rect[axis]
				local o0 = math.max(p.rect[other], q.rect[other])
				local o1 = math.min(p.rect[other + 2], q.rect[other + 2])
				if gap1 - gap0 > 0 and gap1 - gap0 <= 8 and o1 - o0 >= DOOR + 0.5 then
					local r = { 0, 0, 0, 0 }
					r[axis], r[axis + 2] = gap0, gap1
					-- Away from the front, where the piers and the glass are.
					local mid = (o0 + o1) / 2
					r[other], r[other + 2] = mid - DOOR / 2, mid + DOOR / 2
					if allowed(site, r, {}, avoid) then
						table.insert(p.passages, r)
						table.insert(q.passages, r)
						local px, pz = (q.rect[1] + q.rect[3]) / 2, (q.rect[2] + q.rect[4]) / 2
						local qx, qz = (p.rect[1] + p.rect[3]) / 2, (p.rect[2] + p.rect[4]) / 2
						p.exit = p.exit or { px, pz }
						q.exit = q.exit or { qx, qz }
						break
					end
				end
			end
		end
	end
	for _, room in site.rooms do
		if room.exit then
			continue
		end
		local r = room.rect
		local mx, mz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		-- The four ways out of the room, the back first; never through the front it already has.
		local n = Layout.WAY[room.front.face]
		local ways = { { -n[1], -n[2] }, { n[2], n[1] }, { -n[2], -n[1] } }
		for _, w in ways do
			local x, z = w[1], w[2]
			local edge = if x > 0 then b[3] elseif x < 0 then b[1] elseif z > 0 then b[4] else b[2]
			local from = if x > 0 then r[3] elseif x < 0 then r[1] elseif z > 0 then r[4] else r[2]
			local long = math.abs(edge - from)
			if long > 24 then
				continue
			end
			for _, off in { 0, -3, 3 } do
				local p: Rect
				if x ~= 0 then
					p = {
						math.min(from, edge),
						mz + off - DOOR / 2,
						math.max(from, edge),
						mz + off + DOOR / 2,
					}
				else
					p = {
						mx + off - DOOR / 2,
						math.min(from, edge),
						mx + off + DOOR / 2,
						math.max(from, edge),
					}
				end
				local ox = if x ~= 0 then edge + x * 3 else mx + off
				local oz = if z ~= 0 then edge + z * 3 else mz + off
				local open = site.free(ox, oz)
					and site.free(ox + z * 2.5, oz + x * 2.5)
					and site.free(ox - z * 2.5, oz - x * 2.5)
				if open and allowed(site, p, taken, avoid, room) then
					table.insert(room.passages, p)
					room.exit = { ox, oz }
					break
				end
			end
			if room.exit then
				break
			end
		end
	end
end

-- What is left of `box` once the holes are cut out of it, as few rectangles.
function Rooms.carve(box: Rect, holes: { Rect }): { Rect }
	local xs, zs = { box[1], box[3] }, { box[2], box[4] }
	for _, h in holes do
		for _, v in { h[1], h[3] } do
			if v > box[1] and v < box[3] and not table.find(xs, v) then
				table.insert(xs, v)
			end
		end
		for _, v in { h[2], h[4] } do
			if v > box[2] and v < box[4] and not table.find(zs, v) then
				table.insert(zs, v)
			end
		end
	end
	table.sort(xs)
	table.sort(zs)
	local open: { Rect }, found: { Rect } = {}, {}
	for i = 1, #xs - 1 do
		local x0, x1 = xs[i], xs[i + 1]
		local runs: { Rect } = {}
		for j = 1, #zs - 1 do
			local x, z = (x0 + x1) / 2, (zs[j] + zs[j + 1]) / 2
			local cut = false
			for _, h in holes do
				cut = cut or (x > h[1] and x < h[3] and z > h[2] and z < h[4])
			end
			if not cut then
				local last = runs[#runs]
				if last and last[4] == zs[j] then
					last[4] = zs[j + 1]
				else
					table.insert(runs, { x0, zs[j], x1, zs[j + 1] })
				end
			end
		end
		for n, run in runs do
			for _, before in open do
				if before[3] == x0 and before[2] == run[2] and before[4] == run[4] then
					before[3] = x1
					runs[n] = before
					break
				end
			end
			if runs[n] == run then
				table.insert(found, run)
			end
		end
		open = runs
	end
	return found
end

export type Look = {
	group: string,
	floor: number, -- height of the street outside
	ceiling: number,
	door: number, -- height of the doorway
	floorRgb: Rgb,
	floorMaterial: string,
	lamp: Rgb,
	back: Rgb, -- the lit back wall
	trim: Rgb,
	goods: { Rgb },
	counter: Rgb,
	sparse: boolean?, -- half the goods, where parts are short
}

local GLOW = { material = "Neon", solid = false, shadow = false }
local DECOR = { solid = false, shadow = false }

-- Where the doorway of a room lies along its wall: the same seed as for Rooms.build.
function Rooms.doorway(room: Room, seed: number): (number, number)
	local j = (seed % 7) * 0.006
	local d0 = if seed % 2 == 0 then room.a0 + 0.5 + j else room.a1 - 0.5 - DOOR - j
	return d0, d0 + DOOR
end

-- Floor, front with its doorway and glass, lamp, lit back wall, a counter, shelves and a table.
function Rooms.build(k: Kit.Kit, room: Room, look: Look, seed: number)
	local front, a0, a1, deep = room.front, room.a0, room.a1, room.depth
	local y, top = look.floor, look.ceiling
	local j = (seed % 7) * 0.006
	local function box(name: string, p0, p1, y0, y1, d0, d1, rgb, o: any): any
		local r = rect(front, p0, p1, d0, d1)
		return k.box(look.group, name, r[1], y0, r[2], r[3], y1, r[4], rgb, o)
	end
	local floor = { material = look.floorMaterial, shadow = false }
	local holder: any = k.unit:FindFirstChild("Panes")
	if not holder then
		holder = k.I.new("Folder")
		holder.Name = "Panes"
		holder.Parent = k.unit
	end

	box("shop floor", a0, a1, y - 0.2, y + 0.02, -deep, 0, look.floorRgb, floor)
	for _, p in room.passages do
		-- One floor per passage, also when two rooms share it.
		local key = `passage {p[1]} {p[2]} {y}`
		if not holder:GetAttribute(string.gsub(key, "[^%w]", "_")) then
			holder:SetAttribute(string.gsub(key, "[^%w]", "_"), true)
			k.box(look.group, "shop passage", p[1], y - 0.2, p[2], p[3], y + 0.03, p[4], look.floorRgb, floor)
		end
	end

	-- The front.
	local left = seed % 2 == 0
	local d0, d1 = Rooms.doorway(room, seed)
	local w0, w1 = if left then d1 + 0.5 else a0 + 0.02, if left then a1 - 0.02 else d0 - 0.5
	local function pane(p0, p1, y0, y1)
		local glass = { material = "Glass", clear = 0.8, shadow = false }
		local made = box("shop glass", p0, p1, y0, y1, -0.42, -0.24, { 186, 222, 232 }, glass)
		made:AddTag("BreakablePane")
		made.Parent = holder
	end
	if w1 - w0 > 1.5 then
		box("riser", w0, w1, y - 0.03, y + 1.1 + j, -0.55, -0.06, look.trim, { shadow = false })
		pane(w0, w1, y + 1.1 + j, y + look.door)
	end
	local jamb = if left then d1 else d0 - 0.5
	box("jamb", jamb, jamb + 0.5, y + 0.05, y + look.door, -0.55, 0.1 + j, look.trim, DECOR)
	box("head", a0 - 0.17, a1 + 0.17, y + look.door, top + 0.05 + j, -0.55, 0.16 + j, look.trim, DECOR)

	-- Inside. A wall with a passage in it gets nothing.
	local function cut(side: string): boolean
		for _, p in room.passages do
			local r = if side == "back"
				then rect(front, a0, a1, -deep - 0.3, -deep + 2.5)
				elseif side == "low" then rect(front, a0 - 0.3, a0 + 2.5, -deep - 0.3, 0)
				else rect(front, a1 - 2.5, a1 + 0.3, -deep - 0.3, 0)
			if meets(r, p, 0) then
				return true
			end
		end
		return false
	end
	local mid = (a0 + a1) / 2
	box(
		"shop lamp",
		mid - 3,
		mid + 3,
		top - 0.25 - j,
		top - 0.02,
		-deep / 2 - 0.5,
		-deep / 2 + 0.5,
		look.lamp,
		GLOW
	)
	if not cut("back") then
		box("lit wall", a0 + 1, a1 - 1, y + 1, y + 7.4, -deep, -deep + 0.1 + j, look.back, GLOW)
		-- Shelves of goods (one row under the city, where parts are short) across it, so that it reads as a stocked wall and not as a flat rectangle.
		for row = 0, if y < 16 then 0 else 1 do
			local at = y + 2.6 + row * 2.3 + j
			local face = -deep + 0.1 + j
			box("back shelf", a0 + 1.2, a1 - 1.2, at, at + 0.22, face, face + 0.5, look.trim, DECOR)
			local from = a0 + 1.6 + (seed + row * 2) % 3 * 1.1
			local c = look.goods[(seed + row) % #look.goods + 1]
			box("back goods", from, from + 1.8, at + 0.22, at + 1.3, face + 0.05, face + 0.45, c, DECOR)
		end
	end
	local sides: { { at: number, way: number } } = {}
	if not cut("low") then
		table.insert(sides, { at = a0, way = 1 })
	end
	if not cut("high") then
		table.insert(sides, { at = a1, way = -1 })
	end
	if seed % 4 >= 2 and #sides == 2 then
		sides[1], sides[2] = sides[2], sides[1]
	end
	local function out(side: { at: number, way: number }, from: number, to: number): (number, number)
		local p, q = side.at + side.way * from, side.at + side.way * to
		return math.min(p, q), math.max(p, q)
	end
	local counter = sides[1]
	if counter then
		local p0, p1 = out(counter, 0, 1.8)
		box(
			"counter",
			p0,
			p1,
			y,
			y + 3 + j,
			-deep + 0.6,
			-deep * 0.4,
			look.counter,
			{ material = "WoodPlanks" }
		)
		p0, p1 = out(counter, 0, 2.1)
		box(
			"counter top",
			p0,
			p1,
			y + 3 + j,
			y + 3.35 + j,
			-deep + 0.5,
			-deep * 0.38,
			{ 232, 224, 208 },
			DECOR
		)
		local c = look.goods[seed % #look.goods + 1]
		p0, p1 = out(counter, 0.4, 1.4)
		box("goods", p0, p1, y + 3.35 + j, y + 4.5 + j, -deep * 0.7, -deep * 0.7 + 1.2, c, DECOR)
	end
	local shelves = sides[2]
	if shelves then
		for row = 0, 1 do
			local at = y + 3.2 + row * 2.6 + j
			local p0, p1 = out(shelves, 0, 0.9)
			box("shelf", p0, p1, at, at + 0.25, -deep + 0.8, -2.5, look.trim, DECOR)
			p0, p1 = out(shelves, 0.05, 0.75)
			for n = 0, if look.sparse then 0 else 1 do
				local from = -deep + 1.3 + n * (deep - 5) / 2 + (row + seed) % 3 * 0.4
				local c = look.goods[(seed + row * 2 + n) % #look.goods + 1]
				box("goods", p0, p1, at + 0.25, at + 1.2 + n * 0.3, from, from + 2.2, c, DECOR)
			end
		end
	elseif counter and not cut("back") then
		box("shelf", mid - 3, mid + 3, y + 5 + j, y + 5.25 + j, -deep, -deep + 0.9, look.trim, DECOR)
		box(
			"goods",
			mid - 2,
			mid + 1,
			y + 5.25 + j,
			y + 6.3 + j,
			-deep + 0.1,
			-deep + 0.8,
			look.goods[seed % 4 + 1],
			DECOR
		)
	end

	-- The doorway, marked for the people who come and go and for the checks. Not seen, not solid.
	local n = Layout.WAY[front.face]
	local mark =
		box("doorway", d0, d1, y, y + 8, -0.4, -0.2, look.trim, { clear = 1, solid = false, shadow = false })
	mark:AddTag("ShopRoom")
	local V = k.V
	local ox, oz = world(front, (d0 + d1) / 2, 3)
	mark:SetAttribute("Street", V.new(ox, y, oz))
	local mx, mz = world(front, mid, -deep / 2)
	mark:SetAttribute("Middle", V.new(mx, y, mz))
	mark:SetAttribute("Level", if y > 1 then "upper" else "under")
	mark:SetAttribute("Out", V.new(n[1], 0, n[2]))
	if room.exit then
		mark:SetAttribute("Exit", V.new(room.exit[1], y, room.exit[2]))
	end
end

-- A closed shutter for a front with no space behind it, or next to nothing to open into.
function Rooms.shutter(
	k: Kit.Kit,
	group: string,
	front: Front,
	a0: number,
	a1: number,
	y: number,
	high: number,
	rgb: Rgb
)
	local function box(name: string, p0, p1, y0, y1, d0, d1, colour: Rgb)
		local r = rect(front, p0, p1, d0, d1)
		k.box(
			group,
			name,
			r[1],
			y0,
			r[2],
			r[3],
			y1,
			r[4],
			colour,
			{ material = "Metal", solid = false, shadow = false }
		)
	end
	local dark = { 62, 66, 76 }
	box("shutter", a0, a1, y - 0.02, y + high, -0.06, 0.3, rgb)
	for row = 1, 3 do
		box("rib", a0 + 0.1, a1 - 0.1, y + row * high / 4, y + row * high / 4 + 0.2, 0.3, 0.42, dark)
	end
	box("shutter box", a0 - 0.25, a1 + 0.25, y + high, y + high + 0.8, -0.07, 0.75, dark)
end

return Rooms
