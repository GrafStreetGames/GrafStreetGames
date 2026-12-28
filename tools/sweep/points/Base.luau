--!strict
-- Both bases: a team's house, 144 by 80. In front an entrance hall two storeys high with a gallery behind its upper
-- windows; behind a solid lobby wall the 15 spawn pads, which nobody outside sees. Three ways out: the forecourt, the
-- avenue side and the west side. The south base is the north one turned by 180 degrees.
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
local FLOOR: Rgb, STONE: Rgb, METAL: Rgb = { 120, 118, 112 }, { 60, 62, 72 }, { 150, 156, 166 }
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

		put("floor", -72, 27.9, -630, 72, 28.03, -550, FLOOR, SMOOTH)
		-- The way from the pads to the doors, in the team's colour.
		for _, x in { -62, 62 } do
			put("floor line", x - 0.6, 28.03, -600, x + 0.6, 28.05, -556, team, SMOOTH)
		end
		put("floor line", -30, 28.03, -556.6, 30, 28.05, -555.4, team, SMOOTH)

		put("wall", -72, 28, -630, 72, 56, -627, t.wall)
		for _, x in { -72, 69 } do
			-- A way out at each side, 10 wide, in front of the lobby wall.
			put("wall", x, 28, -627, x + 3, 56, -570, t.wall)
			put("wall", x, 39, -570, x + 3, 56, -560, t.wall)
			put("wall", x, 28, -560, x + 3, 56, -550, t.wall)
			local out = if x < 0 then x else x + 3
			put("light", out - 0.15, 38.4, -569.6, out + 0.15, 38.65, -560.4, light, NEON)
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

		-- The lobby wall in front of the pads, and a second one behind each way through it.
		put("lobby wall", -56, 28, -581, 56, 56, -579, t.trim)
		put("lobby panel", -20, 30, -579.05, 20, 40, -578.8, t.deep, SMOOTH)
		local hall = frame * CF.new(0, 0, -578.8) * CF.Angles(0, math.pi, 0)
		mark(k, hall, group, half, 35, 6, -0.3)
		for _, side in { -1, 1 } do
			put(
				"lobby wall",
				side * 44 - (if side < 0 then 25 else 0),
				28,
				-588.5,
				side * 44 + (if side > 0 then 25 else 0),
				56,
				-586.5,
				t.trim
			)
			-- Great columns in the entrance hall.
			put("column", side * 10 - 2.5, 28, -572, side * 10 + 2.5, 56, -567, STONE, SMOOTH, "reinforced")
		end

		-- The gallery behind the windows, and a stair up to it at each side.
		put("gallery", -69, 40, -564, 69, 42, -553, STONE, SMOOTH, "normal")
		for _, side in { -1, 1 } do
			local x0, x1 = math.min(side * 8, side * 42), math.max(side * 8, side * 42)
			put("parapet", x0, 42, -564, x1, 45.4, -563, STONE, SMOOTH, "normal")
			local foot = frame * CF.new(side * 14, 28, -569) * CF.Angles(0, side * math.pi / 2, 0)
			Frame.stair(k, foot, group, 14, 28, 10, STONE)
			put(
				"gallery",
				math.min(side * 42, side * 52),
				40,
				-574,
				math.max(side * 42, side * 52),
				42,
				-564,
				STONE,
				SMOOTH,
				"normal"
			)
			put(
				"parapet",
				math.min(side * 52, side * 69),
				42,
				-564,
				math.max(side * 52, side * 69),
				45.4,
				-563,
				STONE,
				SMOOTH,
				"normal"
			)
		end
		put("parapet", -8, 42, -564, 8, 45.4, -563, STONE, SMOOTH, "normal")

		put("roof", -72, 56, -630, 72, 59, -550, t.wall)
		for _, x in { -40, 0, 40 } do
			for _, z in { -610, -568 } do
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
				k.light(lamp, Facade.WARM, 44, 1.3)
			end
		end
		-- Each pad's place is marked on the back wall in the team's colour.
		for _, x in { -40, -20, 0, 20, 40 } do
			put("team stripe", x - 0.4, 30, -627, x + 0.4, 46, -626.7, light, NEON)
			for _, z in { -618, -606, -594 } do
				local at = frame * V.new(x, 28.5, z)
				local towards = frame * V.new(x, 28.5, z + 1)
				local pad = k.part(
					group:gsub("/", ""),
					"spawn",
					{ 6, 1, 6 },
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
