--!strict
-- Both bases: a team's house, 144 by 80. In front an entrance hall two storeys high with a gallery behind its upper
-- windows; behind the lobby wall the garage of the 15 spawn pads: rack walls, benches, high windows to the city. From the pads one sees three lit doorways, one for each way out:
-- the west side, the forecourt and the avenue side. A screen behind each doorway keeps the pads out of sight from
-- outside. The south base is the north one turned by 180 degrees.
local r = require("@lune/roblox")

local Facade = require("./Facade")
local Frame = require("../frame")
local Glass = require("../parts/Glass")
local Layout = require("../layout")

local V, CF = r.Vector3, r.CFrame

type Rgb = { number }

local TEAM: { Rgb } = { { 62, 118, 180 }, { 190, 104, 58 } }
local LIGHT: { Rgb } = { { 90, 180, 255 }, { 255, 160, 70 } }
local TONE = { "slate", "rust" }
local WALL: Rgb, DEEP: Rgb, BOARD: Rgb, STEEL: Rgb =
	{ 84, 88, 100 }, { 40, 44, 54 }, { 16, 18, 24 }, { 120, 126, 136 }
local COOL: Rgb, PALE: Rgb = { 224, 234, 255 }, { 160, 190, 235 }
local FLOOR: Rgb, STONE: Rgb, METAL: Rgb = { 92, 98, 108 }, { 98, 106, 118 }, { 150, 156, 166 }
-- The doorways through the lobby wall, in the base's own x, and the points each way out leads to (from +x to -x).
local DOORS = { 34, 0, -34 }
local SIGNS: { { { string } } } = { { { "D", "C" }, { "B" }, { "A" } }, { { "E", "A" }, { "B" }, { "C" } } }
local SignUnit = require("../../city/parts/SignUnit")

local SMOOTH = { material = "SmoothPlastic" }
local NEON = { material = "Neon", solid = false, shadow = false }

-- The team's mark in tubes: blue a square in a square, orange three rising bars.
local function drawMark(k: any, face: any, group: string, half: number, y: number, size: number, z: number)
	local put = Facade.put(k, face, group)
	local s = size / 2
	put("sign board", -s - 2, y - s - 2, z, s + 2, y + s + 2, z + 0.6, { 20, 22, 28 })
	local rgb = LIGHT[half]
	local thick = math.max(0.4, size / 24)
	local function line(x0, y0, x1, y1)
		Facade.tube(k, face, group, x0, y0, x1, y1, z - 0.15, rgb)
	end
	if half == 1 then
		for _, q in { s, s * 0.45 } do
			line(-q, y - q, q, y - q + thick)
			line(-q, y + q - thick, q, y + q)
			line(-q, y - q, -q + thick, y + q)
			line(q - thick, y - q, q, y + q)
		end
	else
		for i, high in { 0.45, 0.72, 1 } do
			-- +x is the reader's left: the bars rise to the right.
			local x = s - (i - 1) * s * 0.75
			line(x - s * 0.5, y - s, x, y - s + thick)
			line(x - s * 0.5, y - s + size * high - thick, x, y - s + size * high)
			line(x - s * 0.5, y - s, x - s * 0.5 + thick, y - s + size * high)
			line(x - thick, y - s, x, y - s + size * high)
		end
	end
end

local function mark(k: any, face: any, group: string, half: number, y: number, size: number, z: number)
	SignUnit.draw(k, "mark", function()
		drawMark(k, face, group, half, y, size, z)
	end)
end

