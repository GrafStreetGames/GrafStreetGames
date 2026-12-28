--!strict
-- The four capture buildings outside the middle. C and A: a straight hall, 122 by 98, a gallery all round. D and E: a
-- curved one with an open hole through two galleries and a bridge. The twins are the same turned by 180 degrees.
local r = require("@lune/roblox")

local Facade = require("./Facade")
local Frame = require("../frame")
local Glass = require("../parts/Glass")
local Lift = require("../parts/Lift")
local RunWall = require("../parts/RunWall")

local V, CF = r.Vector3, r.CFrame

local Halls = {}

type Rgb = { number }

local INNER: Rgb, FLOOR: Rgb, INLAY: Rgb = { 92, 96, 108 }, { 128, 124, 116 }, { 92, 88, 84 }
local STONE: Rgb, METAL: Rgb, CEIL: Rgb = { 92, 94, 106 }, { 152, 158, 168 }, { 78, 68, 62 }
local SMOOTH = { material = "SmoothPlastic" }
local NEON = { material = "Neon", solid = false, shadow = false }
local DOOR_HIGH = 11

-- What each building is told apart by.
local ACCENT: { [string]: Rgb } = {
	C = { 40, 200, 240 },
	A = { 255, 150, 30 },
	D = { 80, 220, 150 },
	E = { 255, 196, 60 },
}

local function lamp(
	k: any,
	frame: any,
	group: string,
	x: number,
	y: number,
	z: number,
	range: number,
	bright: number
)
	local put = Facade.put(k, frame, group)
	put(
		"lamp tray",
		x - 3.4,
		y - 0.4,
		z - 3.4,
		x + 3.4,
		y,
		z + 3.4,
		METAL,
		{ material = "Metal", solid = false }
	)
	local face = put("lamp", x - 2.8, y - 0.6, z - 2.8, x + 2.8, y - 0.4, z + 2.8, Facade.WARM, NEON)
	k.light(face, Facade.WARM, range, bright)
end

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
	accent: Rgb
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
			put("wall", x0, y, 0, x1, h[2], 2, rgb)
			y = math.max(y, h[4])
		end
		put("wall", x0, y, 0, x1, high, 2, rgb)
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
		Facade.tube(
			k,
			face,
			group,
			x - 6.4,
			low + DOOR_HIGH - 0.35,
			x + 6.4,
			low + DOOR_HIGH - 0.1,
			0.5,
			accent
		)
	end
end

-- A floor slab, 2 thick, its top at y, in the frame's x and z.
local function slab(k: any, frame: any, group: string, x0, z0, x1, z1, y: number)
	local put = Facade.put(k, frame, group)
	put("floor", x0, y - 2, z0, x1, y, z1, INLAY, SMOOTH, "normal")
end

local function parapet(k: any, frame: any, group: string, x0, z0, x1, z1, y: number)
	Facade.put(k, frame, group)("parapet", x0, y, z0, x1, y + 3.4, z1, STONE, SMOOTH, "normal")
end

