--!strict
-- TESSUM, north-east: two black blades with a burning gap. Deep vertical grooves between stepped piers, bronze fins,
-- tall window strips, two slanted caps (one notched), bridges and a lit lift in the gap, black wedges with a gold crack.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local BLACK = { 62, 64, 76 }
local BODY = { 22, 23, 29 }
local STEEL = { 98, 100, 112 }
local BRONZE = { 168, 122, 64 }
local AMBER = { 214, 138, 52 }
local DIM = { 164, 116, 62 }
local WARM = { 118, 78, 44 }

return function(k: Kit.Kit, t: Layout.Tower)
	-- Neon shows much brighter and yellower than its colour: these are set to read as amber gold in daylight.
	local c = table.clone(Palette.towers.TESSUM)
	c.glow = { 196, 112, 34 }
	local CF, dice = k.CF, Common.dice
	local b = t.box
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local g0, g1 = cx - 10, cx + 10
	local FAR, FARLINE = Common.FAR_METAL, Common.FAR_LINE
	Common.footLight(k, t, c.glow)

	local n = assert(t.notch, "TESSUM has a notch")
	local WEST, EAST = 262, 206 -- tops of the bodies, the caps stand above them
	local west = { b[1], b[2], g0, n[2] }
	local south = { n[3], n[2], g0, b[4] }
	local east = { g1, b[2] + 14, b[3], b[4] }

	k.box("TESSUM", "blade", b[1] + 3.2, 70.06, b[2] + 3.2, g0 - 0.6, WEST, n[2] - 3.2, BODY, FAR)
	k.box("TESSUM", "blade", n[3] + 3.2, 70.06, n[2] - 3.2, g0 - 0.6, WEST, b[4] - 3.2, BODY, FAR)
	k.box("TESSUM", "blade", g1 + 0.6, 70.06, b[2] + 17.2, b[3] - 3.2, EAST, b[4] - 3.2, BODY, FAR)

	-- The grooved walls. `from` and `to` are the part of a face that is in the open.
	local seed = 0
	local function wall(rect, side, top, from: number?, to: number?)
		seed += 1
		local frame, half = Common.face(k, rect, side)
		local put = Common.put(k, frame)
		local u0, u1 = from or -half, to or half
		local count = math.max(1, math.floor((u1 - u0) / 11 + 0.5))
		local step = (u1 - u0) / count
		for i = 0, count do
			local u = u0 + i * step
			local edge = i == 0 or i == count
			-- Shoulders: the piers end at different heights, so the outline breaks near the top.
			local high = if edge then top - 2 else top - 6 - 14 * (i % 3)
			local a, z = math.max(u0, u - 2.2), math.min(u1, u + 2.2)
			put("TESSUM", "pier", a, z, 70, high, -3.4, 0, BLACK, FAR)
			put("Shoulders", "shoulder", a + 0.7, z - 0.7, high, high + 4, -3.4, -1.4, STEEL, Common.METAL)
		end
		for i = 0, count - 1 do
			local a, z = u0 + i * step + 2.2, u0 + (i + 1) * step - 2.2
			local mid = (a + z) / 2
			local kind = (i + seed) % 3
			if kind == 0 then
				-- A tall window strip, broken into panes, dark in places.
				put("Windows", "slot", mid - 2, mid + 2, 74, top - 20, -3.2, -2.8, STEEL, Common.METAL)
				for y = 76, top - 30, 8 do
					local roll = dice(seed, i, y)
					if roll < 0.62 then
						put(
							"Windows",
							"pane",
							mid - 1.2,
							mid + 1.2,
							y,
							y + 6,
							-2.8,
							-2.55,
							if roll < 0.4 then AMBER else DIM,
							if roll < 0.4 then Common.LINE else Common.SMOOTH
						)
					end
				end
			elseif kind == 1 then
				for _, off in { -1.3, 1.3 } do
					put(
						"Fins",
						"bronze fin",
						mid + off - 0.35,
						mid + off + 0.35,
						74,
						top - 14 - 8 * (i % 2),
						-3.2,
						-0.8,
						BRONZE,
						Common.METAL
					)
				end
			else
				for y = 80, top - 40, 16 do
					if dice(seed, i, y) < 0.3 then
						for _, off in { -1.6, 0.4 } do
							put(
								"Windows",
								"small pane",
								mid + off,
								mid + off + 1.2,
								y,
								y + 2.6,
								-3.2,
								-2.9,
								DIM,
								Common.SMOOTH
							)
						end
					end
				end
			end
		end
		-- A shadow line at every storey, deep in the grooves.
		local y = 82
		while y < top - 8 do
			put("Storeys", "storey line", u0 + 0.3, u1 - 0.3, y, y + 0.9, -3.2, -2.6, STEEL, Common.METAL)
			y += 12
		end
		put("TESSUM", "parapet", u0 + 0.06, u1 - 0.06, top - 2.4, top - 1.2, -3.6, 0.5, BRONZE, FAR)
	end
	wall(west, "-x", WEST)
	wall(west, "-z", WEST)
	wall(west, "+z", WEST, -(g0 - b[1]) / 2, -(g0 - b[1]) / 2 + (n[3] - b[1]))
	wall(south, "-x", WEST)
	wall(south, "+z", WEST)
	wall(east, "+x", EAST)
	wall(east, "-z", EAST)
	wall(east, "+z", EAST)

	-- Caps: stepped slants that fall opposite ways, edged in gold. The tall one has a notch bitten out of it.
	local function capStep(x0, x1, za, zb, base, high, lead: boolean)
		k.box("TESSUM", "cap", x0, base - 1.2, za, x1, high, zb, BLACK, FAR)
		local z = if lead then za else zb - 1.4
		k.box("TESSUM", "cap edge", x0 - 0.6, high, z, x1 + 0.6, high + 0.7, z + 1.4, c.glow, FARLINE)
	end
	for s = 0, 7 do
		local za = b[2] + 2 + s * 10.5
		local zb = math.min(za + 10.5, n[2] - 2)
		local high = WEST + 34 - s * 4
		if s == 3 or s == 4 then
			-- The notch: nothing but a glowing floor, seen as a bite out of the slant.
			k.box("TESSUM", "notch light", b[1] + 4, WEST - 1.2, za, g0 - 2, WEST + 0.9, zb, c.glow, FARLINE)
		else
			capStep(b[1] + 4, g0 - 2, za, zb, WEST, high, true)
		end
	end
	for s = 0, 6 do
		local za = b[2] + 16 + s * 13.4
		capStep(g1 + 2, b[3] - 4, za, za + 13.4, EAST, EAST + 6 + s * 4.6, false)
	end
	for index, at in { { g0 - 8, WEST + 34.7, b[2] + 6 }, { b[3] - 10, EAST + 34.3, b[4] - 6 } } do
		k.box(
			"TESSUM",
			"lamp post",
			at[1] - 0.4,
			at[2] - 3,
			at[3] - 0.4,
			at[1] + 0.4,
			at[2] + 5,
			at[3] + 0.4,
			STEEL,
			FAR
		)
		local lamp = k.mover(
			`Tessum warning lamp {index}`,
			CF.new(at[1], at[2], at[3]),
			{ { "pulse", Seconds = 1.8, Dim = 0.15 } },
			{ range = 1600, far = true, phase = index * 0.9 }
		)
		local bulb = k.box(
			lamp,
			"warning lamp",
			at[1] - 1.2,
			at[2] + 5,
			at[3] - 1.2,
			at[1] + 1.2,
			at[2] + 7.4,
			at[3] + 1.2,
			AMBER,
			Common.LINE
		)
		k.light(bulb, c.light, 40, 1.4)
	end

	-- The warm inner faces: bronze sheets, tall gold strips and galleries, so that the gap glows from both ends.
	for index, inner in
		{
			{ g0 - 0.6, 1, b[2] + 4, b[4] - 4, WEST - 14 },
			{ g1 + 0.6, -1, b[2] + 18, b[4] - 4, EAST - 8 },
		}
	do
		local x, way, za, zb, top = inner[1], inner[2], inner[3], inner[4], inner[5]
		k.box("TESSUM", "inner face", x, 70, za, x + way * 0.5, top, zb, WARM, FAR)
		local z = za + 5
		local i = 0
		while z < zb - 4 do
			i += 1
			if math.abs(z - cz) > 5 then
				k.box(
					"TESSUM",
					"gold strip",
					x + way * 0.5,
					74,
					z - 0.6,
					x + way * 0.8,
					top - 6 - 18 * ((i + index) % 3),
					z + 0.6,
					c.glow,
					Common.LINE
				)
			end
			z += 9
		end
		for y = 92, top - 10, 24 do
			k.box(
				"Gap",
				"gallery",
				x + way * 0.5,
				y,
				za + 2,
				x + way * 1.4,
				y + 1,
				zb - 2,
				STEEL,
				Common.METAL
			)
		end
	end

	-- Bridges with railings, a light strip under each.
	for level, y in { 104, 152, 200 } do
		for _, at in { { y, cz - 30 }, { y + 18, cz + 20 } } do
			local yy, za = at[1], at[2]
			local zb = za + 12
			k.box("TESSUM", "bridge", g0 - 0.6, yy, za, g1 + 0.6, yy + 3, zb, STEEL, FAR)
			k.box(
				"Gap",
				"bridge light",
				g0 + 1,
				yy - 0.4,
				za + 4.8,
				g1 - 1,
				yy,
				za + 7.2,
				c.glow,
				Common.LINE
			)
			for _, z in { za + 0.4, zb - 0.4 } do
				k.box(
					"Gap",
					"bridge rail",
					g0 - 0.6,
					yy + 6.4,
					z - 0.25,
					g1 + 0.6,
					yy + 6.9,
					z + 0.25,
					BRONZE,
					Common.METAL
				)
				for x = g0 + 1, g1 - 1, 4.5 do
					k.box(
						"Gap",
						"bridge post",
						x - 0.2,
						yy + 3,
						z - 0.2,
						x + 0.2,
						yy + 6.4,
						z + 0.2,
						BRONZE,
						Common.METAL
					)
				end
			end
		end
		local _ = level
	end

	-- The lift between two guide rails, and a counterweight on each side that goes the other way.
	for _, z in { cz - 9.2, cz + 9.2 } do
		k.box("TESSUM", "guide rail", cx - 0.5, 56, z - 0.5, cx + 0.5, 234, z + 0.5, STEEL, FAR)
		for y = 72, 216, 36 do
			k.box("Gap", "rail tie", g0 - 0.6, y, z - 0.3, g1 + 0.6, y + 0.6, z + 0.3, STEEL, Common.METAL)
		end
		k.box("TESSUM", "rail head", g0 - 0.6, 234, z - 1, g1 + 0.6, 236, z + 1, BRONZE, FAR)
	end
	local ride = { { "lift", Studs = 146, Seconds = 16, Wait = 5 } }
	local lift = k.mover("Tessum lift", CF.new(cx, 62, cz), ride, Common.SEEN)
	k.box(lift, "cabin floor", g0 + 2, 57, cz - 8, g1 - 2, 59, cz + 8, BRONZE, Common.METAL)
	k.box(
		lift,
		"cabin glass",
		g0 + 2.6,
		59,
		cz - 7.4,
		g1 - 2.6,
		69,
		cz + 7.4,
		AMBER,
		{ material = "Neon", solid = false, shadow = false, clear = 0.1 }
	)
	k.box(lift, "cabin roof", g0 + 2, 69, cz - 8, g1 - 2, 72, cz + 8, BRONZE, Common.METAL)
	for _, x in { g0 + 2.4, cx, g1 - 2.4 } do
		for _, z in { cz - 7.7, cz + 7.7 } do
			k.box(lift, "cabin bar", x - 0.35, 59, z - 0.35, x + 0.35, 69, z + 0.35, BLACK, Common.METAL)
		end
	end
	k.light(
		k.box(lift, "cabin lamp", cx - 1.5, 56.4, cz - 1.5, cx + 1.5, 57, cz + 1.5, AMBER, Common.LINE),
		c.light,
		46,
		1.6
	)
	local down = { { "lift", Studs = -140, Seconds = 16, Wait = 5 } }
	for index, z in { cz - 13, cz + 13 } do
		local weight = k.mover(`Tessum counterweight {index}`, CF.new(cx, 206, z), down, Common.SEEN)
		k.box(weight, "counterweight", cx - 3, 200, z - 1.6, cx + 3, 212, z + 1.6, STEEL, Common.METAL)
		k.box(weight, "weight mark", cx - 3.3, 205, z - 1.9, cx + 3.3, 207, z + 1.9, c.glow, Common.LINE)
		k.box("Gap", "weight cable", cx - 0.2, 58, z - 0.2, cx + 0.2, 234, z + 0.2, BLACK, Common.METAL)
		k.box("Gap", "weight head", g0 - 0.6, 234, z - 0.8, g1 + 0.6, 235.4, z + 0.8, STEEL, Common.METAL)
	end

	-- Foot: two black wedges that step outwards, and the gold crack between them.
	for _, rect in { west, south, east } do
		for s, level in { { 54, 58.5, -0.2 }, { 58.5, 63, 1.8 }, { 63, 67.5, 3.8 }, { 67.5, 70, 1.2 } } do
			local out = level[3]
			local x0, x1, z0, z1 = rect[1] - out, rect[3] + out, rect[2] - out, rect[4] + out
			if rect == east then
				x0 = rect[1] + 0.6
			else
				x1 = rect[3] - 0.6
			end
			if rect == south then
				z0 = rect[2] + out + 0.01 * s
			elseif rect == west then
				z1 = rect[4] + math.min(out, 0.2)
			end
			k.box(
				"TESSUM",
				"wedge",
				x0,
				level[1],
				z0,
				x1,
				level[2],
				z1,
				if s % 2 == 0 then BODY else BLACK,
				FAR
			)
			if s < 4 then
				local x = if rect == east then rect[1] + 0.6 else rect[3] - 0.6
				local way = if rect == east then -1 else 1
				k.box(
					"TESSUM",
					"gold crack",
					x,
					level[1] + 0.3,
					z0 + 1,
					x + way * 0.5,
					level[2] - 0.3,
					z1 - 1,
					c.glow,
					Common.LINE
				)
			end
		end
	end
	for _, x in { g0 - 2.4, g1 + 1.2 } do
		k.box("Gap", "crack floor", x, 53.6, b[2] + 16, x + 1.2, 54, b[4] - 2, c.glow, Common.LINE)
	end
	for _, side in { "-z", "+z" } do
		local frame = CF.new(cx, 0, cz) * Common.yaw(k, side) * CF.new(0, 0, 44)
		Common.lamp(k, frame, 0, 66, 0, c.glow, c.light, 44, 1.4)
	end

	-- A tall screen on the blade that faces the plaza.
	do
		local frame = Common.face(k, east, "+z")
		local put = Common.put(k, frame)
		put("Marks", "screen frame", -8.6, 8.6, 94, 146, 0.1, 0.7, BRONZE, Common.METAL)
		Common.sheet(
			k,
			"Tessum ticker",
			frame,
			-7.6,
			7.6,
			95,
			145,
			0.95,
			0.07,
			{ 30, 20, 10 },
			{ AMBER, c.glow, { 255, 230, 180 } },
			0
		)
	end
	-- The mark: two slanted blades of unequal height, as the caps are.
	local MARK = {
		"##......",
		"###.....",
		"###.....",
		"###...##",
		"###..###",
		"###..###",
		"###..###",
	}
	for _, at in { { south, "+z" }, { west, "-z" }, { west, "-x" } } do
		Common.emblem(k, (Common.face(k, at[1] :: any, at[2] :: string)), 232, 2.1, MARK, c.glow)
	end
	-- One gold line up each outer corner, so that the blades stand out from every side.
	for _, at in
		{
			{ b[1], b[2], WEST },
			{ b[1], n[2], WEST },
			{ n[3], b[4], WEST },
			{ b[3], b[4], EAST },
			{ b[3], b[2] + 14, EAST },
		}
	do
		local x = if at[1] < cx then at[1] - 0.5 else at[1] + 0.5
		local z = if at[2] < cz then at[2] - 0.5 else at[2] + 0.5
		k.box(
			"TESSUM",
			"corner line",
			x - 0.55,
			74,
			z - 0.55,
			x + 0.55,
			at[3] - 2.6,
			z + 0.55,
			c.glow,
			FARLINE
		)
	end

	-- Lobby: black stone over the core and over the street wall, one gold slot of light in it.
	local core = { cx - 28, cz - 22, cx + 28, cz + 22 }
	local front = if cz < 0 then "-z" else "+z"
	for _, at in { { core, "+z" }, { core, "-z" }, { b, front } } do
		local frame, half = Common.face(k, at[1] :: any, at[2] :: string)
		local put = Common.put(k, frame)
		local street = at[1] == b
		local count = math.floor(2 * half / 7)
		for i = 0, count - 1 do
			local u = -count * 3.5 + i * 7
			if not (street and u + 7 > -12 and u < 12) then
				local high = if math.abs(u + 3.5) < 8 then 40 else 53.8
				put("Lobby", "black stone", u + 0.2, u + 6.8, 28.3, high, 0, 0.45, BLACK, Common.STONE)
				if street and i % 2 == 0 then
					put("Lobby", "gold seam", u - 0.15, u + 0.15, 28.3, 53.8, 0.45, 0.6, BRONZE, Common.METAL)
				end
			end
		end
		if street then
			put("Lobby", "black lintel", -12, 12, 42.4, 53.8, 0, 0.45, BLACK, Common.STONE)
			put("Lobby", "gold slot", -11.9, 11.9, 42.6, 44, 0.45, 0.6, c.glow, Common.LINE)
			put("Lobby", "gold slot", -0.6, 0.6, 44, 53.8, 0.45, 0.6, c.glow, Common.LINE)
		else
			put("Lobby", "gold slot", -6.9, 6.9, 40.3, 41.6, 0.1, 0.6, c.glow, Common.LINE)
			put("Lobby", "gold slot", -0.5, 0.5, 41.57, 53.8, 0, 0.6, c.glow, Common.LINE)
			put("Lobby", "black lintel", -7, 7, 41.5, 43, 0, 0.5, STEEL, Common.METAL)
			Common.lamp(k, frame, 0, 52, 0.6, c.glow, c.light, 24, 0.7)
		end
	end
end
