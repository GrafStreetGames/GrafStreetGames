--!strict
-- One ring building of the plaza, all of it from its lot. Pieces 2 to 4 hold the company's entrance hall and the
-- floor above (Headquarters kit); the two end pieces are plain rooms on three floors with a way through; above the
-- roof a closed tower. Fronts are flush and depth goes inwards.
--
-- A piece's own frame here (`Frame.piece(lot, i, side, 0)`): z goes into the building from that front, +x is to the
-- left of someone who faces it, y is the world height. A part whose visible face lies `z` deep is as wide as the
-- arc is there, so that joints meet in one line.
local r = require("@lune/roblox")

local Draw = require("../parts/SketchDraw")
local Frame = require("../frame")
local Glass = require("../parts/Glass")
local Headquarters = require("../../city/parts/Headquarters")
local Lift = require("../parts/Lift")
local Look = require("../look")
local Plan = require("../breakable/plan")
local RunWall = require("../parts/RunWall")

local V, CF = r.Vector3, r.CFrame

local Ring = {}

local DEPTH = 76 -- r1 - r0
local HALL_DEPTH = 70
local BOW_IN, BOW_OUT = -3.8, 2.9
local LOW, MID, HIGH, ROOF = 28, 42, 56, 70
local DOOR = 10
local BAY = 14

local FLOOR = { 150, 146, 138 }
local DARK = { 34, 40, 52 }
local WARM = { 255, 214, 160 }
local ROOM = { { 146, 112, 78 }, { 120, 100, 84 }, { 104, 110, 118 }, { 156, 128, 90 } }
local THING = { { 92, 66, 48 }, { 62, 66, 78 }, { 110, 96, 82 } }
local BRIGHT_STONE = { 176, 170, 158 }

local MARKS = {
	ORVANE = { ".###.", "#...#", "#.#.#", "#...#", ".###." },
	TESSUM = { "#####", "..#..", ".###.", "..#..", ".###." },
}
local COMPANY =
	{ R1 = "ORVANE", R2 = "TESSUM", R3 = "ORVANE", R1t = "TESSUM", R2t = "ORVANE", R3t = "TESSUM" }
local CENTRE = { R1 = "ring", R2 = "stack", R3 = "blade", R1t = "stack", R2t = "blade", R3t = "ring" }

-- The sketch's dark tones are black where the low sun does not reach: these keep their edges in the shade.
local TONES: { [string]: Draw.Tone } = {
	slate = { wall = { 98, 104, 118 }, deep = { 40, 46, 58 }, trim = { 132, 136, 146 } },
	coal = { wall = { 90, 90, 100 }, deep = { 36, 38, 46 }, trim = { 120, 120, 130 } },
	teal = { wall = { 102, 128, 136 }, deep = { 38, 52, 62 }, trim = { 136, 160, 166 } },
}

-- The HQ styles a little brighter, so that a player in dark clothes reads against the walls.
local function style(name: string): any
	local s = table.clone(Headquarters.styles[name]) :: any
	for _, key in { "wall", "upper", "floor", "stone" } do
		local c = s[key]
		s[key] = { math.floor(c[1] * 1.25 + 8), math.floor(c[2] * 1.25 + 8), math.floor(c[3] * 1.25 + 8) }
	end
	s.bright *= 1.3
	return s
end