-- Stairs 10 wide, 14 up over 28, from (x, y, z) going the way of `turn` (degrees: 0 = +z, 90 = +x, -90 = -x).
local function stair(k: any, frame: any, group: string, x, y, z, turn: number)
	Frame.stair(k, frame * CF.new(x, y, z) * CF.Angles(0, math.rad(turn), 0), group, 14, 28, 10, FLOOR)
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
	local accent = ACCENT[name]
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
		accent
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
		accent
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
			accent
		)
	end
	RunWall.mark(k, faces[2][1] * CF.new(11, 0, 0), 100, 28)
	for _, x in { -30, 30 } do
		Facade.letter(k, faces[1][1], group, name, x, 43.5, 7, -0.55)
	end

	-- The floor: a quiet inlay round the ring.
	for _, side in { -1, 1 } do
		put("inlay", -30, 28, side * 30 - 1, 30, 28.04, side * 30 + 1, INNER, SMOOTH)
		put("inlay", side * 30 - 1, 28, -29, side * 30 + 1, 28.04, 29, INNER, SMOOTH)
	end

	-- The gallery: 13 wide all round, its top at 42. A way out of the lift is left open at the back.
	local gx, gz = hw - 13, hl - 13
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

	-- Four great columns round the point, outside the ring, and two counters inside it.
	for _, x in { -27, 27 } do
		for _, z in { -24, 24 } do
			put("column", x - 3.5, 28, z - 3.5, x + 3.5, 54, z + 3.5, STONE, SMOOTH, "reinforced")
			put("column band", x - 3.7, 39.6, z - 3.7, x + 3.7, 40, z + 3.7, accent, NEON)
		end
	end
	for _, side in { -1, 1 } do
		put(
			"counter",
			side * 14 - 2,
			28,
			side * 6 - 8,
			side * 14 + 2,
			31.6,
			side * 6 + 8,
			STONE,
			SMOOTH,
			"normal"
		)
		put(
			"counter top",
			side * 14 - 2.2,
			31.6,
			side * 6 - 8.2,
			side * 14 + 2.2,
			32,
			side * 6 + 8.2,
			METAL,
			{ material = "Metal" },
			"normal"
		)
	end

	-- The lift in the back aisle: its doors on both floors, the car comes later.
	local shaft = mid * CF.new(0, 0, gz)
	Lift.stub(k, shaft, { 42 })
	Facade.put(k, shaft, group)(
		"lift door_greybox",
		-4,
		28,
		-0.2,
		-0.05,
		37,
		0.6,
		METAL,
		{ material = "Metal" }
	)
	Facade.put(k, shaft, group)(
		"lift door_greybox",
		0.05,
		28,
		-0.2,
		4,
		37,
		0.6,
		METAL,
		{ material = "Metal" }
	)
	for _, side in { -1, 1 } do
		put("shaft wall", side * 5.5 - 0.5, 28, gz, side * 5.5 + 0.5, 54, hl - 2, STONE, SMOOTH, "reinforced")
	end

	-- Roof with a hatch in one corner, and the lamps under it.
	local hx, hz = hw - 9, hl - 9
	put("roof", -hw + 2, 54, -hl + 2, hx - 5, 57, hl - 2, CEIL, SMOOTH)
	put("roof", hx + 5, 54, -hl + 2, hw - 2, 57, hl - 2, CEIL, SMOOTH)
	put("roof", hx - 5, 54, -hl + 2, hx + 5, 57, -hz - 5, CEIL, SMOOTH)
	put("roof", hx - 5, 54, -hz + 5, hx + 5, 57, hl - 2, CEIL, SMOOTH)
	for _, x in { -36, 0, 36 } do
		for _, z in { -20, 20 } do
			put(
				"lamp rod",
				x - 0.2,
				50,
				z - 0.2,
				x + 0.2,
				54,
				z + 0.2,
				METAL,
				{ material = "Metal", solid = false }
			)
			lamp(k, mid, group, x, 50, z, 46, 1.3)
		end
	end
	for _, x in { -40, 40 } do
		for _, z in { -hl + 8, hl - 8 } do
			lamp(k, mid, group, x, 40, z, 24, 0.9)
		end
	end

	-- The tower stands back from the roof's edge, so that the roof is a ledge to fight on.
	if lot.up then
		local up = lot.up
		if up.top > 100 then
			local back = mid * CF.new(0, 0, 6)
			Facade.tower(k, group, back, w - 36, l - 40, 57, up, seed)
			local face = back * CF.new(0, 0, -(l - 40) / 2)
			Facade.letter(k, face, group, name, 0, math.min(up.top, 120) - 18, 22, -0.8)
		end
	end
end

----------------------------------------------------------------------------------------------------------------------
-- D and E

