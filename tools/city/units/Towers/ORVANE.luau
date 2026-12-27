--!strict
-- ORVANE, north-west: a white ceramic screw. Thirty storeys, each turned a little further, one blue line winding up it,
-- a broken tilted ring that turns on its top, white fans under it and turning ribs in the lobby.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local STOREYS, STOREY, FIRST = 30, 8, 66
local TURN = 4.5 -- degrees per storey
local WHITE = { 232, 235, 236 }
local RIB = { 214, 221, 224 }
local GLASS = { 84, 112, 132 }
local PANE = { 238, 246, 248 }
local CYAN = { 156, 222, 236 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = Palette.towers.ORVANE
	local CF, rad = k.CF, math.rad
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local centre = CF.new(cx, 0, cz)
	local FAR, FARLINE, dice = Common.FAR_STONE, Common.FAR_LINE, Common.dice
	local GLASSY = { material = "Glass", far = true, shine = 0.15 } :: Kit.Options
	Common.footLight(k, t, c.glow)

	local function width(i: number): number
		return 32 - i * 0.25
	end
	local function turned(i: number): any
		return centre * CF.Angles(0, rad(i * TURN), 0)
	end
	local function block(where, name, frame, side, y0, y1, rgb, options)
		return k.part(where, name, { side, y1 - y0, side }, frame * CF.new(0, (y0 + y1) / 2, 0), rgb, options)
	end

	for i = 0, STOREYS - 1 do
		local frame, w, y = turned(i), width(i), FIRST + i * STOREY
		block("ORVANE", "slab edge", frame, 2 * w + 2, y, y + 1.4, WHITE, FAR)
		block("ORVANE", "shadow line", frame, 2 * w - 4, y + 1.4, y + 2.4, c.deep, FAR)
		block("ORVANE", "glass", frame, 2 * w - 2, y + 2.4, y + 8, GLASS, GLASSY)
		for side = 0, 3 do
			local put = Common.put(k, frame * CF.Angles(0, rad(side * 90), 0) * CF.new(0, 0, w - 1))
			-- A corner post for every side, so the four edges of the screw stay white.
			put("Frames", "corner", w - 2.6, w + 0.4, y + 1.4, y + 7.9, -1.6, 1.4, WHITE, Common.STONE)
			local bays = 8
			local wide = (2 * w - 7) / bays
			for b = 1, bays - 1 do
				local u = -w + 3.5 + b * wide
				put("Frames", "rib", u - 0.3, u + 0.3, y + 2.4, y + 8, 0, 0.9, RIB, Common.SMOOTH)
			end
			-- Lit windows come in runs, mostly white, some cyan, and many storeys stay dark.
			local roll = dice(i, side, 1)
			if roll < 0.7 then
				local first = math.floor(dice(i, side, 2) * (bays - 2))
				local long = 1 + math.floor(dice(i, side, 3) * 3)
				local cyan = roll < 0.22
				for b = first, math.min(first + long, bays) - 1 do
					local u = -w + 3.5 + b * wide
					put(
						"Windows",
						"window",
						u + 0.5,
						u + wide - 0.5,
						y + 3.2,
						y + 7.3,
						0.02,
						0.2,
						if cyan then CYAN else PANE,
						if cyan then Common.LINE else Common.SMOOTH
					)
				end
			end
		end
	end

	-- The blue line: from storey to storey up one corner, in three parts that light up one after the other.
	local function corner(i: number, sign: number, out: number): any
		local w = width(math.min(i, STOREYS - 1))
		local at = sign * (w + out)
		return (turned(i) * CF.new(at, FIRST + i * STOREY + 0.7, at)).Position
	end
	for third = 0, 2 do
		local group = k.mover(
			`Orvane line {third + 1}`,
			centre,
			{ { "pulse", Seconds = 4.5, Dim = 0.55 } },
			{ range = 1600, far = true, phase = -third * 1.5 }
		)
		for i = third * 10, third * 10 + 9 do
			local a, b = corner(i, 1, 1.9), corner(i + 1, 1, 1.9)
			local long = (b - a).Magnitude
			k.part(
				group,
				"winding line",
				{ 2.2, 2.2, long + 1 },
				CF.lookAt((a + b) / 2, b),
				c.glow,
				Common.LINE
			)
		end
	end
	-- A thin second line on the far corner, so the screw reads from every side.
	for i = 0, STOREYS - 1 do
		local a, b = corner(i, -1, 1.6), corner(i + 1, -1, 1.6)
		local long = (b - a).Magnitude
		k.part("ORVANE", "thin line", { 0.8, 0.8, long + 0.4 }, CF.lookAt((a + b) / 2, b), c.glow, FARLINE)
	end

	-- Crown: two stepped caps, a mast, and the broken ring round it.
	local top = turned(STOREYS)
	local y = FIRST + STOREYS * STOREY
	block("ORVANE", "cap edge", top, 52, y, y + 2, WHITE, FAR)
	block("ORVANE", "cap", top * CF.Angles(0, rad(TURN * 2), 0), 36, y + 2, y + 7, c.trim, FAR)
	block("ORVANE", "cap edge", top * CF.Angles(0, rad(TURN * 4), 0), 30, y + 7, y + 9, WHITE, FAR)
	block("ORVANE", "cap", top * CF.Angles(0, rad(TURN * 6), 0), 18, y + 9, y + 15, WHITE, FAR)
	block("ORVANE", "mast foot", centre, 8, y + 15, y + 22, c.trim, FAR)
	block("ORVANE", "mast", centre, 3, y + 22, 356, WHITE, Common.FAR_METAL)
	for _, at in { 346, 351 } do
		block("ORVANE", "mast ring", centre, 6, at, at + 0.8, c.trim, Common.FAR_METAL)
	end
	local beacon = k.mover(
		"Orvane beacon",
		centre,
		{ { "pulse", Seconds = 2.4, Dim = 0.25 } },
		{ range = 1600, far = true }
	)
	local tip = block(beacon, "beacon", centre, 4.4, 356, 359, c.glow, Common.LINE)
	k.light(tip, c.light, 60, 1.6)

	local pivot = CF.new(cx, 336, cz)
	local tilted = pivot * CF.Angles(rad(15), 0, 0)
	local halo = k.mover("Orvane ring", pivot, { { "spin", Seconds = 36 } }, Common.SEEN)
	for i = 0, 23 do
		if i >= 5 and i <= 7 then
			continue
		end
		local cf = tilted * CF.Angles(0, rad(i * 15), 0) * CF.new(38, 0, 0)
		local high = if i % 2 == 0 then 6 else 5.6
		k.part(halo, "ring", { 4.5, high, 10.4 }, cf, WHITE, Common.STONE)
		k.part(halo, "ring light", { 0.6, 1.6, 9 }, cf * CF.new(2.5, 0, 0), c.glow, Common.LINE)
		if i % 4 == 1 then
			k.part(halo, "ring stay", { 34, 0.8, 0.8 }, cf * CF.new(-19, 0, 0), c.trim, Common.METAL)
		end
	end
	k.light(block(beacon, "crown glow", centre, 5.6, y + 22.2, y + 24, c.glow, Common.LINE), c.light, 60, 1.2)

	-- Foot: a narrow drum with white fans that step out to the first storey. This is what one sees from below.
	block("ORVANE", "drum", centre, 68, 54, 62, c.deep, Common.FAR_STONE)
	block("ORVANE", "fan rim", centre, 90, 62.4, 66, WHITE, FAR)
	for index, side in { "+x", "-x", "+z", "-z" } do
		local frame = centre * Common.yaw(k, side) * CF.new(0, 0, 34)
		local put = Common.put(k, frame)
		for f = -2, 2 do
			local u = f * 14
			for s = 0, 3 do
				local half = 1.2 + s * 1.1
				put(
					"Fans",
					"fan",
					u - half,
					u + half,
					54.4 + s * 2,
					56.4 + s * 2,
					0,
					3.4 + s * 3,
					if s % 2 == 0 then RIB else WHITE,
					Common.STONE
				)
			end
		end
		for _, u in { -21, -7, 7, 21 } do
			put("Fans", "ice slot", u - 0.6, u + 0.6, 61.9, 62.4, 0.6, 9.6, c.glow, Common.LINE)
		end
		if index <= 2 then
			Common.lamp(k, frame, 0, 62, 10, c.glow, c.light, 30, 1)
		end
	end

	-- Lobby: ribs on the core that lean a little more one after another, as the tower turns, and a water wall between.
	local core = { cx - 28, cz - 22, cx + 28, cz + 22 }
	for _, side in { "+z", "-z" } do
		local frame = Common.face(k, core, side)
		local water = side == "+z"
		for n = -5, 5 do
			local u = n * 4.9
			if not (water and math.abs(u) < 13) then
				local lean = rad(n * 1.7)
				local cf = frame * CF.new(u, 40.5, 0.3) * CF.Angles(0, 0, lean)
				k.part("Lobby", "turning rib", { 1.1, 23.4, 0.5 }, cf, WHITE, Common.SMOOTH)
			end
		end
		local put = Common.put(k, frame)
		put("Lobby", "rib foot", -27, 27, 28.2, 29.4, 0, 0.55, c.trim, Common.STONE)
		put("Lobby", "rib head", -27, 27, 52.6, 53.8, 0, 0.55, c.trim, Common.STONE)
		if water then
			put("Lobby", "water frame", -13, -12, 29.4, 52.6, 0, 0.6, WHITE, Common.STONE)
			put("Lobby", "water frame", 12, 13, 29.4, 52.6, 0, 0.6, WHITE, Common.STONE)
			put("Lobby", "water light", -12, 12, 29.4, 30, 0, 0.6, c.glow, Common.LINE)
			Common.sheet(
				k,
				"Orvane water",
				frame,
				-12,
				12,
				30,
				52.6,
				0.35,
				-0.35,
				{ 74, 142, 178 },
				{ { 214, 244, 250 }, { 160, 220, 236 }, { 250, 255, 255 } },
				0.05
			)
			Common.lamp(k, frame, 0, 52, 0.2, c.glow, c.light, 26, 0.8)
		else
			Common.lamp(k, frame, 0, 52, 0.2, c.glow, c.light, 26, 0.8)
		end
	end

	-- The street wall outside: the same ribs, leaning away from the door, and a small fall of water above it.
	local front = if cz < 0 then "-z" else "+z"
	local frame = Common.face(k, t.box, front)
	local put = Common.put(k, frame)
	for n = -6, 6 do
		if math.abs(n) >= 3 then
			local cf = frame * CF.new(n * 6, 40.5, 0.3) * CF.Angles(0, 0, rad(n * 1.4))
			k.part("Lobby", "turning rib", { 1.4, 23.4, 0.5 }, cf, RIB, Common.SMOOTH)
		end
	end
	for _, e in { -1, 1 } do
		put("Lobby", "door jamb", e * 12 - 0.7, e * 12 + 0.7, 28.1, 42.6, 0, 0.6, WHITE, Common.STONE)
		put("Lobby", "door line", e * 13.2 - 0.25, e * 13.2 + 0.25, 28.3, 42.4, 0, 0.3, c.glow, Common.LINE)
	end
	put("Lobby", "door head", -13, 13, 42.6, 44, 0, 0.6, WHITE, Common.STONE)
	Common.sheet(
		k,
		"Orvane door water",
		frame,
		-11,
		11,
		44.4,
		52.6,
		0.35,
		-0.4,
		{ 74, 142, 178 },
		{ { 214, 244, 250 }, { 160, 220, 236 }, { 250, 255, 255 } },
		0.05
	)
	Common.emblem(k, centre * Common.yaw(k, "+z") * CF.new(0, 0, 36.6), 58.15, 0.88, {
		"####....",
		"#...####",
		"#.#.#..#",
		"#..#.#.#",
		"####...#",
		"....####",
	}, c.glow)
end
