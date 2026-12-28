--!strict
-- Walk-in shop rooms of both levels: where one fits into a building, how it gets a second way out, what the solid
-- body keeps around it, and the little that stands inside. Not a unit: units.luau does not list it.
local Inside = require("./Inside")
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
	kind: string, -- a name of Inside.kinds
	trim: Rgb,
}

local GLOW = { material = "Neon", solid = false, shadow = false }
local DECOR = { solid = false, shadow = false }

-- Where the doorway of a room lies along its wall: the same seed as for Rooms.build.
function Rooms.doorway(room: Room, seed: number): (number, number)
	local j = (seed % 7) * 0.006
	local d0 = if seed % 2 == 0 then room.a0 + 0.5 + j else room.a1 - 0.5 - DOOR - j
	return d0, d0 + DOOR
end

function Rooms.kind(name: string): Inside.Kind
	for _, kind in Inside.kinds do
		if kind.name == name then
			return kind
		end
	end
	error(`no shop kind {name}`)
end

-- The passage floors laid so far, by unit.
local laid: { [any]: { { rect: Rect, floor: number, lift: number } } } = {}

-- Floor, front with its doorway and glass, lamp, painted walls and ceiling, and the props of its kind.
function Rooms.build(k: Kit.Kit, room: Room, look: Look, seed: number)
	local front, a0, a1, deep = room.front, room.a0, room.a1, room.depth
	local y, top = look.floor, look.ceiling
	local j = (seed % 7) * 0.006
	local kind = Rooms.kind(look.kind)
	local n = Layout.WAY[front.face]
	local alongX = n[1] == 0 -- the front runs along x
	local function box(name: string, p0, p1, y0, y1, d0, d1, rgb, o: any): any
		local r = rect(front, p0, p1, d0, d1)
		return k.box(look.group, name, r[1], y0, r[2], r[3], y1, r[4], rgb, o)
	end
	local floor = { material = kind.material, shadow = false }
	local holder: any = k.unit:FindFirstChild("Panes")
	if not holder then
		holder = k.I.new("Folder")
		holder.Name = "Panes"
		holder.Parent = k.unit
	end

	local ground = box("shop floor", a0, a1, y - 0.2, y + 0.02, -deep, 0, kind.floor, floor)
	Inside.floor(k, ground, kind, a1 - a0, deep, alongX)
	for _, p in room.passages do
		-- One floor per passage, also when two rooms share it. Where two passages cross, the later one lies a little
		-- higher. Remembered here and not on the model: attribute names built from positions are dropped by the engine.
		local lift, done = 0, false
		for _, q in laid[k.unit] or {} do
			if q.floor == y and q.rect[1] == p[1] and q.rect[2] == p[2] then
				done = true
			elseif q.floor == y and meets(p, q.rect, 0) then
				lift = math.max(lift, q.lift + 0.025)
			end
		end
		if not done then
			laid[k.unit] = laid[k.unit] or {}
			table.insert(laid[k.unit], { rect = p, floor = y, lift = lift })
			k.box(
				look.group,
				"shop passage",
				p[1],
				y - 0.2,
				p[2],
				p[3],
				y + 0.03 + lift,
				p[4],
				kind.floor,
				floor
			)
		end
	end

	-- The front.
	local left = seed % 2 == 0
	local d0, d1 = Rooms.doorway(room, seed)
	local w0, w1 = if left then d1 + 0.5 else a0 + 0.02, if left then a1 - 0.02 else d0 - 0.5
	local function pane(p0, p1, y0, y1)
		-- Not Glass material: it would hide the painted walls and boards behind it.
		local glass = { material = "SmoothPlastic", clear = 0.82, shadow = false }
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

	-- The walls: `u` runs along a wall, `t` out from it into the room.
	-- A prop that would stand in the way through a passage is left out.
	local function stands(made: any): any
		local p, size = made.CFrame.Position, made.Size
		for _, lane in room.passages do
			local alongLane = math.abs(lane[4] - lane[2] - DOOR) < 0.1 -- a passage is DOOR wide, and may be short
			local x, z = if alongLane then 2 else 0.2, if alongLane then 0.2 else 2
			if
				p.Y - size.Y / 2 < y + 8
				and p.X + size.X / 2 > lane[1] - x
				and p.X - size.X / 2 < lane[3] + x
				and p.Z + size.Z / 2 > lane[2] - z
				and p.Z - size.Z / 2 < lane[4] + z
			then
				made.Parent = nil
				break
			end
		end
		return made
	end
	local function put(name, wall: Inside.Wall, u0, u1, y0, y1, t0, t1, rgb, o: any): any
		if wall == "back" then
			return box(name, u0, u1, y0, y1, -deep + t0, -deep + t1, rgb, o)
		elseif wall == "low" then
			return box(name, a0 + t0, a0 + t1, y0, y1, u0, u1, rgb, o)
		end
		return box(name, a1 - t1, a1 - t0, y0, y1, u0, u1, rgb, o)
	end
	local function place(name, wall: Inside.Wall, u0, u1, y0, y1, t0, t1, rgb, o: any): any
		local made = put(name, wall, u0, u1, y0, y1, t0, t1, rgb, o)
		return if name == "shop wall" then made else stands(made)
	end
	local along = if alongX then { "Right", "Left" } else { "Back", "Front" } -- towards more and less of `a`
	local out = if n[1] > 0 then "Right" elseif n[1] < 0 then "Left" elseif n[2] > 0 then "Back" else "Front"
	local function face(wall: Inside.Wall): string
		return if wall == "back" then out elseif wall == "low" then along[1] else along[2]
	end

	-- What the passages leave of each wall.
	local holes: { { number } } = {} -- a from, a to, d from, d to
	for _, p in room.passages do
		local q = if alongX then { p[1], p[3], p[2], p[4] } else { p[2], p[4], p[1], p[3] }
		local c, e = (q[3] - front.at) * (n[1] + n[2]), (q[4] - front.at) * (n[1] + n[2])
		table.insert(holes, { q[1], q[2], math.min(c, e), math.max(c, e) })
	end
	local function free(wall: Inside.Wall): { { number } }
		local back = wall == "back"
		local cuts: { { number } } = {}
		for _, h in holes do
			local hit = if back
				then h[3] < -deep + 2.4 and h[4] > -deep - 0.4
				elseif wall == "low" then h[1] < a0 + 2.4 and h[2] > a0 - 0.4
				else h[2] > a1 - 2.4 and h[1] < a1 + 0.4
			if hit then
				table.insert(cuts, if back then { h[1] - 0.3, h[2] + 0.3 } else { h[3] - 0.3, h[4] + 0.3 })
			end
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local from, to = if back then a0 else -deep, if back then a1 else -0.6
		local found = {}
		for _, c in cuts do
			if c[1] - from > 0.4 then
				table.insert(found, { from, math.min(c[1], to) })
			end
			from = math.max(from, c[2])
		end
		if to - from > 0.4 then
			table.insert(found, { from, to })
		end
		return found
	end

	local spans: { [string]: Inside.Span } = {}
	for _, wall in { "back", "low", "high" } :: { Inside.Wall } do
		local best: Inside.Span? = nil
		for _, stretch in free(wall) do
			local u0, u1 = stretch[1], stretch[2]
			-- The two side walls stop short of the back wall, so that their faces never share a plane.
			local from = if wall ~= "back" and u0 == -deep then u0 + 0.1 else u0
			local panel =
				place("shop wall", wall, from, u1, y + 0.02, top - 0.02, 0, 0.08 + j / 4, kind.wall, DECOR)
			Inside.wall(k, panel, face(wall), kind, u1 - from, top - y)
			-- Room for props: away from the corners and, on the sides, from the front.
			local p0 = u0 + (if wall == "back" then 2.3 else 0.3)
			local p1 = u1 - (if wall == "back" then 2.3 else 1.8)
			if wall == "back" and u1 < a1 then
				p1 = u1 - 0.2
			end
			if wall == "back" and u0 > a0 then
				p0 = u0 + 0.2
			end
			if p1 - p0 > 0 and (not best or p1 - p0 > best[2] - best[1]) then
				best = { p0, p1 }
			end
		end
		if best then
			spans[wall] = best
		end
	end

	local mid = (a0 + a1) / 2
	local roof = box(
		"shop ceiling",
		a0 + 0.1,
		a1 - 0.1,
		top - 0.14,
		top - 0.03,
		-deep + 0.1,
		-0.55,
		kind.ceiling,
		DECOR
	)
	Inside.ceiling(k, roof, kind, a1 - a0, deep, alongX)
	box(
		"shop lamp",
		mid - 2.5,
		mid + 2.5,
		top - 0.32 - j,
		top - 0.14,
		-deep / 2 - 0.3,
		-deep / 2 + 0.3,
		kind.lamp,
		GLOW
	)

	Inside.furnish(k, { place = place, face = face, y = y, seed = seed }, kind, spans)

	-- The doorway, marked for the people who come and go and for the checks. Not seen, not solid.
	local mark =
		box("doorway", d0, d1, y, y + 8, -0.4, -0.2, look.trim, { clear = 1, solid = false, shadow = false })
	mark:AddTag("ShopRoom")
	local V = k.V
	local ox, oz = world(front, (d0 + d1) / 2, 3)
	mark:SetAttribute("Kind", look.kind)
	mark:SetAttribute("Street", V.new(ox, y, oz))
	local mx, mz = world(front, mid, -deep / 2)
	mark:SetAttribute("Middle", V.new(mx, y, mz))
	mark:SetAttribute("Level", if y > 1 then "upper" else "under")
	mark:SetAttribute("Out", V.new(n[1], 0, n[2]))
	if room.exit then
		mark:SetAttribute("Exit", V.new(room.exit[1], y, room.exit[2]))
	end
