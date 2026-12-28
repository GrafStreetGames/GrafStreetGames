--!strict
-- Both bases: a team's house, 144 by 80. In front an entrance hall two storeys high with a gallery behind its upper
-- windows; behind the lobby wall the 15 spawn pads. From the pads one sees three lit doorways, one for each way out:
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
local FLOOR: Rgb, STONE: Rgb, METAL: Rgb = { 120, 118, 112 }, { 92, 96, 108 }, { 150, 156, 166 }
local INSIDE: { Rgb } = { { 140, 152, 170 }, { 172, 148, 128 } }
-- The doorways through the lobby wall, in the base's own x, and the points each way out leads to (from +x to -x).
local DOORS = { 34, 0, -34 }
local SIGNS: { { { string } } } = { { { "D", "C" }, { "B" }, { "A" } }, { { "E", "A" }, { "B" }, { "C" } } }
local SMOOTH = { material = "SmoothPlastic" }
local NEON = { material = "Neon", solid = false, shadow = false }

-- The team's mark in tubes: blue a square in a square, orange three rising bars.
local function mark(k: any, face: any, group: string, half: number, y: number, size: number, z: number)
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

return function(k: any)
	for half = 1, 2 do
		-- Given for the north base, whose middle is (0, -590); the plaza is towards +z.
		local frame = Layout.half(half)
		local group = `base{half}/1`
		local put = Facade.put(k, frame, group)
		local team, light, tone = TEAM[half], LIGHT[half], TONE[half]
		local t = Facade.TONES[tone]
		local inside = INSIDE[half]

		put("floor", -72, 27.9, -630, 72, 28.03, -550, FLOOR, SMOOTH)
		-- The way from the pads to the doors, in the team's colour.
		for _, x in { -62, 62 } do
			put("floor line", x - 0.6, 28.03, -600, x + 0.6, 28.05, -556, team, SMOOTH)
		end
		put("floor line", -30, 28.03, -556.6, 30, 28.05, -555.4, team, SMOOTH)

		put("wall", -72, 28, -630, 72, 56, -627, t.wall)
		put("lining", -69, 28, -627, 69, 56, -626.8, inside, SMOOTH)
		for _, side in { -1, 1 } do
			-- A way out at each side, 10 wide, right at the front of the entrance hall.
			local x = if side < 0 then -72 else 69
			put("wall", x, 28, -627, x + 3, 56, -563, t.wall)
			put("wall", x, 39, -563, x + 3, 56, -553, t.wall)
			put("wall", x, 28, -553, x + 3, 56, -550, t.wall)
			local face = if side < 0 then x + 3 else x
			put("lining", face, 28, -626.8, face + side * -0.2, 56, -584, inside, SMOOTH)
			for _, at in { x - 0.15, x + 3.15 } do
				put("light", at - 0.15, 28, -563.2, at + 0.15, 39, -562.9, light, NEON)
				put("light", at - 0.15, 28, -553.1, at + 0.15, 39, -552.8, light, NEON)
				put("light", at - 0.15, 39, -563.2, at + 0.15, 39.3, -552.8, light, NEON)
			end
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

		-- The lobby wall in front of the pads: three tall lit doorways, and behind each a screen to walk round.
		put("lobby wall", -69, 39, -584, 69, 56, -582, inside, SMOOTH)
		for _, run in { { -69, -39 }, { -29, -5 }, { 5, 29 }, { 39, 69 } } do
			put("lobby wall", run[1], 28, -584, run[2], 39, -582, inside, SMOOTH)
		end
		local pads = frame * CF.new(0, 0, -584)
		local hall = frame * CF.new(0, 0, -573) * CF.Angles(0, math.pi, 0)
		for i, x in DOORS do
			-- The frame in the team's colour and its light, both towards the pads.
			Facade.tube(k, pads, group, x - 5.5, 28, x - 5, 39.5, -0.15, light)
			Facade.tube(k, pads, group, x + 5, 28, x + 5.5, 39.5, -0.15, light)
			Facade.tube(k, pads, group, x - 5.5, 39, x + 5.5, 39.5, -0.15, light)
			local glow = put("light", x - 4, 38.7, -583.3, x + 4, 39, -582.7, light, NEON)
			k.light(glow, light, 22, 1.4)
			put("floor line", x - 1, 28.03, -600, x + 1, 28.06, -576, team, SMOOTH)
			-- The route sign over the doorway: the points this way leads to.
			local letters = SIGNS[half][i]
			for j, letter in letters do
				-- From the pads +x is on the reader's left.
				local at = x + (#letters - 1) * 3.5 - (j - 1) * 7
				Facade.letter(k, pads, group, letter, at, 45, 7, -0.6)
			end
			-- And again over the doorway's far side, for one coming back in.
			Facade.tube(k, hall, group, -x - 5, 39.4, -x + 5, 39.8, -0.15 - 11, light)
		end
		for _, run in { { -57, -22 }, { -14, 14 }, { 22, 57 } } do
			put("screen", run[1], 28, -575, run[2], 46, -573, t.trim)
			put("screen panel", run[1] + 2, 30, -575.2, run[2] - 2, 40, -575, t.deep, SMOOTH)
			local mid = (run[1] + run[2]) / 2
			put("light", run[1] + 3, 29, -575.3, run[2] - 3, 29.25, -575.05, light, NEON)
			-- The team's mark on the screen's far side, towards the forecourt.
			mark(k, hall * CF.new(-mid, 0, 0), group, half, 40, 6, -0.3)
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
		for _, x in { -48, -16, 16, 48 } do
			for _, z in { -610, -592, -560 } do
				put(
					"lamp tray",
					x - 3.6,
					55.6,
					z - 1.6,
					x + 3.6,
					56,
					z + 1.6,
					METAL,
					{ material = "Metal", solid = false }
				)
				local lamp = put("lamp", x - 3, 55.4, z - 1, x + 3, 55.6, z + 1, Facade.WARM, NEON)
				k.light(lamp, Facade.WARM, 40, 1)
			end
		end
		-- Each pad's place is marked on the back wall in the team's colour.
		for _, x in { -40, -20, 0, 20, 40 } do
			put("team stripe", x - 0.4, 30, -626.8, x + 0.4, 46, -626.5, light, NEON)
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
