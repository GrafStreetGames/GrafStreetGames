--!strict
-- The four capture buildings outside the middle. C and A: a straight hall, 122 by 98, a gallery all round. D and E: a
-- curved one with an open hole through two galleries and a bridge. The twins are the same turned by 180 degrees.
local r = require("@lune/roblox")

local Facade = require("./Facade")
local Frame = require("../frame")
local Glass = require("../parts/Glass")
local Lift = require("../parts/Lift")
local Lobby = require("./Lobby")
local RunWall = require("../parts/RunWall")

local V, CF = r.Vector3, r.CFrame

local Halls = {}

type Rgb = { number }

local METAL: Rgb = { 152, 158, 168 }
-- The gallery floors, stairs and parapets of the hall now being built.
local DECK: Rgb, RAIL: Rgb = { 104, 110, 120 }, { 84, 88, 100 }
local SMOOTH = { material = "SmoothPlastic" }
local NEON = { material = "Neon", solid = false, shadow = false }
local DOOR_HIGH = 11

-- A front `wide` across from `low` to `high`, 2 thick, with a darker cap: doors on the floor and windows 12 wide.
-- `doors` are middles along x; a window is { x, sill, head }.
local function front(
	k: any,
	face: any,
	group: string,
	wide: number,
	low: number,
	high: number,
	rgb: Rgb,
	trim: Rgb,
	doors: { number },
	windows: { { number } },
	accent: Rgb,
	inside: Rgb,
	material: string
)
	local put = Facade.put(k, face, group)
	local holes: { { number } } = {}
	for _, x in doors do
		table.insert(holes, { x - 7, low, x + 7, low + DOOR_HIGH })
	end
	for _, w in windows do
		table.insert(holes, { w[1] - 6, w[2], w[1] + 6, w[3] })
	end
	put("cap", -wide / 2, high - 2.5, 0, wide / 2, high, 2, trim)
	high -= 2.5
	-- Cut the wall into columns between the holes' edges, and each column into the pieces left over.
	local edges = { -wide / 2, wide / 2 }
	-- Outside the company's tone, inside the hall's pale stone.
	local function skin(x0: number, y0: number, x1: number, y1: number)
		put("wall", x0, y0, 0, x1, y1, 1.6, rgb)
		put("lining", x0, y0, 1.6, x1, y1, 2, inside, { material = material })
	end
	for _, h in holes do
		for _, x in { h[1], h[3] } do
			if x > -wide / 2 + 0.1 and x < wide / 2 - 0.1 and not table.find(edges, x) then
				table.insert(edges, x)
			end
		end
	end
	table.sort(edges)
	for i = 1, #edges - 1 do
		local x0, x1 = edges[i], edges[i + 1]
		local mid = (x0 + x1) / 2
		local cuts = {}
		for _, h in holes do
			if mid > h[1] and mid < h[3] then
				table.insert(cuts, h)
			end
		end
		table.sort(cuts, function(a, b)
			return a[2] < b[2]
		end)
		local y = low
		for _, h in cuts do
			skin(x0, y, x1, h[2])
			y = math.max(y, h[4])
		end
		skin(x0, y, x1, high)
	end
	for _, w in windows do
		local x, y0, y1 = w[1], w[2], w[3]
		-- Set back into the wall, so the front stays one plane.
		Glass.pane(k, face * CF.new(0, 0, 0.8), x - 6, y0, x + 6, y1)
		put("frame", x - 6, y0 - 0.6, -0.05, x + 6, y0, 0.8, trim)
	end
	for _, x in doors do
		-- A dark surround inside the opening and a thin line of light that finds the door from afar.
		for _, side in { -1, 1 } do
			put(
				"jamb",
				x + side * 7 - (if side > 0 then 0.6 else 0),
				low,
				0.3,
				x + side * 7 + (if side < 0 then 0.6 else 0),
				low + DOOR_HIGH,
				1.7,
				Facade.TONES.coal.deep
			)
		end
		put(
			"recess",
			x - 6.6,
			low + DOOR_HIGH - 0.7,
			0.3,
			x + 6.6,
			low + DOOR_HIGH,
			1.7,
			Facade.TONES.coal.deep
		)
		Facade.neon(k, face, group, x - 6, low + DOOR_HIGH - 0.45, x + 6, low + DOOR_HIGH - 0.27, 0.3, accent)
	end
end