return function(k: any)
	for half = 1, 2 do
		-- Given for the north base, whose middle is (0, -590); the plaza is towards +z.
		local frame = Layout.half(half)
		local group = `base{half}/1`
		local put = Facade.put(k, frame, group)
		local team, light, tone = TEAM[half], LIGHT[half], TONE[half]
		local t = Facade.TONES[tone]

		put("floor", -72, 27.9, -630, 72, 28.03, -550, FLOOR, SMOOTH)
		put("wall", -72, 28, -630, 72, 56, -627, t.wall)
		put("lining", -69, 28, -627, 69, 56, -626.8, WALL, SMOOTH)
		for _, side in { -1, 1 } do
			-- A way out at each side, 10 wide, right at the front of the entrance hall.
			local x = if side < 0 then -72 else 69
			put("wall", x, 28, -627, x + 3, 44, -563, t.wall)
			put("wall", x, 52, -627, x + 3, 56, -563, t.wall)
			put("wall", x, 44, -584, x + 3, 52, -563, t.wall)
			put("wall", x, 39, -563, x + 3, 56, -553, t.wall)
			put("wall", x, 28, -553, x + 3, 56, -550, t.wall)
			-- A band of window over head height, towards the towers: nobody outside sees a pad through it.
			local mid = frame * CF.new(x + 1.5, 0, 0) * CF.Angles(0, math.pi / 2, 0)
			for i = 0, 2 do
				local a = 584 + i * 14.4
				Glass.pane(k, mid, a, 44, a + 13.2, 52)
				put("mullion", x, 44, -a - 14.4, x + 3, 52, -a - 13.2, BOARD, SMOOTH)
			end
			put("mullion", x, 44, -584 - 0.01, x + 3, 52, -583, BOARD, SMOOTH)
			local face = if side < 0 then x + 3 else x
			put("lining", face, 28, -626.8, face - side * 0.2, 44, -584, WALL, SMOOTH)
			-- The doorway: a dark recess, a thin tube in it on the inner face.
			local inner = face - side * 0.25
			for _, z in { -563.4, -552.9 } do
				put("recess", face, 28, z - 0.4, inner, 39.5, z + 0.4, BOARD, SMOOTH)
				put("light", inner - side * 0.08, 28, z - 0.09, inner, 39, z + 0.09, PALE, NEON)
			end
			put("recess", face, 39, -563.8, inner, 40, -552.5, BOARD, SMOOTH)
			put("light", inner - side * 0.08, 39.3, -563.4, inner, 39.48, -552.9, PALE, NEON)
		end

		-- The front: a great door to the forecourt, the mark over it, windows of the gallery at both sides.
		put("wall", -69, 28, -553, -54, 56, -550, t.wall)
		put("wall", 54, 28, -553, 69, 56, -550, t.wall)
		put("wall", -12, 41, -553, 12, 56, -550, t.wall)
		local street = frame * CF.new(0, 0, -550) * CF.Angles(0, math.pi, 0)
		for _, side in { -1, 1 } do
			local x0, x1 = math.min(side * 12, side * 54), math.max(side * 12, side * 54)
			put("wall", x0, 28, -553, x1, 45, -550, t.wall)
			put("wall", x0, 53, -553, x1, 56, -550, t.wall)
			for i = 0, 2 do
				local a = x0 + i * 14
				Glass.pane(k, street * CF.new(0, 0, 1), -a - 12, 45, -a, 53)
				if i > 0 then
					put("wall", a - 2, 45, -553, a, 53, -550, t.wall)
				end
			end
		end
		Facade.tube(k, street, group, -11.5, 40.4, 11.5, 40.7, 0.3, light)
		-- The great door in a pale frame, a panel in the team's colour over it.
		for _, x in { -12, 8 } do
			put("door frame", x, 28, -550.05, x + 4, 45, -549.95, t.trim)
		end
		put("door frame", -12, 41, -550.05, 12, 45, -549.95, t.trim)
		put("team panel", -8, 45.5, -550.05, 8, 53, -549.95, team, SMOOTH)
		put("cap", -72, 56, -550, 72, 59.2, -549.7, t.trim)

		-- The lobby wall in front of the pads: three lit doorways in dark surrounds, each with its way's points on one
		-- board over it, and behind each a lit screen to walk round.
		put("lobby wall", -69, 40, -584, 69, 56, -582, WALL, SMOOTH)
		put("lobby wall", -69, 39, -584, 69, 40, -582, WALL, SMOOTH)
		for _, run in { { -69, -39 }, { -29, -5 }, { 5, 29 }, { 39, 69 } } do
			put("lobby wall", run[1], 28, -584, run[2], 39, -582, WALL, SMOOTH)
		end
		-- The team's one band, round the pad room.
		put("team band", -69, 41, -626.8, 69, 42.2, -626.6, team, SMOOTH)
		put("team band", -69, 46.4, -584.2, 69, 47.6, -584, team, SMOOTH)
		for _, x in { -69, 68.8 } do
			put("team band", x, 41, -626.6, x + 0.2, 42.2, -584, team, SMOOTH)
		end
		local pads = frame * CF.new(0, 0, -584)
		for i, x in DOORS do
			put("recess", x - 6.4, 28, -584.25, x - 5, 46, -584, BOARD, SMOOTH)
			put("recess", x + 5, 28, -584.25, x + 6.4, 46, -584, BOARD, SMOOTH)
			put("recess", x - 5, 39, -584.25, x + 5, 46, -584, BOARD, SMOOTH)
			Facade.neon(k, pads, group, x - 5.6, 28, x - 5.42, 39.6, -0.25, PALE)
			Facade.neon(k, pads, group, x + 5.42, 28, x + 5.6, 39.6, -0.25, PALE)
			Facade.neon(k, pads, group, x - 5.6, 39.42, x + 5.6, 39.6, -0.25, PALE)
			-- The route sign: the points this way leads to, on the door's own surround.
			local letters = SIGNS[half][i]
			for j, letter in letters do
				-- From the pads +x is on the reader's left.
				local at = x + (#letters - 1) * 2.4 - (j - 1) * 4.8
				Facade.letter(k, pads, group, letter, at, 43, 5, -0.6)
			end
			-- Light on the way beyond.
			local glow = put("lamp", x - 4, 39.6, -578, x + 4, 40, -577, COOL, NEON)
			put("lamp tray", x - 4.4, 40, -578.4, x + 4.4, 40.4, -576.6, STEEL, SMOOTH)
			k.light(glow, COOL, 22, 2)
		end
		for _, run in { { -57, -22 }, { -14, 14 }, { 22, 57 } } do
			local mid = (run[1] + run[2]) / 2
			put("screen", run[1], 28, -575, run[2], 46, -573, STONE)
			-- The team's mark on the screen's far side, towards the forecourt.
			local hall = frame * CF.new(mid, 0, -573) * CF.Angles(0, math.pi, 0)
			mark(k, hall, group, half, 40, 6, -0.3)
		end

		-- Behind each doorway a pale lit panel on the screen, with chevrons pointing the way round it.
		local face = frame * CF.new(0, 0, -575.2)
		for _, x in DOORS do
			put("way panel", x - 7, 29, -575.2, x + 7, 40, -575, { 132, 142, 160 }, SMOOTH)
			-- The arrows are a neon sign.
			SignUnit.draw(k, "arrow", function()
				for _, way in if x == 0 then { -1, 1 } else { math.sign(x) } do
					for _, up in { -1, 1 } do
						local turn = CF.Angles(0, 0, way * up * math.rad(45))
						local arm = frame * CF.new(x + way * 3, 33.5 + up, -575.3) * turn
						Frame.part(k, group, "light", r.Vector3.new(0.2, 2.8, 0.1), arm, PALE, NEON, face)
					end
				end
			end)
		end

		-- The garage: a wall of lockers at the back, long benches at the sides, great beams with white lamps.
		for _, x in { -55, -33, -11, 11, 33, 55 } do
			put("rack", x - 10, 28, -626.8, x + 10, 39, -624, DEEP, SMOOTH, "normal")
			put("rack top", x - 10.2, 39, -626.8, x + 10.2, 39.6, -623.8, STEEL, { material = "Metal" })
			for i = -2, 2 do
				put("rack groove", x + i * 4 - 0.1, 28.4, -624, x + i * 4 + 0.1, 38.6, -623.95, BOARD, SMOOTH)
			end
			put("light", x - 9, 39.62, -624.1, x + 9, 39.72, -623.95, PALE, NEON)
		end
		for _, x in { -58, 58 } do
			for _, z in { -614, -596 } do
				put("bench", x - 2.5, 28, z - 6, x + 2.5, 29.6, z + 6, DEEP, SMOOTH, "normal")
				put(
					"bench seat",
					x - 2.8,
					29.6,
					z - 6.3,
					x + 2.8,
					30.2,
					z + 6.3,
					{ 112, 88, 72 },
					{ material = "Wood" }
				)
			end
			put("locker block", x - 3, 28, -590, x + 3, 37, -585, STEEL, { material = "Metal" }, "normal")
		end
		for _, x in { -48, -16, 16, 48 } do
			put("beam", x - 2, 50, -626.8, x + 2, 56, -584, DEEP, SMOOTH)
		end

		-- The gallery behind the windows, and a stair up to it from the middle towards each side.
		put("gallery", -69, 40, -564, 69, 42, -553, STONE, SMOOTH, "normal")
		for _, side in { -1, 1 } do
			local function span(a: number, b: number): (number, number)
				return math.min(side * a, side * b), math.max(side * a, side * b)
			end
			local foot = frame * CF.new(side * 22, 28, -568) * CF.Angles(0, side * math.pi / 2, 0)
			Frame.stair(k, foot, group, 14, 28, 10, STONE)
			local x0, x1 = span(50, 58)
			put("gallery", x0, 40, -573, x1, 42, -564, STONE, SMOOTH, "normal")
			x0, x1 = span(8, 50)
			put("parapet", x0, 42, -564, x1, 45.4, -563, STONE, SMOOTH, "normal")
			x0, x1 = span(58, 69)
			put("parapet", x0, 42, -564, x1, 45.4, -563, STONE, SMOOTH, "normal")
		end
		put("parapet", -8, 42, -564, 8, 45.4, -563, STONE, SMOOTH, "normal")

		put("roof", -72, 56, -630, 72, 59, -550, t.wall)
		for _, x in { -32, 0, 32 } do
			for _, z in { -612, -594, -560 } do
				put(
					"lamp tray",
					x - 5,
					55.6,
					z - 1.2,
					x + 5,
					56,
					z + 1.2,
					STEEL,
					{ material = "Metal", solid = false }
				)
				local lamp = put("lamp", x - 4.6, 55.4, z - 0.8, x + 4.6, 55.6, z + 0.8, COOL, NEON)
				k.light(lamp, COOL, 44, 0.9)
			end
		end
		-- The pads, in the team's colour.
		for _, x in { -40, -20, 0, 20, 40 } do
			-- A pad faces the doorway nearest to it.
			local door = 0
			for _, at in DOORS do
				if math.abs(at - x) < math.abs(door - x) then
					door = at
				end
			end
			for _, z in { -618, -606, -594 } do
				-- Flush with the floor.
				local at = frame * V.new(x, 27.96, z)
				local towards = frame * V.new(door, 27.96, -583)
				local pad = k.part(
					group:gsub("/", ""),
					"spawn",
					{ 6, 0.2, 6 },
					CF.lookAt(at, towards),
					team,
					{ class = "SpawnLocation", material = "SmoothPlastic", solid = false }
				)
				pad.Neutral, pad.Duration = true, 0
			end
		end

		-- Above the roof the house steps up: the team's mark towards the plaza.
		local tower = frame * CF.new(0, 0, -600)
		Facade.tower(k, group, tower, 84, 44, 59, { style = "band", tone = tone, top = 120 }, 3 + half)
		mark(k, tower * CF.new(0, 0, 22) * CF.Angles(0, math.pi, 0), group, half, 94, 22, -0.8)
	end
end