local function arc(k: any, lot: any, name: string, seed: number)
	local accent = ACCENT[name]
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
			front(k, face, group, wide, 28, 84, t.trim, t.wall, if door then { 0 } else {}, windows, accent)
			if door then
				Facade.letter(k, face, group, name, 0, 42.5, 6, -0.55)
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
			put("floor finish", -half, 28, a, half, 28.04, b, FLOOR, SMOOTH)
		end
		local ending = i == 1 or i == n
		for _, y in { 42, 56 } do
			if not ending then
				band(r0 + 2, h0, y)
				band(h1, r1 - 2, y)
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
			put("roof", -half, 84, a, half, 87, b, CEIL, SMOOTH)
		end
		if i == 2 then
			-- A lift that is not there yet: a closed shaft against the back wall, its doors on all three floors.
			local shaft = Facade.put(k, frame, group)
			local z0 = r1 - 13
			for _, x in { -6.5, 5.5 } do
				shaft("shaft wall_greybox", x, 28, z0, x + 1, 82, r1 - 2, STONE, SMOOTH, "reinforced")
			end
			for _, y in { 28, 42, 56 } do
				for _, x in { -4, 0.05 } do
					shaft(
						"lift door_greybox",
						x,
						y,
						z0,
						x + 3.95,
						y + 9,
						z0 + 0.8,
						METAL,
						{ material = "Metal" }
					)
				end
				for _, x in { -5.5, 4 } do
					shaft(
						"shaft front_greybox",
						x,
						y,
						z0,
						x + 1.5,
						y + 9,
						z0 + 1,
						STONE,
						SMOOTH,
						"reinforced"
					)
				end
				local top = if y == 56 then 82 else y + 12
				shaft("shaft front_greybox", -5.5, y + 9, z0, 5.5, top, z0 + 1, STONE, SMOOTH, "reinforced")
			end
		end
		for _, z in if i == 2 then { r0 + 9 } else { r0 + 9, r1 - 9 } do
			lamp(k, frame, group, 0, 40, z, 26, 1)
			if i % 2 == 1 then
				lamp(k, frame, group, 0, 54, z, 26, 0.8)
			end
		end
		if i == 2 or i == 4 then
			for _, z in { h0 + 14, h1 - 14 } do
				lamp(k, frame, group, 0, 84, z, 60, 1.5)
			end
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
				put("column", x - 3, 28, z - 3, x + 3, 84, z + 3, STONE, SMOOTH, "reinforced")
				put("column band", x - 3.2, 55, z - 3.2, x + 3.2, 55.4, z + 3.2, accent, NEON)
			end
		end
		if i == 3 then
			local half = 5
			put("bridge", -half, 54, h0, half, 56, h1, INLAY, SMOOTH, "normal")
			for _, x in { -half, half - 0.8 } do
				parapet(k, frame, group, x, h0, x + 0.8, h1, 56)
			end
			local middle = (h0 + h1) / 2
			for _, side in { -1, 1 } do
				local z = middle + side * 17
				put("counter", -9, 28, z - 2, 9, 31.6, z + 2, STONE, SMOOTH, "normal")
				put(
					"counter top",
					-9.2,
					31.6,
					z - 2.2,
					9.2,
					32,
					z + 2.2,
					METAL,
					{ material = "Metal" },
					"normal"
				)
			end
		end
	end

	-- The two ends: flat walls to run on.
	for side, angle in { lot.a0, lot.a0 + n * step } do
		local turn = if side == 1 then -math.pi / 2 else math.pi / 2
		local face = Frame.at(lot.c, angle) * CF.new(0, 0, (r0 + r1) / 2) * CF.Angles(0, turn, 0)
		local group = `{lot.id}/{if side == 1 then 1 else n}`
		local windows = row({ -26, 0, 26 }, 61, 79)
		front(k, face, group, r1 - r0 - 4, 28, 84, t.trim, t.wall, {}, windows, accent)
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
			Facade.letter(k, face, `{lot.id}/{math.ceil(n / 2)}`, name, 0, 116, 20, -0.8)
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