-- A floor slab, 2 thick, its top at y, in the frame's x and z.
local function slab(k: any, frame: any, group: string, x0, z0, x1, z1, y: number)
	local put = Facade.put(k, frame, group)
	put("floor", x0, y - 2, z0, x1, y, z1, DECK, SMOOTH, "normal")
end

local function parapet(k: any, frame: any, group: string, x0, z0, x1, z1, y: number)
	Facade.put(k, frame, group)("parapet", x0, y, z0, x1, y + 3.4, z1, RAIL, SMOOTH, "normal")
end

-- Stairs 10 wide, 14 up over 28, from (x, y, z) going the way of `turn` (degrees: 0 = +z, 90 = +x, -90 = -x).
local function stair(k: any, frame: any, group: string, x, y, z, turn: number)
	Frame.stair(k, frame * CF.new(x, y, z) * CF.Angles(0, math.rad(turn), 0), group, 14, 28, 10, DECK)
end

----------------------------------------------------------------------------------------------------------------------
-- C and A

-- One window at each of `xs`, from `sill` to `head`; `more` is added to the list.
local function row(xs: { number }, sill: number, head: number, more: { { number } }?): { { number } }
	local list = if more then table.clone(more) else {}
	for _, x in xs do
		table.insert(list, { x, sill, head })
	end
	return list
end

