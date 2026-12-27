--!strict
-- What a storey of a tower is used for, built into its walls: reception, office bays, server hall and canteen. All of
-- it stands against the walls of the core room, clear of the doors, the stairs and the windows.
local Common = require("./common")
local Kit = require("../../kit")

type Rgb = { number }

local Interior = {}

local TIMBER, WARMWOOD = { 150, 108, 72 }, { 184, 140, 96 }
local PALE, DARK, STEEL = { 222, 218, 208 }, { 62, 68, 80 }, { 128, 134, 146 }
local LEAF, LEAF2 = { 84, 134, 62 }, { 112, 160, 74 }
local SCREEN = { 150, 196, 214 }

local SOFT = { material = "SmoothPlastic" } :: Kit.Options
local DECOR = Common.SMOOTH
local LINE = Common.LINE

-- A flat mark on an inner wall: a dark board and the logo, `d` studs out from the wall.
local function mark(k: Kit.Kit, frame: any, y: number, cell: number, rows: { string }, rgb: Rgb)
	local put = Common.put(k, frame)
	local wide, high = #rows[1] * cell, #rows * cell
	put(
		"Inside",
		"logo board",
		-wide / 2 - 1,
		wide / 2 + 1,
		y - high / 2 - 1,
		y + high / 2 + 1,
		0,
		0.2,
		DARK,
		DECOR
	)
	Common.blocks(rows, function(a, b, first, last)
		put(
			"Inside",
			"logo",
			-wide / 2 + a * cell,
			-wide / 2 + b * cell,
			y + high / 2 - last * cell,
			y + high / 2 - first * cell,
			0.2,
			0.4,
			rgb,
			LINE
		)
	end)
end

-- The wall of the core room on side `e` (-1 west, 1 east): u runs along it, d comes into the room.
local function wall(k: Kit.Kit, cx: number, cz: number, e: number): any
	return k.CF.new(cx + e * 28.13, 0, cz) * Common.yaw(k, if e < 0 then "+x" else "-x")
end

-- The z ranges of each side wall that no door breaks, as u in that wall's frame (u runs -z on the west, +z on the east).
local FREE = { [-1] = { -28, 4 }, [1] = { -28, 3 } }

local function reception(k: Kit.Kit, rows: { string }, glow: Rgb, y: number, cx: number, cz: number)
	-- A desk on both faces of the lobby spine, the logo above it.
	for _, s in { -1, 1 } do
		local frame = k.CF.new(cx, 0, cz + s * 2.5) * Common.yaw(k, if s < 0 then "-z" else "+z")
		local put = Common.put(k, frame)
		put("Inside", "desk", -8, 8, y, y + 3, 0, 2.6, WARMWOOD, SOFT)
		put("Inside", "desk top", -8.4, 8.4, y + 3, y + 3.4, 0, 3, PALE, SOFT)
		put("Inside", "desk light", -7.6, 7.6, y + 0.4, y + 0.7, 2.6, 2.75, glow, LINE)
		for _, u in { -4.5, 4.5 } do
			put("Inside", "desk screen", u - 1.2, u + 1.2, y + 3.4, y + 5, 1.2, 1.4, SCREEN, LINE)
		end
		mark(k, frame, y + 8.4, 0.6, rows, glow)
	end
	-- Planted beds along both side walls.
	for _, e in { -1, 1 } do
		local put = Common.put(k, wall(k, cx, cz, e))
		local a, b = FREE[e][1], FREE[e][2]
		put("Inside", "bed", a, b, y, y + 1.8, 0, 3.2, PALE, SOFT)
		put("Inside", "bed seat", a, b, y + 1.8, y + 2.1, 2.2, 3.6, TIMBER, SOFT)
		local n = math.floor((b - a) / 5)
		for i = 0, n - 1 do
			local u = a + 0.5 + i * 5
			local high = 3.4 + (i * 7 % 3) * 1.1
			put(
				"Inside",
				"leaves",
				u,
				u + 3.6,
				y + 1.8,
				y + high,
				0.2,
				2.1,
				if i % 2 == 0 then LEAF else LEAF2,
				{
					material = "Grass",
					solid = false,
				}
			)
		end
	end
end

local function offices(k: Kit.Kit, glow: Rgb, y: number, cx: number, cz: number)
	for _, e in { -1, 1 } do
		local put = Common.put(k, wall(k, cx, cz, e))
		local a, b = FREE[e][1], FREE[e][2]
		local wide = (b - a) / 3
		put("Inside", "bay wall", a, b, y + 4.8, y + 9.2, 0, 0.2, { 90, 112, 132 }, DECOR)
		for i = 0, 2 do
			local u = a + i * wide
			put("Inside", "desk", u + 0.8, u + wide - 0.8, y + 2.4, y + 2.8, 0, 3, PALE, SOFT)
			put("Inside", "desk side", u + 0.8, u + 1.2, y, y + 2.4, 0, 2.8, STEEL, SOFT)
			put("Inside", "desk side", u + wide - 1.2, u + wide - 0.8, y, y + 2.4, 0, 2.8, STEEL, SOFT)
			put("Inside", "monitor", u + 2.6, u + wide - 2.6, y + 3.2, y + 4.6, 0.2, 0.5, SCREEN, LINE)
			put("Inside", "bay light", u + 1.4, u + wide - 1.4, y + 8.6, y + 8.9, 0.2, 0.5, glow, LINE)
		end
		for i = 0, 3 do
			local u = a + i * wide
			put("Inside", "partition post", u - 0.3, u + 0.3, y, y + 7, 0, 0.6, STEEL, SOFT)
			put("Inside", "partition", u - 0.15, u + 0.15, y + 0.4, y + 6.6, 0.6, 3.6, { 150, 196, 210 }, {
				material = "Glass",
				clear = 0.55,
			})
		end
	end
