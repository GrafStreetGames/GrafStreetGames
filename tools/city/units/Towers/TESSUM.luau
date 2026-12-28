--!strict
-- TESSUM, north-east: the family tower in amber. Two blades with a gap between them, bridges and a lit lift in it.
local Common = require("./common")
local Family = require("./family")
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Marks = require("./marks")
local Palette = require("../../palette")
local Signs = require("./signs")

local STEEL = { 54, 56, 62 }
local BRONZE = { 168, 122, 64 }
local AMBER = { 214, 138, 52 }
local BLACK = { 34, 38, 50 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = table.clone(Palette.towers.TESSUM)
	c.glow = { 196, 112, 34 }
	local CF = k.CF
	local b = t.box
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local g0, g1 = cx - 10, cx + 10
	local FAR = Common.FAR_METAL
	local MARK = Marks.TESSUM
	Family.build(k, t, c.glow, MARK)
	local rect = Family.shaftRect(t)
	local corner = { -1, 1 }
	-- Each blade steps back on its outer side, at its own height. The two sides towards the plaza carry amber bands.
	local warm = { ["+z"] = true, ["-x"] = true }
	Family.shaft(
		k,
		{ rect[1], rect[2], g0, rect[4] },
		Family.ROOF,
		224,
		c.glow,
		2,
		{ corner = corner, amber = warm }
	)
	Family.shaft(k, { rect[1] + 5, rect[2], g0, rect[4] }, 224, 340, c.glow, 12, { amber = warm })
	Family.shaft(
		k,
		{ g1, rect[2], rect[3], rect[4] },
		Family.ROOF,
		188,
		c.glow,
		3,
		{ amber = { ["+z"] = true } }
	)
	Family.shaft(k, { g1, rect[2], rect[3] - 5, rect[4] }, 188, 292, c.glow, 13, { corner = corner })
	-- The crown: a stepped slant on each blade, highest at the outer edge; the lower one has a notch.
	for i = 0, 3 do
		local x = g0 - (i + 1) * 4.2
		k.box("TESSUM", "slant", x, 341.2, rect[2] + 2.4, x + 4.2, 344 + i * 5.4, rect[4] - 2.4, STEEL, FAR)
		k.box(
			"Gap",
			"slant edge",
			x,
			344 + i * 5.4,
			rect[2] + 2.4,
			x + 4.2,
			344.7 + i * 5.4,
			rect[4] - 2.4,
			c.glow,
			Common.LINE
		)
		local e = g1 + i * 4.2
		for _, half in { { rect[2] + 2.4, cz - 7 }, { cz + 7, rect[4] - 2.4 } } do
			k.box("TESSUM", "slant", e, 293.2, half[1], e + 4.2, 295 + i * 4, half[2], STEEL, FAR)
			k.box(
				"Gap",
				"slant edge",
				e,
				295 + i * 4,
				half[1],
				e + 4.2,
				295.7 + i * 4,
				half[2],
				c.glow,
				Common.LINE
			)
		end
	end
	for index, at in { { g0 - 15, 360.9, cz - 20 }, { rect[3] - 7, 307.7, cz + 20 } } do
		k.box(
			"TESSUM",
			"lamp post",
			at[1] - 0.4,
			at[2],
			at[3] - 0.4,
			at[1] + 0.4,
			at[2] + 14,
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
		k.box(
			lamp,
			"warning lamp",
			at[1] - 1.2,
			at[2] + 14,
			at[3] - 1.2,
			at[1] + 1.2,
			at[2] + 16.4,
			at[3] + 1.2,
			AMBER,
			Common.LINE
		)
	end
	for _, y in { 122, 170, 218, 256 } do
		for _, at in { { y, cz - 30 }, { y + 14, cz + 18 } } do
			local yy, za = at[1], at[2]
			k.box("TESSUM", "bridge", g0, yy, za, g1, yy + 3, za + 12, STEEL, FAR)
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
			for _, z in { za + 0.4, za + 11.6 } do
				k.box(
					"Gap",
					"bridge rail",
					g0,
					yy + 6.4,
					z - 0.25,
					g1,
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
	end

	-- The lift between two guide rails, and a counterweight on each side that goes the other way.
	for _, z in { cz - 9.2, cz + 9.2 } do
		k.box("TESSUM", "guide rail", cx - 0.5, 88, z - 0.5, cx + 0.5, 290, z + 0.5, STEEL, FAR)
		for y = 112, 272, 40 do
			k.box("Gap", "rail tie", g0 - 0.6, y, z - 0.3, g1 + 0.6, y + 0.6, z + 0.3, STEEL, Common.METAL)
		end
		k.box("TESSUM", "rail head", g0 - 0.6, 290, z - 1, g1 + 0.6, 292, z + 1, BRONZE, FAR)
	end
	local ride = { { "lift", Studs = 170, Seconds = 22, Wait = 5 } }
	local lift = k.mover("Tessum lift", CF.new(cx, 94, cz), ride, Common.SEEN)
	k.box(lift, "cabin floor", g0 + 2, 89, cz - 8, g1 - 2, 91, cz + 8, BRONZE, Common.METAL)
	k.box(
		lift,
		"cabin glass",
		g0 + 2.6,
		91,
		cz - 7.4,
		g1 - 2.6,
		101,
		cz + 7.4,
		AMBER,
		{ material = "Neon", solid = false, shadow = false, clear = 0.1 }
	)
	k.box(lift, "cabin roof", g0 + 2, 101, cz - 8, g1 - 2, 104, cz + 8, BRONZE, Common.METAL)
	for _, x in { g0 + 2.4, cx, g1 - 2.4 } do
		for _, z in { cz - 7.7, cz + 7.7 } do
			k.box(lift, "cabin bar", x - 0.35, 91, z - 0.35, x + 0.35, 101, z + 0.35, BLACK, Common.METAL)
		end
	end
	k.box(lift, "cabin lamp", cx - 1.5, 88.4, cz - 1.5, cx + 1.5, 89, cz + 1.5, AMBER, Common.LINE)
	local down = { { "lift", Studs = -146, Seconds = 22, Wait = 5 } }
	for index, z in { cz - 13, cz + 13 } do
		local weight = k.mover(`Tessum counterweight {index}`, CF.new(cx, 262, z), down, Common.SEEN)
		k.box(weight, "counterweight", cx - 3, 256, z - 1.6, cx + 3, 268, z + 1.6, STEEL, Common.METAL)
		k.box(weight, "weight mark", cx - 3.3, 261, z - 1.9, cx + 3.3, 263, z + 1.9, c.glow, Common.LINE)
		k.box("Gap", "weight cable", cx - 0.2, 88, z - 0.2, cx + 0.2, 290, z + 0.2, BLACK, Common.METAL)
		k.box("Gap", "weight head", g0 - 0.6, 290, z - 0.8, g1 + 0.6, 291.4, z + 0.8, STEEL, Common.METAL)
	end

	-- The one picture sign, on the higher blade towards the plaza (towards the south for the north tower).
	local frame = Common.face(k, { rect[1] + 5, rect[2], g0, rect[4] }, "+z")
	Signs.build(k, frame, t.name, 0, 250)
	-- A large picture sign over the lobby, on the front towards the plaza.
	do
		local b = t.box
		local at = { face = "+z" :: "+z", x = (b[1] + b[3]) / 2 + 24, y = Layout.UP + 21, z = b[4] + 1 }
		LiveSigns.place(k, "panel", at, { colour = "amber", wide = 18, high = 11, thick = 0.25 })
	end
end