local function straight(k: any, lot: any, name: string, seed: number)
	local group = `{lot.id}/1`
	local hall = Lobby.hall(name)
	local style = hall.style
	DECK, RAIL = hall.deck, hall.rail
	local accent = style.accent
	local tone = if lot.up then lot.up.tone else "slate"
	local t = Facade.TONES[tone]
	local w, l = lot.w, lot.l
	local hw, hl = w / 2, l / 2
	-- The frame of the middle of the hall: -z is the street the front faces, +z is away from the plaza.
	local mid = Frame.at(lot.c, lot.a) * CF.new(0, 0, lot.r0 + hl)
	local put = Facade.put(k, mid, group)
	local faces = Facade.faces(mid, w, l)
	-- Front and sides have doors and windows; the far side is one clean wall to run on.
	local lobby = row({ -14, 0, 14 }, 29.5, 40)
	front(
		k,
		faces[1][1],
		group,
		w,
		28,
		57,
		t.trim,
		t.wall,
		{ -30, 30 },
		row({ -46, -14, 0, 14, 46 }, 45, 52, lobby),
		accent,
		style.wall,
		style.wallMaterial
	)
	front(
		k,
		faces[2][1],
		group,
		w,
		28,
		57,
		t.trim,
		t.wall,
		{ -48 },
		row({ -42, -14, 14, 42 }, 47, 52),
		accent,
		style.wall,
		style.wallMaterial
	)
	for i = 3, 4 do
		local ground = row({ -20, 20 }, 29.5, 40)
		front(
			k,
			faces[i][1],
			group,
			l - 4,
			28,
			57,
			t.trim,
			t.wall,
			{ 0 },
			row({ -28, 0, 28 }, 45, 52, ground),
			accent,
			style.wall,
			style.wallMaterial
		)
	end
	RunWall.mark(k, faces[2][1] * CF.new(11, 0, 0), 100, 28)
	-- The point's letter over every door, outside.
	for _, x in { -30, 30 } do
		Facade.letter(k, faces[1][1], group, name, x, 43.5, 7, -0.55, accent)
	end
	Facade.letter(k, faces[2][1], group, name, -48, 42.2, 5, -0.55, accent)
	for i = 3, 4 do
		Facade.letter(k, faces[i][1], group, name, 0, 42.2, 5, -0.55, accent)
	end

	-- A polished floor, and a great square in the company's colour round the point.
	put("floor finish", -hw + 2, 27.98, -hl + 2, hw - 2, 28.036, hl - 2, style.floor, SMOOTH)
	for _, side in { -1, 1 } do
		put("inlay", -30, 27.99, side * 30 - 1, 30, 28.046, side * 30 + 1, style.inlay, SMOOTH)
		put("inlay", side * 30 - 1, 27.99, -29, side * 30 + 1, 28.046, 29, style.inlay, SMOOTH)
		-- And a way in from the two front doors.
		put("inlay", side * 30 - 5, 27.99, -hl + 2, side * 30 + 5, 28.046, -31, style.inlay, SMOOTH)
	end

	-- The gallery: 13 wide all round, its top at 42. A way out of the lift is left open at the back.
	local gx, gz = hw - 13, hl - 13
	-- A dark fascia under the free edge with one thin line that traces it from below.
	for _, side in { -1, 1 } do
		put("fascia", -gx, 39, side * gz - 0.5, gx, 40, side * gz + 0.5, style.stone, SMOOTH)
		put("fascia", side * gx - 0.5, 39, -gz + 0.5, side * gx + 0.5, 40, gz - 0.5, style.stone, SMOOTH)
		put(
			"light",
			-gx + 1,
			39.4,
			side * (gz - 0.6) - 0.1,
			gx - 1,
			39.62,
			side * (gz - 0.6) + 0.1,
			accent,
			NEON
		)
		put(
			"light",
			side * (gx - 0.6) - 0.1,
			39.4,
			-gz + 1,
			side * (gx - 0.6) + 0.1,
			39.62,
			gz - 1,
			accent,
			NEON
		)
	end
	slab(k, mid, group, -hw + 2, -hl + 2, hw - 2, -gz, 42)
	slab(k, mid, group, -hw + 2, gz, -5.5, hl - 2, 42)
	slab(k, mid, group, 5.5, gz, hw - 2, hl - 2, 42)
	slab(k, mid, group, -hw + 2, -gz, -gx, gz, 42)
	slab(k, mid, group, gx, -gz, hw - 2, gz, 42)
	-- Its front edge: a parapet with a gap in the middle of each side to drop through, and one at each stair.
	for _, side in { -1, 1 } do
		local z = side * gz
		parapet(k, mid, group, -gx, math.min(z, z + side), -7, math.max(z, z + side), 42)
		parapet(k, mid, group, 7, math.min(z, z + side), gx, math.max(z, z + side), 42)
		local x = side * gx
		-- The stair on this side lands at z = side * (14 .. 22).
		local a, b = math.min(side * 14, side * 22), math.max(side * 14, side * 22)
		local first, last = math.min(x, x + side), math.max(x, x + side)
		parapet(k, mid, group, first, -gz, last, a, 42)
		parapet(k, mid, group, first, b, last, gz, 42)
		-- Stair and landing: the two are point mirrored.
		stair(k, mid, group, side * (gx - 5), 28, -side * 14, if side > 0 then 0 else 180)
		slab(
			k,
			mid,
			group,
			math.min(side * gx, side * (gx - 10)),
			a,
			math.max(side * gx, side * (gx - 10)),
			b,
			42
		)
	end

	-- The company's one great piece in the middle, four columns round it and two reception desks: all the cover there is.
	Lobby.centre(k, mid * CF.new(0, 28.036, 0), name)
	for _, x in { -27, 27 } do
		for _, z in { -24, 24 } do
			put("column", x - 3.5, 28, z - 3.5, x + 3.5, 54, z + 3.5, style.stone, SMOOTH, "reinforced")
			put(
				"column base",
				x - 3.7,
				28,
				z - 3.7,
				x + 3.7,
				29.2,
				z + 3.7,
				METAL,
				{ material = "Metal" },
				"reinforced"
			)
			Lobby.band(put, x, z, 3.5, 39.4, accent)
		end
	end
	for _, side in { -1, 1 } do
		Lobby.desk(put, side * 18, side * 7, 4, 14, style)
	end

	-- The company's sign, hung over the entrance side: it faces the whole hall.
	Lobby.sign(k, mid * CF.new(0, 0, -gz) * CF.Angles(0, math.pi, 0), group, name, 49.8)
	-- Its back is the first thing seen from the front doors: the point's letter there.
	Facade.letter(k, mid * CF.new(0, 0, -gz), group, name, 0, 49.8, 7, -1, accent)

	-- The lift in the back aisle, from the hall to the gallery.
	Lift.put(k, mid * CF.new(0, 0, gz), {
		name = lot.id,
		stops = {
			{ y = 28, name = "Hall", doors = { "front" } },
			{ y = 42, name = "Gallery", doors = { "front" } },
		},
	})
	for _, side in { -1, 1 } do
		put(
			"shaft wall",
			side * 5.5 - 0.5,
			28,
			gz,
			side * 5.5 + 0.5,
			54,
			hl - 2,
			style.stone,
			SMOOTH,
			"reinforced"
		)
	end

	-- Roof with a hatch in one corner, and the lamps under it.
	local hx, hz = hw - 9, hl - 9
	local wood = SMOOTH
	put("roof", -hw + 2, 54, -hl + 2, hx - 5, 57, hl - 2, style.ceiling, wood)
	put("roof", hx + 5, 54, -hl + 2, hw - 2, 57, hl - 2, style.ceiling, wood)
	put("roof", hx - 5, 54, -hl + 2, hx + 5, 57, -hz - 5, style.ceiling, wood)
	put("roof", hx - 5, 54, -hz + 5, hx + 5, 57, hl - 2, style.ceiling, wood)
	-- Pools of light on the point, weaker lamps round the edges.
	for _, x in { -14, 14 } do
		for _, z in { -14, 14 } do
			Lobby.lamp(k, mid, name, x, 54, z, 3, 44, 1.2, 8)
		end
	end
	for _, x in { -36, 36 } do
		for _, z in { -18, 18 } do
			Lobby.lamp(k, mid, name, x, 54, z, 2.4, 40, 0.7, 8)
		end
	end
	for _, x in { -42, -14, 14, 42 } do
		for _, z in { -gz - 6, gz + 6 } do
			Lobby.lamp(k, mid, name, x, 40, z, 2, 24, 0.6, 1.2)
		end
	end
	for _, x in { -gx - 6, gx + 6 } do
		for _, z in { -17, 17 } do
			Lobby.lamp(k, mid, name, x, 40, z, 2, 24, 0.6, 1.2)
			Lobby.lamp(k, mid, name, x, 54, z, 2, 24, 0.5)
		end
	end

	-- The letter again inside, on the gallery's parapet on all four sides: whichever door one comes in by, one faces
	-- it under no ceiling.
	for _, side in { -1, 1 } do
		local long = mid * CF.new(0, 0, side * gz) * CF.Angles(0, if side > 0 then 0 else math.pi, 0)
		for _, x in { -20, 20 } do
			Facade.letter(k, long, group, name, x, 42.6, 10, -0.65, accent)
		end
		local short = mid * CF.new(side * gx, 0, 0) * CF.Angles(0, side * math.pi / 2, 0)
		-- Clear of the stair's landing.
		Facade.letter(k, short, group, name, side * 9, 42.6, 10, -0.65, accent)
	end

	-- The tower stands back from the roof's edge, so that the roof is a ledge to fight on.
	if lot.up then
		local up = lot.up
		if up.top > 100 then
			local back = mid * CF.new(0, 0, 6)
			Facade.tower(k, group, back, w - 36, l - 40, 57, up, seed)
			local face = back * CF.new(0, 0, -(l - 40) / 2)
			Facade.letter(k, face, group, name, 0, math.min(up.top, 120) - 18, 22, -0.8, accent)
		end
	end