end

local function servers(k: Kit.Kit, glow: Rgb, y: number, cx: number, cz: number)
	for _, e in { -1, 1 } do
		local put = Common.put(k, wall(k, cx, cz, e))
		local a, b = FREE[e][1], FREE[e][2]
		local n = math.floor((b - a) / 5)
		local wide = (b - a) / n
		put("Inside", "rack plinth", a, b, y, y + 0.6, 0, 3.4, STEEL, SOFT)
		for i = 0, n - 1 do
			local u = a + i * wide
			put(
				"Inside",
				"rack",
				u + 0.3,
				u + wide - 0.3,
				y + 0.6,
				y + 8.6,
				0,
				3,
				DARK,
				{ material = "Metal" }
			)
			for row = 0, 1 do
				local at = y + 2.6 + row * 3.4
				local lit = if (i + row) % 4 == 0 then { 120, 220, 150 } else glow
				local from = u + 0.8 + ((i * 3 + row) % 3) * 0.6
				put("Inside", "rack light", from, from + 1.6, at, at + 0.25, 3, 3.1, lit, LINE)
			end
		end
		put("Inside", "cable tray", a, b, y + 9.6, y + 10.2, 0, 3.4, STEEL, DECOR)
		put("Inside", "tray light", a, b, y + 9.3, y + 9.6, 2.9, 3.2, { 170, 190, 200 }, LINE)
	end
end

local function canteen(k: Kit.Kit, glow: Rgb, y: number, cx: number, cz: number)
	do
		local put = Common.put(k, wall(k, cx, cz, -1))
		local a, b = FREE[-1][1], FREE[-1][2]
		put("Inside", "back wall", a, b, y, y + 10, 0, 0.3, WARMWOOD, DECOR)
		for _, at in { 5, 7.4 } do
			put("Inside", "shelf", a + 1, b - 1, y + at, y + at + 0.3, 0.3, 1.3, PALE, DECOR)
			put(
				"Inside",
				"shelf light",
				a + 1,
				b - 1,
				y + at - 0.25,
				y + at,
				0.3,
				0.6,
				{ 255, 214, 150 },
				LINE
			)
			for i = 0, 3 do
				local u = a + 2 + i * 7.6
				put(
					"Inside",
					"jar",
					u,
					u + 1,
					y + at + 0.3,
					y + at + 1.5,
					0.5,
					1.2,
					if i % 3 == 0 then glow else SCREEN,
					DECOR
				)
			end
		end
		put("Inside", "counter", a, b, y, y + 3.1, 1.8, 3.8, TIMBER, SOFT)
		put("Inside", "counter top", a - 0.2, b + 0.2, y + 3.1, y + 3.5, 1.6, 4.2, PALE, SOFT)
		put("Inside", "counter light", a + 0.5, b - 0.5, y + 0.5, y + 0.8, 3.8, 3.95, glow, LINE)
		for u = a + 3, b - 3, 5 do
			put("Inside", "stool", u - 0.7, u + 0.7, y + 1.8, y + 2.2, 4.8, 6.2, glow, DECOR)
			put("Inside", "stool leg", u - 0.2, u + 0.2, y, y + 1.8, 5.3, 5.7, STEEL, DECOR)
		end
	end
	local put = Common.put(k, wall(k, cx, cz, 1))
	local a, b = FREE[1][1], FREE[1][2]
	local wide = (b - a) / 3
	for i = 0, 2 do
		local u = a + i * wide
		put("Inside", "booth back", u, u + wide, y, y + 5, 0, 0.8, { 168, 92, 72 }, SOFT)
		put("Inside", "booth seat", u + 0.6, u + wide - 0.6, y, y + 2, 0.8, 3, { 186, 108, 84 }, SOFT)
		put(
			"Inside",
			"booth lamp",
			u + wide / 2 - 1,
			u + wide / 2 + 1,
			y + 7,
			y + 7.4,
			0,
			1.2,
			{ 255, 214, 150 },
			LINE
		)
	end
	for i = 0, 3 do
		local u = a + i * wide
		put("Inside", "booth side", u - 0.3, u + 0.3, y, y + 6, 0, 3.4, TIMBER, SOFT)
	end
end

-- The use of one storey (1 the lobby .. 4), a moving screen on the far wall of the core room and the logo on the other.
function Interior.build(
	k: Kit.Kit,
	name: string,
	rows: { string },
	glow: Rgb,
	level: number,
	y: number,
	cx: number,
	cz: number
)
	if level == 1 then
		reception(k, rows, glow, y, cx, cz)
		-- The lobby is open to north and south: no wall there for a screen.
		return
	elseif level == 2 then
		offices(k, glow, y, cx, cz)
	elseif level == 3 then
		servers(k, glow, y, cx, cz)
	else
		canteen(k, glow, y, cx, cz)
	end
	-- North wall of the room: door at x +6..+18. South wall: door at -18..-6.
	local north = k.CF.new(cx - 12, 0, cz - 31) * Common.yaw(k, "+z")
	local south = k.CF.new(cx + 12, 0, cz + 31) * Common.yaw(k, "-z")
	local frame = north
	if level % 2 == 0 then
		frame = south
	end
	local put = Common.put(k, frame)
	put("Inside", "screen frame", -9, 9, y + 3.4, y + 10.6, 0, 0.2, DARK, DECOR)
	Common.sheet(
		k,
		`{name} screen {level}`,
		frame,
		-8.5,
		8.5,
		y + 3.9,
		y + 10.1,
		0.35,
		0.12,
		{ 30, 52, 74 },
		{ glow, { 222, 236, 240 }, { 92, 140, 170 } },
		0.05
	)
end

return Interior