local function random(seed: number): () -> number
	local state = (seed * 7919 + 104729) % 2147483647
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function builder(k: any, lot: any, seed: number)
	local n = lot.n
	local w1 = Frame.chord(lot.r1, lot.step) / 2
	local next01 = random(seed)
	local name = if lot.up then lot.up.tone else "sand"
	local tone = TONES[name] or Draw.TONES[name]

	-- Half the width of a piece at depth z behind a front.
	local function half(side: string, z: number): number
		return Frame.chord(if side == "in" then lot.r0 + z else lot.r1 - z, lot.step) / 2
	end
	-- The x range of a face of piece i at depth z. An end piece reaches to the end of the arc.
	local function span(i: number, side: string, z: number): (number, number)
		local w = half(side, z)
		local x0, x1 = -w, w
		local e = (if i == 1 then 1 elseif i == n then -1 else 0) * (if side == "in" then 1 else -1)
		if e == 1 then
			x1 = math.max(w, w1)
		elseif e == -1 then
			x0 = -math.max(w, w1)
		end
		return x0, x1
	end
	local function face(i: number, side: string): any
		return Frame.piece(lot, i, side, 0)
	end
	local function putter(i: number, side: string): any
		return Frame.put(k, face(i, side), `{lot.id}/{i}`)
	end

	-- A stretch of wall in the front's plane, `deep` thick, from height y0 to y1.
	local function wall(i, side, y0, y1, rgb, deep: number?, z: number?)
		if y1 - y0 < 0.05 then
			return
		end
		local d = z or 0
		local x0, x1 = span(i, side, d)
		putter(i, side)("wall", x0, y0, d, x1, y1, d + (deep or 2), rgb)
	end

	-- A wall with one opening `wide` wide around `at`, from y0 + sill to y0 + head.
	local function holed(i, side, y0, y1, at, wide, sill, head, rgb, deep: number)
		local x0, x1 = span(i, side, 0)
		local put = putter(i, side)
		put("wall", x0, y0, 0, at - wide / 2, y1, deep, rgb)
		put("wall", at + wide / 2, y0, 0, x1, y1, deep, rgb)
		if sill > 0 then
			put("wall", at - wide / 2, y0, 0, at + wide / 2, y0 + sill, deep, rgb)
		end
		if y0 + head < y1 - 0.05 then
			put("wall", at - wide / 2, y0 + head, 0, at + wide / 2, y1, deep, rgb)
		end
	end

	-- A shallow real room behind a window: back wall, sometimes a lamp and a thing or two.
	local function shallow(i, side, at, wide, y0, y1, lit: boolean)
		local put = putter(i, side)
		local back = ROOM[math.floor(next01() * #ROOM) + 1]
		local x0, x1 = at - wide / 2, at + wide / 2
		if not lit then
			put("window", x0, y0, 1.2, x1, y1, 1.6, DARK, { material = "Glass", shine = 0.05 })
			return
		end
		put("window", x0, y0, 0.8, x1, y1, 1, { 170, 196, 210 }, { material = "Glass", clear = 0.75 })
		put("room back", x0, y0, 3.4, x1, y1, 3.8, back, { material = "SmoothPlastic", shadow = false })
		put("room lamp", at - wide * 0.2, y1 - 0.5, 1.6, at + wide * 0.2, y1 - 0.2, 2.6, WARM, {
			material = "Neon",
			solid = false,
			shadow = false,
		})
		local thing = THING[math.floor(next01() * #THING) + 1]
		local u = x0 + 1 + next01() * math.max(0, wide - 7)
		put(
			"room thing",
			u,
			y0,
			2.6,
			u + 2 + next01() * 3,
			y0 + 1.6 + next01() * 3,
			3.4,
			thing,
			{ shadow = false }
		)
	end

	-- One floor of front with a 14 wide window and solid piers.
	local function bay(i, side, y0, y1, rgb, lit: boolean, breakable: boolean)
		local x0, x1 = span(i, side, 0)
		local at = math.clamp(0, x0 + BAY / 2, x1 - BAY / 2)
		local wide = math.min(BAY, x1 - x0 - 8)
		holed(i, side, y0, y1, at, wide, 3, 11, rgb, 2)
		if breakable then
			Glass.pane(k, face(i, side), at - wide / 2, y0 + 3, at + wide / 2, y0 + 11)
		else
			shallow(i, side, at, wide, y0 + 3, y0 + 11, lit)
		end
	end

	return {
		n = n,
		w1 = w1,
		tone = tone,
		next01 = next01,
		half = half,
		span = span,
		face = face,
		putter = putter,
		wall = wall,
		holed = holed,
		shallow = shallow,
		bay = bay,
	}
end

-- The pads of the plan that stand on this lot: nothing of a front may cover them or their backing wall.
local function padOn(layout: any, id: string, side: string): any
	for _, pad in layout.pads("a") do
		if pad.on == id then
			local p = pad.points[1]
			local outer = math.sqrt(p[1] * p[1] + p[2] * p[2]) > 200
			if outer == (side == "out") then
				return pad
			end
		end
	end
	return nil
end

-- The hall of the company, its floor above, and the closed lift.
local function headquarters(k: any, b: any, lot: any)
	local company = (COMPANY :: any)[lot.id]
	local s = style(company)
	local mid = lot.a0 + lot.n * lot.step / 2
	local out = lot.lobby == "out"
	local mark = (MARKS :: any)[company]
	-- A low building keeps this mark as the one over its door (no canopy hangs one before it): it shows its own
	-- company's, in that colour, as its roof sign does.
	if not lot.up then
		local own = Look.companies[Look.lots[lot.id].company :: string]
		mark, s.accent = own.mark, own.tube
	end
	local frame
	if out then
		frame = Frame.at(lot.c, mid) * CF.new(0, 0, lot.r1 - BOW_OUT) * CF.Angles(0, math.pi, 0)
	else
		frame = Frame.at(lot.c, mid) * CF.new(0, 0, lot.r0 + BOW_IN)
	end
	local options = {
		width = 75,
		depth = HALL_DEPTH,
		storeys = 2,
		bow = if out then BOW_OUT else BOW_IN,
		style = s,
		mark = mark,
		frontMark = lot.up ~= nil,
		centrepiece = (CENTRE :: any)[lot.id],
		room = if company == "ORVANE" then "table" else "servers",
		pad = 0,
		slab = false,
	}
	Headquarters.lobby(k, frame * CF.new(0, LOW + 0.04, 0), options)
	Headquarters.floor(k, frame * CF.new(0, HIGH + 0.04, 0), options)
	local coreFront = HALL_DEPTH - 2 - Headquarters.SHAFT - 2
	-- The lift's face stands a hair in front of the core's wall, so that its call panels are seen beside the doors.
	local face = frame * CF.new(0, 0, coreFront - 0.05)
	Lift.clear(k, face)
	Lift.put(k, face, {
		name = lot.id,
		stops = {
			{ y = LOW + 0.04, name = "Lobby", doors = { "front" } },
			{ y = MID + 0.04, name = "Gallery", doors = { "front" } },
			{ y = HIGH + 0.04, name = "Floor", doors = { "front" } },
		},
		accent = s.accent,
	})
	return frame, s
end

-- An end piece: three plain floors, a way through from the plaza to the ring street, stairs along the end wall.
local function endRoom(k: any, b: any, lot: any, i: number)
	local s = if i == 1 then 1 else -1 -- towards the end of the arc, in the "in" frame
	local tone = b.tone
	local group = `{lot.id}/{i}`
	local middle = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step) * CF.new(0, 0, lot.r0)
	local put = Frame.put(k, middle, group)
	local inside = 2
	-- Ground: doors of 10 on both fronts, and a baffle so that no line runs from glass to glass.
	for _, side in { "in", "out" } do
		if Plan.open(lot.id, i, side) then
			continue -- tools/sweep/breakable draws it
		end
		local at = if side == "in" then -3 * s else s
		b.holed(i, side, LOW, MID, at, DOOR, 0, 10, tone.wall, 2)
		-- A lit head inside the opening, so that the way in is seen from across the plaza.
		local lintel = b.putter(i, side)(
			"door light",
			at - DOOR / 2 + 0.6,
			LOW + 9.6,
			0.4,
			at + DOOR / 2 - 0.6,
			LOW + 10,
			0.9,
			WARM,
			{ material = "Neon", solid = false, shadow = false }
		)
		k.light(lintel, WARM, 20, 1.2)
		b.bay(i, side, MID, HIGH, tone.wall, true, side == "in")
		b.bay(i, side, HIGH, ROOF, tone.wall, b.next01() < 0.5, false)
	end
	local edge = b.w1
	-- Under the breakable floor bay it stops at the bay.
	local head = if Plan.floors(lot.id, i) then MID - 1.5 else MID - 1
	put("baffle", s * 4, LOW, 36, -s * (b.half("in", 36) - 0.5), head, 37.5, tone.trim)
	-- End wall inside the slanted head.
	put("end wall", s * (edge - 1), LOW, inside, s * edge, ROOF, DEPTH - inside, tone.trim)
	-- Stairs and the two upper floors with their wells.
	local sx0, sx1 = edge - 10, edge - 1
	local flights = { { y = LOW, z = 8 }, { y = MID, z = 42 } }
	for _, flight in flights do
		Frame.stair(
			k,
			middle * CF.new(s * (sx0 + sx1) / 2, flight.y, flight.z),
			group,
			14,
			26,
			sx1 - sx0,
			FLOOR
		)
	end
	-- The side towards the hall follows the joint, so that no floor pokes through into it.
	local joint = lot.a0 + (if i == 1 then 1 else lot.n - 1) * lot.step
	local edgeways = Frame.put(k, Frame.at(lot.c, joint) * CF.new(0, 0, lot.r0), group)
	local breaks = Plan.floors(lot.id, i)
	-- A breakable face has the frame's floor edge, 4 deep, where these would begin: at the plaza end (`near`) and at
	-- the ring street end (`far`).
	local near = if breaks then 4 else inside
	local far = if breaks or Plan.adopted(lot.id, i) then 4 else inside
	-- The floors stop at the face of a breakable partition, where its own floor edges are.
	local side = if Plan.partition(lot.id) then s * 0.5 else 0
	for f, y in { MID, HIGH } do
		local z0, z1 = flights[f].z, flights[f].z + 26
		local function slab(x0, x1, from, to)
			put("floor", s * x0, y - 1.5, from, s * x1, y, to, FLOOR)
		end
		edgeways("floor", side, y - 1.5, near, s * 7, y, DEPTH - far, FLOOR)
		if breaks then
			-- What the bays between s * -5 and s * 8 leave.
			slab(-12, -5, near, DEPTH - far)
			slab(8, sx0, near, DEPTH - far)
		else
			slab(-12, sx0, near, DEPTH - far)
		end
		slab(sx0, sx1, near, z0)
		slab(sx0, sx1, z1, DEPTH - far)
		put("rail", s * sx0, y, z0, s * (sx0 + 0.6), y + 3, z1 - 8, tone.trim)
	end
	edgeways("ceiling", side, ROOF - 1, near, s * 7, ROOF, DEPTH - far, tone.trim)
	put("ceiling", s * -12, ROOF - 1, near, s * edge, ROOF, DEPTH - far, tone.trim)
	-- One long desk for cover on each upper floor, and a lamp on every floor.
	for f, y in { LOW, MID, HIGH } do
		-- With breakable floors the desks, and the lamps that hang under them, belong to the bays.
		if breaks and f < 3 then
			continue
		end
		if f > 1 and not breaks then
			put("desk", -s * 8, y, 20 + f * 6, s * 2, y + 3.4, 23 + f * 6, THING[1])
		end
		-- Flat under what is over it: the next floor's slab, or the ceiling under the roof.
		local under = if f == 3 then ROOF - 1 else y + 12.5
		local lamp = put("lamp", -4, under - 0.25, 34, 4, under, 40, WARM, {
			material = "Neon",
			solid = false,
			shadow = false,
		})
		k.light(lamp, WARM, 34, 1.1)
	end
end

-- The wall between an end room and the hall: along the joint, with doors to the gallery and to the floor's ledges.
local function partition(k: any, b: any, lot: any, i: number, hallFrame: any)
	local s = if i == 1 then 1 else -1
	local joint = lot.a0 + (if i == 1 then 1 else lot.n - 1) * lot.step
	-- The joint is a radius; x of this frame points to smaller angles.
	local frame = Frame.at(lot.c, joint) * CF.new(0, 0, lot.r0)
	local put = Frame.put(k, frame, `{lot.id}/{i}`)
	local out = lot.lobby == "out"
	-- Depth along the joint of a spot `z` deep in the hall's frame.
	local function along(z: number): number
		local radius = if out then lot.r1 - BOW_OUT - z else lot.r0 + BOW_IN + z
		-- The joint runs at a slant to the hall's own axis.
		return radius / math.cos(math.rad(1.5 * lot.step)) - lot.r0
	end
	-- Which end room lies on the hall's own -x side, where the gallery door is.
	local gallery = (not out and i == lot.n) or (out and i == 1)
	local tone = b.tone
	local function run(y0: number, y1: number, door: number?)
		if door then
			local d0, d1 = math.min(along(door), along(door + 10)), math.max(along(door), along(door + 10))
			put("partition", -0.5, y0, 2, 0.5, y1, d0, tone.trim)
			put("partition", -0.5, y0, d1, 0.5, y1, DEPTH - 2, tone.trim)
			put("partition", -0.5, y0 + 10, d0, 0.5, y1, d1, tone.trim)
		else
			put("partition", -0.5, y0, 2, 0.5, y1, DEPTH - 2, tone.trim)
		end
	end
	run(LOW, MID - 1.5, nil)
	run(MID, HIGH - 1.5, if gallery then HALL_DEPTH - 38 else nil)
	-- The floor's side doors: 10 wide, at this depth in the hall's frame (see Headquarters.floor).
	local hallSide = if gallery then -1 else 1
	run(HIGH, ROOF - 1, if hallSide < 0 then HALL_DEPTH / 2 - 5 else HALL_DEPTH / 2 - 13)
	-- Landings from the hall's side walls to the joint.
	local hall = Frame.put(k, hallFrame, `{lot.id}/{i}`)
	local door = if hallSide < 0 then HALL_DEPTH / 2 - 5 else HALL_DEPTH / 2 - 13
	-- A hall that faces out is narrower than its sector at the back: its landings reach further to the joint.
	local reach = if out then 52 else 47
	if gallery then
		hall(
			"landing",
			hallSide * 37.5,
			MID - 1,
			HALL_DEPTH - 40,
			hallSide * reach,
			MID + 0.02,
			HALL_DEPTH - 24,
			FLOOR
		)
	end
	hall("landing", hallSide * 37.5, HIGH - 1.04, door - 3, hallSide * reach, HIGH + 0.02, door + 13, FLOOR)
end

-- The back of a hall that looks at the plaza: a way behind it at two levels, to the ring street and the bridge.
local function corridor(k: any, b: any, lot: any, bridged: boolean)
	local tone = b.tone
	for i = 2, lot.n - 1 do
		local put = b.putter(i, "out")
		local w = b.half("out", 6)
		local from = if Plan.open(lot.id, i, "out") then 4 else 2
		put("floor", -w, MID - 1.5, from, w, MID, 10, FLOOR)
		put("ceiling", -w, HIGH - 1, from, w, HIGH, 10, tone.trim)
		for _, y in { LOW, MID } do
			local under = if y == LOW then MID - 1.5 else HIGH - 1
			local lamp = put("lamp", -3, under - 0.25, 3, 3, under, 5, WARM, {
				material = "Neon",
				solid = false,
				shadow = false,
			})
			if i == 3 or bridged and i == 2 then
				k.light(lamp, WARM, 30, 1)
			end
		end
	end
end

-- The fronts of the three middle pieces on the side where the hall is not.
local function backFronts(k: any, b: any, lot: any, pad: any, side: string, bridged: boolean)
	local tone = b.tone
	for i = 2, lot.n - 1 do
		if Plan.open(lot.id, i, side) then
			continue
		end
		local covered = pad and (#pad.points > 2 or i == 3)
		local y0 = if covered then pad.y else nil
		local y1 = if covered then pad.y + pad.high else nil
		if covered then
			-- Wall under and over the pad; the pad builder brings its own backing.
			b.wall(i, side, LOW, y0 :: number, tone.wall)
			if (y1 :: number) < HIGH then
				b.wall(i, side, y1 :: number, HIGH, tone.wall)
			end
		elseif side == "out" then
			-- Ground: solid, with the back door on piece 4. Above: a window on the corridor, or the bridge's opening.
			if i == 4 then
				b.holed(i, side, LOW, MID, 0, DOOR, 0, 10, tone.wall, 2)
			else
				b.wall(i, side, LOW, MID, tone.wall)
			end
			if bridged and i == 2 then
				b.holed(i, side, MID, HIGH, 0, DOOR, 0, 10, tone.wall, 2)
			else
				b.holed(i, side, MID, HIGH, 0, BAY, 3, 11, tone.wall, 2)
				Glass.pane(k, b.face(i, side), -BAY / 2, MID + 3, BAY / 2, MID + 11)
			end
		else
			b.wall(i, side, LOW, HIGH, tone.wall)
		end
		-- The third floor.
		local from = math.max(HIGH, y1 or HIGH)
		if from > HIGH then
			b.wall(i, side, from, ROOF, tone.wall)
		elseif side == "out" then
			b.bay(i, side, HIGH, ROOF, tone.wall, b.next01() < 0.55, false)
		else
			-- Behind it is the back of the floor's room: a shallow window only.
			b.bay(i, side, HIGH, ROOF, tone.wall, b.next01() < 0.55, false)
		end
	end
end

-- A dark recessed window strip between y0 and y1 of one tower face, with here and there a lit room.
local function strip(b: any, i: number, side: string, y0: number, y1: number, z: number, lit: number)
	local x0, x1 = b.span(i, side, z)
	local put = b.putter(i, side)
	local pier = 3
	put("pier", x0, y0, z, x0 + pier, y1, z + 3, b.tone.wall)
	put("pier", x1 - pier, y0, z, x1, y1, z + 3, b.tone.wall)
	local a, c = x0 + pier, x1 - pier
	if b.next01() < lit and y1 - y0 >= 8 then
		local wide = 6 + math.floor(b.next01() * 4)
		local at = a + wide / 2 + b.next01() * (c - a - wide)
		put("window", a, y0, z + 1.4, at - wide / 2, y1, z + 1.8, DARK, { material = "Glass", shine = 0.05 })
		put("window", at + wide / 2, y0, z + 1.4, c, y1, z + 1.8, DARK, { material = "Glass", shine = 0.05 })
		b.shallow(i, side, at, wide, y0, y1, true)
	else
		put("window", a, y0, z + 1.4, c, y1, z + 1.8, DARK, { material = "Glass", shine = 0.05 })
	end
end

-- One tower face of one piece from y0 to y1, its plane `z` behind the lot's front.
local function skin(b: any, i: number, side: string, y0: number, y1: number, z: number, kind: string)
	local tone = b.tone
	local x0, x1 = b.span(i, side, z)
	local put = b.putter(i, side)
	if y1 - y0 < 12 then
		b.wall(i, side, y0, y1, tone.wall, 3, z)
		return
	end
	if kind == "band" then
		-- Ribbons: wall, a dark strip, wall.
		local y = y0
		while y < y1 - 8 do
			local top = math.min(y1 - 8, y + 24)
			local sill = math.min(top, y + 14)
			b.wall(i, side, y, sill, tone.wall, 3, z)
			if top - sill >= 4 then
				strip(b, i, side, sill, top, z, 0.3)
			else
				b.wall(i, side, sill, top, tone.wall, 3, z)
			end
			y = top
		end
		b.wall(i, side, y, y1, tone.trim, 3, z)
	elseif kind == "step" or kind == "slab" then
		-- Tall slots between broad wall, crossed every few storeys.
		local slots = if kind == "step" then { -0.45, 0.45 } else { 0 }
		local wide = if kind == "step" then 6 else 9
		local y = y0
		while y < y1 - 6 do
			local top = math.min(y1 - 6, y + 46)
			b.wall(i, side, y, y + 6, tone.wall, 3, z)
			local from = x0
			for _, f in slots do
				local at = f * b.half(side, z)
				put("wall", from, y + 6, z, at - wide / 2, top, z + 3, tone.wall)
				if b.next01() < 0.22 and top - y > 24 then
					local at1 = y + 8 + math.floor(b.next01() * 2) * 12
					put(
						"window",
						at - wide / 2,
						y + 6,
						z + 1.4,
						at + wide / 2,
						at1,
						z + 1.8,
						DARK,
						{ material = "Glass" }
					)
					b.shallow(i, side, at, wide, at1, at1 + 7, true)
					put(
						"window",
						at - wide / 2,
						at1 + 7,
						z + 1.4,
						at + wide / 2,
						top,
						z + 1.8,
						DARK,
						{ material = "Glass" }
					)
				else
					put("window", at - wide / 2, y + 6, z + 1.4, at + wide / 2, top, z + 1.8, DARK, {
						material = "Glass",
						shine = 0.05,
					})
				end
				from = at + wide / 2
			end
			put("wall", from, y + 6, z, x1, top, z + 3, tone.wall)
			y = top
		end
		b.wall(i, side, y, y1, tone.trim, 3, z)
	else
		-- A frame: deep panels between beams and posts.
		local y = y0
		while y < y1 - 8 do
			local top = math.min(y1 - 8, y + 42)
			b.wall(i, side, y, math.min(top, y + 8), tone.trim, 3, z)
			if top - y > 8 then
				put("post", x0, y + 8, z, x0 + 3.5, top, z + 4, tone.wall)
				put("post", x1 - 3.5, y + 8, z, x1, top, z + 4, tone.wall)
				put("post", -1.5, y + 8, z + 1, 1.5, top, z + 4, tone.wall)
				put(
					"window",
					x0 + 3.5,
					y + 8,
					z + 3,
					x1 - 3.5,
					top,
					z + 3.6,
					DARK,
					{ material = "Glass", shine = 0.05 }
				)
				if b.next01() < 0.25 then
					local u = (if b.next01() < 0.5 then -1 else 1) * (b.half(side, z) * 0.5)
					local h = y + 10 + math.floor(b.next01() * 2) * 12
					if h + 7 < top then
						put(
							"room back",
							u - 4,
							h,
							z + 2.8,
							u + 4,
							h + 7,
							z + 3,
							ROOM[math.floor(b.next01() * 4) + 1],
							{
								material = "SmoothPlastic",
								shadow = false,
							}
						)
						put("room lamp", u - 2, h + 6.4, z + 2.6, u + 2, h + 6.7, z + 2.8, WARM, {
							material = "Neon",
							solid = false,
							shadow = false,
						})
					end
				end
			end
			y = top
		end
		b.wall(i, side, y, y1, tone.trim, 3, z)
	end
end

local function tower(k: any, b: any, lot: any)
	local up = lot.up
	local tone = b.tone
	if not up then
		-- A low one: a roof with a parapet, open to the sky.
		for i = 1, lot.n do
			local x0, x1 = b.span(i, "in", 0)
			local middle = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step) * CF.new(0, 0, lot.r0)
			Frame.put(k, middle, `{lot.id}/{i}`)("roof", x0, ROOF + 0.1, 0, x1, ROOF + 1, DEPTH, tone.trim)
			for _, side in { "in", "out" } do
				b.wall(i, side, ROOF, ROOF + 1, tone.wall)
				b.wall(i, side, ROOF + 1, ROOF + 4, tone.wall, 1.2)
			end
		end
		return
	end
	local y0, y1 = ROOF, up.top
	-- Tiers: { from, to, how far back from both fronts, first and last piece too }
	local tiers = if up.style == "step"
		then {
			{ y0, y0 + (y1 - y0) * 0.45, 0, true },
			{ y0 + (y1 - y0) * 0.45, y0 + (y1 - y0) * 0.75, 12, true },
			{ y0 + (y1 - y0) * 0.75, y1, 24, false },
		}
		else { { y0, y1, 0, true } }
	for _, tier in tiers do
		local from, to, inset, ends = tier[1], tier[2], tier[3], tier[4]
		for i = 1, lot.n do
			if not ends and (i == 1 or i == lot.n) then
				continue
			end
			for _, side in { "in", "out" } do
				skin(b, i, side, from, to, inset, up.style)
			end
			-- The body behind the faces, in two halves so that neither stands out of its front.
			local middle = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step) * CF.new(0, 0, lot.r0)
			local put = Frame.put(k, middle, `{lot.id}/{i}`)
			local deep = inset + 4
			for h, range in { { deep, DEPTH / 2 }, { DEPTH / 2, DEPTH - deep } } do
				local x0, x1 = b.span(i, "in", range[1])
				if h == 1 and i == 1 then
					x1 = b.w1
				end
				-- A hair inside the tier's end wall.
				if i == 1 then
					x1 -= 0.1
				elseif i == lot.n then
					x0 += 0.1
				end
				put("core", x0, from + 0.1, range[1], x1, to - 1, range[2], tone.deep)
			end
			-- The open ends of a tier.
			for _, e in { { 1, 1 }, { lot.n, -1 } } do
				if i == e[1] and (inset > 0 or not ends) then
					put("tier end", e[2] * (b.w1 - 3), from, inset, e[2] * b.w1, to, DEPTH - inset, tone.wall)
				end
			end
		end
		if not ends then
			for _, i in { 2, lot.n - 1 } do
				local s = if i == 2 then 1 else -1
				local middle = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step) * CF.new(0, 0, lot.r0)
				local edge = b.half("in", inset)
				Frame.put(k, middle, `{lot.id}/{i}`)(
					"tier end",
					s * (edge - 2),
					from,
					inset,
					s * (edge + 1),
					to,
					DEPTH - inset,
					tone.wall
				)
			end
		end
	end
end

-- The two slanted ends: solid wedges, the run walls of the gaps. Plain up to 50, two dark grooves above.
local function heads(k: any, b: any, lot: any)
	local tone = b.tone
	local top = if lot.up
		then (if lot.up.style == "step" then ROOF + (lot.up.top - ROOF) * 0.45 else lot.up.top)
		else ROOF + 4
	for _, e in { { i = 1, s = 1, h = lot.head0 }, { i = lot.n, s = -1, h = lot.head1 } } do
		local h = e.h
		if not h then
			continue
		end
		local frame = Frame.at(lot.c, lot.a0 + (e.i - 0.5) * lot.step)
		local x = e.s * b.w1
		local out = if h.wide == "out" then 1 else -1
		local ry, rz = V.new(e.s, 0, 0), V.new(0, 0, out)
		local function piece(y0: number, y1: number, wide: number, rgb: any, name: string)
			local at = CF.fromMatrix(
				V.new(x + e.s * wide / 2, (y0 + y1) / 2, (lot.r0 + lot.r1) / 2),
				ry:Cross(rz),
				ry,
				rz
			)
			Frame.wedge(k, frame, `{lot.id}/{e.i}`, name, V.new(y1 - y0, wide, DEPTH), at, rgb)
		end
		local y = LOW
		for _, groove in { 58, 110, 180, 250, 320 } do
			if groove + 3 >= top then
				break
			end
			piece(y, groove, h.w, tone.wall, "end wall")
			piece(groove, groove + 2, math.max(1, h.w - 0.6), tone.deep, "groove")
			y = groove + 2
		end
		piece(y, top, h.w, tone.wall, "end wall")
		-- The run wall on the slanted face.
		local inner = V.new(if h.wide == "in" then x + e.s * h.w else x, 0, lot.r0)
		local outer = V.new(if h.wide == "out" then x + e.s * h.w else x, 0, lot.r1)
		if h.gap then
			-- A second, stepped block on that face, up to the roof: a triangle from the inner corner to `gap` out at the
			-- far end, made of two wedges. Its own name, so that a front kit which redraws the head keeps it.
			assert(
				h.wide == "in" and h.gap > h.w,
				"a gap block stands on a head that is wide at the inner end"
			)
			local far = x + e.s * h.w
			local mid = (lot.r0 + lot.r1) / 2
			local function fill(wide: number, centre: number, towards: number)
				local up = V.new(towards, 0, 0)
				local back = V.new(0, 0, 1)
				for _, part in
					{
						{ LOW, ROOF - 2, tone.wall, "gap block" },
						{ ROOF - 2, ROOF, tone.trim, "gap block cap" },
					}
				do
					local at =
						CF.fromMatrix(V.new(centre, (part[1] + part[2]) / 2, mid), up:Cross(back), up, back)
					local size = V.new(part[2] - part[1], wide, DEPTH)
					Frame.wedge(k, frame, `{lot.id}/{e.i}`, part[4], size, at, part[3])
				end
			end
			fill(h.w, x + e.s * h.w / 2, -e.s)
			fill(h.gap - h.w, far + e.s * (h.gap - h.w) / 2, e.s)
			outer = V.new(x + e.s * h.gap, 0, lot.r1)
		end
		local along = (outer - inner).Unit
		local normal = V.new(-along.Z, 0, along.X)
		if normal.X * e.s < 0 then
			normal = -normal
		end
		local middle = (inner + outer) / 2
		RunWall.mark(k, frame * CF.lookAt(middle, middle + normal), (outer - inner).Magnitude - 8, LOW)
	end
end

function Ring.build(k: any, lot: any, layout: any, seed: number)
	local b = builder(k, lot, seed)
	local hallFrame = headquarters(k, b, lot)
	local out = lot.lobby == "out"
	local bridged = lot.id:sub(1, 2) == "R2"
	for _, i in { 1, lot.n } do
		endRoom(k, b, lot, i)
		partition(k, b, lot, i, hallFrame)
	end
	-- The side without the hall.
	local side = if out then "in" else "out"
	local pad = padOn(layout, lot.id, side)
	backFronts(k, b, lot, pad, side, bridged)
	if not out then
		corridor(k, b, lot, bridged)
	else
		-- The hall's back doors would open on the pad's backing: close them.
		local put = Frame.put(k, hallFrame, `{lot.id}/3`)
		put("panel", -17.5, LOW, HALL_DEPTH - 2, -11.5, LOW + 10, HALL_DEPTH - 1, b.tone.trim)
		put("panel", -23.5, MID, HALL_DEPTH - 2, -13.5, MID + 10, HALL_DEPTH - 1, b.tone.trim)
	end
	tower(k, b, lot)
	heads(k, b, lot)
end

return Ring