end

----------------------------------------------------------------------------------------------------------------------
-- D and E

local function arc(k: any, lot: any, name: string, seed: number)
	local hall = Lobby.hall(name)
	local style = hall.style
	DECK, RAIL = hall.deck, hall.rail
	local accent = style.accent
	local tone = if lot.up then lot.up.tone else "slate"
	local t = Facade.TONES[tone]
	local r0, r1, n, step = lot.r0, lot.r1, lot.n, lot.step
	local h0, h1 = lot.hole[1], lot.hole[2]

	-- Ground doors: the front street's in pieces 2 and 4, the back street's in 1, 3 and 5.
	for i = 1, n do
		local group = `{lot.id}/{i}`
		for _, side in { "in", "out" } do
			local face = Frame.piece(lot, i, side, 0)
			local wide = Frame.chord(if side == "in" then r0 else r1, step)
			local door = if side == "in" then i % 2 == 0 else i % 2 == 1
			local windows = row({ 0 }, 46, 53, row({ 0 }, 61, 79))
			if not door then
				table.insert(windows, { 0, 29.5, 40 })
			end
			front(
				k,
				face,
				group,
				wide,
				28,
				84,
				t.trim,
				t.wall,
				if door then { 0 } else {},
				windows,
				accent,
				style.wall,
				style.wallMaterial
			)
			if door then
				Facade.letter(k, face, group, name, 0, 42.5, 6, -0.55, accent)
			end
		end

		-- Ring-sector floors: bands no deeper than 20, each as wide as its far edge.
		local frame = Frame.at(lot.c, lot.a0 + (i - 0.5) * step)
		local put = Facade.put(k, frame, group)
		local function band(z0: number, z1: number, y: number, hx: number?)
			local count = math.ceil((z1 - z0) / 20)
			for j = 1, count do
				local a, b = z0 + (z1 - z0) * (j - 1) / count, z0 + (z1 - z0) * j / count
				local half = Frame.chord(b, step) / 2
				if hx then
					slab(k, frame, group, -half, a, -hx, b, y)
					slab(k, frame, group, hx, a, half, b, y)
				else
					slab(k, frame, group, -half, a, half, b, y)
				end
			end
		end
		local function edge(z: number, way: number, y: number, gap: boolean)
			local half = Frame.chord(z, step) / 2
			local a, b = math.min(z, z + way), math.max(z, z + way)
			if gap then
				parapet(k, frame, group, -half, a, -6, b, y)
				parapet(k, frame, group, 6, a, half, b, y)
			else
				parapet(k, frame, group, -half, a, half, b, y)
			end
		end
		for j = 1, 5 do
			local a, b = r0 + 2 + (r1 - r0 - 4) * (j - 1) / 5, r0 + 2 + (r1 - r0 - 4) * j / 5
			local half = Frame.chord(a, step) / 2
			put("floor finish", -half, 27.98, a, half, 28.036, b, style.floor, SMOOTH)
		end
		local ending = i == 1 or i == n
		for _, y in { 42, 56 } do
			if not ending then
				band(r0 + 2, h0, y)
				if i == 2 then
					band(h1, r1 - 13, y)
					band(r1 - 13, r1 - 2, y, 5.5)
				else
					band(h1, r1 - 2, y)
				end
				edge(h0, -1, y, i == 3 or y == 42)
				edge(h1, 1, y, i == 3 or y == 42)
			elseif y == 42 then
				band(r0 + 2, r1 - 2, y)
			else
				-- The room at each end has a stair up in its middle.
				band(r0 + 2, r0 + 36, y)
				band(r0 + 64, r1 - 2, y)
				band(r0 + 36, r0 + 64, y, 5)
				for _, x in { -5.6, 5 } do
					parapet(k, frame, group, x, r0 + 36, x + 0.6, r0 + 58, y)
				end
				stair(k, frame, group, 0, 42, r0 + 36, 0)
			end
		end
		-- The roof over everything, and lamps.
		for j = 1, 5 do
			local a, b = r0 + 2 + (r1 - r0 - 4) * (j - 1) / 5, r0 + 2 + (r1 - r0 - 4) * j / 5
			local half = Frame.chord(b, step) / 2
			put("roof", -half, 84, a, half, 87, b, style.ceiling, SMOOTH)
		end
		if i == 2 then
			-- The lift against the back street's wall, to both galleries.
			local doors = { "front" }
			Lift.put(k, frame * CF.new(0, 0, r1 - 13), {
				name = lot.id,
				stops = {
					{ y = 28, name = "Hall", doors = doors },
					{ y = 42, name = "Gallery", doors = doors },
					{ y = 56, name = "Upper gallery", doors = doors },
				},
				accent = accent,
			})
			for _, x in { -6, 6 } do
				put(
					"shaft wall",
					x - 0.5,
					28,
					r1 - 13,
					x + 0.5,
					68,
					r1 - 2,
					style.stone,
					SMOOTH,
					"reinforced"
				)
			end
		end
		for _, z in if i == 2 then { r0 + 9 } else { r0 + 9, r1 - 9 } do
			Lobby.lamp(k, frame, name, 0, 40, z, 2.4, 24, 0.6)
			Lobby.lamp(k, frame, name, 0, 54, z, 2.4, 24, 0.5)
		end
		-- Great lamps hung low into the open hall, and a few under the roof for the bridge and galleries.
		for _, z in { h0 + 17, h1 - 17 } do
			Lobby.lamp(
				k,
				frame,
				name,
				-- Off the middle where a letter is on the gallery's edge behind.
				if i == 3 then 10 elseif i == 2 then -10 elseif i == 4 then 10 else 0,
				84,
				z,
				3,
				56,
				if i == 1 or i == 5 then 0.6 else 1.2,
				-- Higher over the middle: the company's sign hangs under the bridge there.
				if i == 3 then 24 else 37
			)
		end
		-- The letter on the upper gallery's edge, facing across the hall: every door looks at one.
		if i == 2 or i == 4 then
			Facade.letter(k, frame * CF.new(0, 0, h1), group, name, 0, 50, 10, -0.6, accent)
			Facade.letter(
				k,
				frame * CF.new(0, 0, h0) * CF.Angles(0, math.pi, 0),
				group,
				name,
				0,
				50,
				10,
				-0.6,
				accent
			)
		end

		if i == 2 or i == 4 then
			-- Stair from the floor to the first gallery, along the far edge of the hole towards the end room.
			local way = if i == 2 then 90 else -90
			local x = if i == 2 then -14 else 14
			local half = Frame.chord(h1, step) / 2
			stair(k, frame, group, x, 28, h1 - 5.5, way)
			if half > 14 then
				local a, b = (if i == 2 then 14 else -half), (if i == 2 then half else -14)
				slab(k, frame, group, a, h1 - 11, b, h1, 42)
			end
			for _, z in { h0 + 4, h1 - 22 } do
				local x = if i == 2 then -10 else 10
				put("column", x - 3, 28, z - 3, x + 3, 84, z + 3, style.stone, SMOOTH, "reinforced")
				Lobby.band(put, x, z, 3, 55.2, accent)
			end
		end
		if i == 3 then
			-- The company's sign under each end of the bridge.
			Lobby.sign(k, frame * CF.new(0, 0, h1 - 0.4), group, name, 49.8)
			Lobby.sign(k, frame * CF.new(0, 0, h0 + 0.4) * CF.Angles(0, math.pi, 0), group, name, 49.8)
			local half = 5
			put("bridge", -half, 54, h0, half, 56, h1, style.stone, SMOOTH, "normal")
			for _, x in { -half - 0.1, half } do
				put("light", x, 54.6, h0 + 1, x + 0.1, 54.82, h1 - 1, accent, NEON)
			end
			for _, x in { -half, half - 0.8 } do
				parapet(k, frame, group, x, h0, x + 0.8, h1, 56)
			end
			local middle = (h0 + h1) / 2
			Lobby.centre(k, frame * CF.new(0, 28.036, middle), name)
			for _, side in { -1, 1 } do
				Lobby.desk(put, 0, middle + side * 18, 18, 4, style)
			end
		end
	end

	-- The two ends: flat walls to run on.
	for side, angle in { lot.a0, lot.a0 + n * step } do
		local turn = if side == 1 then -math.pi / 2 else math.pi / 2
		local face = Frame.at(lot.c, angle) * CF.new(0, 0, (r0 + r1) / 2) * CF.Angles(0, turn, 0)
		local group = `{lot.id}/{if side == 1 then 1 else n}`
		local windows = row({ -26, 0, 26 }, 61, 79)
		front(
			k,
			face,
			group,
			r1 - r0 - 4,
			28,
			84,
			t.trim,
			t.wall,
			{},
			windows,
			accent,
			style.wall,
			style.wallMaterial
		)
		RunWall.mark(k, face, r1 - r0 - 12, 28)
	end

	-- The tower over the middle pieces, stood back, with the point's letter towards the plaza.
	if lot.up and lot.up.top > 130 then
		local frame = Frame.at(lot.c, lot.a0 + n * step / 2)
		local mid = frame * CF.new(0, 0, (r0 + r1) / 2)
		local w, l = Frame.chord(r0 + 18, step) * 3, r1 - r0 - 36
		Facade.tower(k, `{lot.id}/{math.ceil(n / 2)}`, mid, w, l, 87, lot.up, seed)
		-- Both street sides: the plaza lies on one of them for one twin and on the other for the other.
		for _, face in { mid * CF.new(0, 0, -l / 2), mid * CF.new(0, 0, l / 2) * CF.Angles(0, math.pi, 0) } do
			Facade.letter(k, face, `{lot.id}/{math.ceil(n / 2)}`, name, 0, 116, 20, -0.8, accent)
		end
	end
end

-- The point that stands in this lot: C and D are the north copies, their twins A and E.
function Halls.build(k: any, lot: any, seed: number)
	local names: { [string]: string } = { C = "C", Ct = "A", D = "D", Dt = "E" }
	local name = names[lot.id]
	assert(name, `no point in {lot.id}`)
	if lot.kind == "arc" then
		arc(k, lot, name, seed)
	else
		straight(k, lot, name, seed)
	end
end

return Halls