end

-- A closed shutter for a front with no space behind it, or next to nothing to open into: ribs, guide tracks, a handle,
-- and by the seed a grille, a poster or pipes.
function Rooms.shutter(
	k: Kit.Kit,
	group: string,
	front: Front,
	a0: number,
	a1: number,
	y: number,
	high: number,
	rgb: Rgb,
	seed: number
)
	local function box(name: string, p0, p1, y0, y1, d0, d1, colour: Rgb): any
		local r = rect(front, p0, p1, d0, d1)
		return k.box(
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
	local n = Layout.WAY[front.face]
	local out = if n[1] > 0 then "Right" elseif n[1] < 0 then "Left" elseif n[2] > 0 then "Back" else "Front"
	local dark = { 46, 50, 60 }
	local wide = a1 - a0
	local j = (seed % 5) * 0.005
	local slats = box("shutter", a0, a1, y - 0.02, y + high, -0.06, 0.3 + j, rgb)
	-- The slats, drawn: a shadow line and a lit edge each.
	local gui = Inside.paint(k, slats, out, wide, high, 1)
	Inside.rect(k, gui, 0, 0, 1, 1, rgb)
	for row = 0, math.floor(high / 0.62) - 1 do
		local at = row * 0.62 / high
		Inside.rect(k, gui, 0, at, 1, 0.14 / high, Inside.mix(rgb, { 0, 0, 0 }, 0.45))
		Inside.rect(k, gui, 0, at + 0.14 / high, 1, 0.09 / high, Inside.mix(rgb, { 255, 255, 255 }, 0.22))
	end
	-- The bottom bar and its handle.
	Inside.rect(k, gui, 0, 1 - 0.65 / high, 1, 0.4 / high, dark)
	Inside.rect(k, gui, 0.46, 1 - 0.55 / high, 0.08, 0.18 / high, { 190, 194, 204 })
	for _, u in { a0 - 0.05, a1 - 0.3 } do
		box("track", u, u + 0.35, y - 0.03, y + high, -0.08, 0.63 + j, dark)
	end
	box("shutter box", a0 - 0.25, a1 + 0.25, y + high, y + high + 0.8, -0.07, 0.75 + j, dark)
	local mid = (a0 + a1) / 2
	local look = seed % 3
	if look == 0 and wide > 5 then
		-- A poster: a shape and bars, no words.
		local p0 = mid - 1.6 + (seed % 2) * 0.8
		local sheet = box("poster", p0, p0 + 3, y + 2.2, y + 6, 0.3, 0.4 + j, { 224, 214, 190 })
		local art = Inside.paint(k, sheet, out, 3, 3.8, 1)
		local accent = { { 206, 80, 56 }, { 40, 130, 140 }, { 214, 150, 40 } }
		local pick = accent[seed // 3 % 3 + 1]
		Inside.rect(k, art, 0, 0, 1, 1, { 224, 214, 190 })
		local disc = Inside.rect(k, art, 0.18, 0.08, 0.64, 0.5, pick)
		k.effect(disc, "UICorner", { CornerRadius = k.r.UDim.new(if seed % 2 == 0 then 0.5 else 0.08, 0) })
		for row, w in { 0.76, 0.5, 0.64 } do
			Inside.rect(k, art, 0.12, 0.6 + row * 0.1, w, 0.055, { 44, 44, 52 })
		end
	elseif look == 1 then
		-- A folding grille in front.
		local bars = math.min(math.floor(wide / 2), 5)
		for i = 1, bars do
			local u = a0 + i * wide / (bars + 1)
			box("grille", u - 0.08, u + 0.08, y + 0.65, y + 5.4, 0.52, 0.66, { 30, 32, 40 })
		end
		for _, at in { 5.2 } do
			box("grille rail", a0 + 0.3, a1 - 0.3, y + at + 0.04, y + at + 0.27, 0.6, 0.76, { 30, 32, 40 })
		end
	else
		-- Pipes up one side, with a valve box.
		local u = if seed % 2 == 0 then a0 + 0.8 else a1 - 1.7
		box("pipe", u, u + 0.3, y - 0.01, y + high, 0.3, 0.68, { 128, 92, 70 })
		box("pipe", u + 0.55, u + 0.8, y - 0.02, y + high, 0.3, 0.6, { 96, 104, 116 })
		box("valve box", u - 0.2, u + 1.1, y + 2.6 + j, y + 3.9, 0.3, 0.85, { 74, 80, 92 })
	end
end

return Rooms
