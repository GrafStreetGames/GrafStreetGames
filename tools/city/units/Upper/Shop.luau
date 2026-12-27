--!strict
-- One shop front. Five kinds take turns: cafe, clothes, noodles, electronics, flowers, each with its own room, goods
-- and sign. With `depth` the building is hollow behind it and the shop is a real room behind clear glass; without,
-- it is a shallow display window. Both are closed by glass that has collision and is one pane per part
-- (`BreakablePane`), so nobody steps into a window that looks solid.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Sign = require("./ShopSign")

type Rgb = Lib.Rgb

local UP = Layout.UP

local FRAME: Rgb = { 46, 50, 60 }
local AWNINGS: { Rgb } =
	{ { 188, 86, 74 }, { 240, 232, 210 }, { 62, 128, 112 }, { 214, 166, 60 }, { 122, 146, 92 } }

type Room = { wall: Rgb, floor: Rgb, material: string, lamp: Rgb }
local ROOMS: { [string]: Room } = {
	cafe = {
		wall = { 226, 182, 130 },
		floor = { 150, 104, 66 },
		material = "WoodPlanks",
		lamp = { 184, 140, 92 },
	},
	clothes = {
		wall = { 236, 226, 214 },
		floor = { 196, 180, 160 },
		material = "Marble",
		lamp = { 176, 164, 144 },
	},
	noodles = {
		wall = { 188, 88, 62 },
		floor = { 112, 76, 62 },
		material = "WoodPlanks",
		lamp = { 186, 116, 70 },
	},
	electronics = {
		wall = { 66, 92, 122 },
		floor = { 84, 90, 104 },
		material = "SmoothPlastic",
		lamp = { 90, 160, 180 },
	},
	flowers = {
		wall = { 200, 222, 188 },
		floor = { 168, 154, 130 },
		material = "Limestone",
		lamp = { 164, 170, 130 },
	},
}

local PAINT = { material = "SmoothPlastic", solid = false, shadow = false }
local WOOD = { material = "WoodPlanks", solid = false, shadow = false }
local COUNTER = { material = "WoodPlanks", shadow = false }
local METAL = { material = "Metal", solid = false, shadow = false }
local GLASS = { material = "Glass", clear = 0.8, shadow = false }

local panes = 0

return function(
	k: Kit.Kit,
	f: Lib.Face,
	a0: number,
	a1: number,
	ground: number,
	seed: number,
	depth: number?,
	turn: number
)
	local j = (seed % 11) * 0.013 + (if f.way[1] ~= 0 then 0.05 else 0)
	local head = UP + ground - 3.1
	local ceiling = UP + ground - 2.2
	local trade = Sign.trades[turn % #Sign.trades + 1]
	local kind = trade.kind
	local room = ROOMS[kind]
	local back = -(depth or 1.6)
	local deep = depth ~= nil

	local function box(name: string, p0, p1, y0, y1, d0, d1, rgb, o: Kit.Options?): any
		return f.box("UpperShops", name, p0, p1, y0, y1, d0, d1, rgb, o or Lib.DECOR)
	end
	local function glow(name: string, p0, p1, y0, y1, d0, d1, rgb): any
		return f.box("Glow", name, p0, p1, y0, y1, d0, d1, rgb, Lib.GLOW)
	end
	-- Glass that stops players and shots, and can later be shot out. Never inside an area model.
	local holder: any = k.unit:FindFirstChild("Panes")
	if not holder then
		holder = k.I.new("Folder")
		holder.Name = "Panes"
		holder.Parent = k.unit
	end
	local function pane(p0, p1, y0, y1, name: string?)
		local made = box(name or "shop glass", p0, p1, y0, y1, -0.42, -0.24, { 186, 222, 232 }, GLASS)
		if made then
			panes += 1
			made:AddTag("BreakablePane")
			made.Parent = holder
		end
	end

	local wide = a1 - a0
	local doorLeft = seed % 2 == 0
	local door0 = if doorLeft then a0 + 0.3 else a1 - 4.3
	local door1 = door0 + 4
	local w0 = if doorLeft then door1 + 0.5 else a0 + 0.3
	local w1 = if doorLeft then a1 - 0.3 else door0 - 0.5
	local span = w1 - w0

	-- The room's own back wall and floor, and a light under the ceiling. Above it the fascia closes it.
	box(
		"shop base",
		a0 + 0.65 + j,
		a1 - 0.65 - j,
		UP - 0.05,
		ceiling - 0.05,
		back,
		back + 0.12,
		room.wall,
		PAINT
	)
	if deep then
		box(
			"shop floor",
			a0 + 0.02,
			a1 - 0.02,
			UP - 0.2,
			UP + 0.11 + j / 4,
			back + 0.15,
			-0.1,
			room.floor,
			{ material = room.material, solid = false, shadow = false }
		)
		glow(
			"shop lamp",
			a0 + 1.2,
			a1 - 1.2,
			ceiling - 0.42 - j,
			ceiling - 0.1 - j,
			back / 2 - 0.4,
			back / 2 + 0.4,
			room.lamp
		)
		glow(
			"shop lamp",
			a0 + 1.2,
			a1 - 1.2,
			ceiling - 1.15 - j,
			ceiling - 0.95 - j,
			back + 0.12,
			back + 0.3,
			room.lamp
		)
	end

	-- Stuff in the room: `at` from 0 to 1 along the window, depth from the back wall (`off`) and height above the floor.
	local function thing(
		name: string,
		at: number,
		w: number,
		y0: number,
		y1: number,
		off: number,
		d: number,
		rgb: Rgb,
		o: Kit.Options?
	): any
		local from = w0 + 0.2 + at * math.max(0, span - 0.4 - w)
		local d0 = back + 0.12 + off
		local d1 = math.min(d0 + d, -0.6)
		return box(name, from, from + w, UP + y0, UP + y1, d0, d1, rgb, o or PAINT)
	end
	-- A shallow window shows less than a room does.
	local function upTo(most: number, shallow: number): number
		return if deep then most else shallow
	end
	-- Shallow displays press everything into the niche.
	local function off(far: number, near: number): number
		return if deep then far else near
	end
	if span > 3 then
		if kind == "cafe" then
			thing("shelf", 0.5, span - 1, 5.6 + j, 5.9 + j, 0, off(1, 0.8), Lib.TIMBER, WOOD)
			for i = 0, upTo(3, 1) do
				thing(
					"cup",
					0.08 + i * upTo(28, 55) / 100,
					0.7,
					5.9 + j,
					6.9 + j + i % 2 * 0.4,
					0.05,
					off(0.7, 0.55),
					{ 244, 238, 224 }
				)
			end
			thing(
				"counter",
				0.15,
				span * 0.62,
				0,
				3.1 + j,
				off(2.2, 0.1),
				off(1.6, 0.7),
				Lib.TIMBER,
				if deep then COUNTER else WOOD
			)
			thing(
				"counter top",
				0.14,
				span * 0.66,
				3.1 + j,
				3.45 + j,
				off(2.05, 0.05),
				off(1.9, 0.85),
				Lib.EDGE
			)
			thing("machine", 0.3, 1.8, 3.45 + j, 5 + j, off(2.4, 0.15), off(1.1, 0.6), { 72, 76, 86 }, METAL)
			if deep then
				thing(
					"machine",
					0.33,
					1,
					5 + j,
					5.4 + j,
					off(2.6, 0.2),
					off(0.7, 0.5),
					{ 214, 138, 44 },
					METAL
				)
				for _, at in { 0.12, 0.82 } do
					thing("table foot", at, 0.4, 0, 2.3, -back - 3.4, 0.4, Lib.STEEL, METAL)
					thing("table", at, 2.1, 2.3, 2.6, -back - 4.2, 2.1, Lib.EDGE)
				end
			end
		elseif kind == "clothes" then
			local cloth: { Rgb } =
				{ { 224, 104, 72 }, { 58, 142, 132 }, { 240, 232, 208 }, { 228, 178, 60 }, { 88, 112, 150 } }
			-- The rail runs into the piers that hold it.
			local rail = back + 0.12 + off(2.4, 0.4)
			box(
				"rail",
				w0 - 0.4,
				w0 + span + 0.4,
				UP + 6.5 + j,
				UP + 6.7 + j,
				rail,
				rail + 0.2,
				Lib.STEEL,
				METAL
			)
			for i = 0, upTo(4, 2) do
				thing(
					"garment",
					0.2 + i * upTo(15, 30) / 100,
					1,
					2.6 + (seed + i) % 3 * 0.6,
					6.5 + j,
					off(1.9 + i % 2 * 0.05, 0.2 + i % 2 * 0.05),
					off(1.2, 0.6),
					cloth[(seed + i) % #cloth + 1],
					{ material = "Fabric", solid = false, shadow = false }
				)
			end
			local at = if seed % 3 == 0 then 0 else 1
			thing("mannequin legs", at, 0.9, 0, 2.6, off(-back - 3, 0.3), 0.6, { 60, 70, 96 })
			thing("mannequin body", at, 1.5, 2.6, 4.9, off(-back - 3.1, 0.25), 0.8, cloth[seed % #cloth + 1])
			thing("mannequin head", at, 0.9, 5, 5.9, off(-back - 3.05, 0.28), 0.7, { 236, 228, 216 })
			thing(
				"table",
				0.45,
				math.min(span * 0.4, 4),
				0,
				2 + j,
				off(5, 0),
				off(2, 0.5),
				Lib.EDGE,
				if deep then COUNTER else PAINT
			)
			thing(
				"folded",
				0.42,
				1.2,
				2 + j,
				2.9 + j,
				off(5.3, 0.05),
				off(1.1, 0.4),
				cloth[(seed + 2) % #cloth + 1]
			)
			if deep then
				thing(
					"folded",
					0.56,
					1.2,
					2 + j,
					2.6 + j,
					off(5.4, 0.08),
					off(1, 0.4),
					cloth[(seed + 3) % #cloth + 1]
				)
			end
		elseif kind == "noodles" then
			thing("shelf", 0.5, span - 1, 5.4 + j, 5.7 + j, 0, off(1, 0.7), Lib.TIMBER, WOOD)
			for i = 0, upTo(2, 1) do
				thing(
					"bowl",
					0.14 + i * 0.36,
					1.3,
					5.7 + j,
					6.4 + j + i % 2 * 0.2,
					0.05,
					off(0.9, 0.55),
					{ 240, 232, 214 }
				)
			end
			thing(
				"counter",
				0.5,
				span - 1.4,
				0,
				3.2 + j,
				off(2.6, 0.05),
				off(1.3, 0.75),
				{ 126, 62, 46 },
				if deep then COUNTER else WOOD
			)
			thing(
				"counter top",
				0.5,
				span - 1,
				3.2 + j,
				3.5 + j,
				off(2.45, 0),
				off(1.8, 0.9),
				Lib.TIMBER,
				WOOD
			)
			thing("pot", 0.22, 1.7, 3.5 + j, 5 + j, off(2.7, 0.15), off(1.1, 0.6), { 130, 134, 142 }, METAL)
			for i = 0, upTo(2, 1) do
				local at = 0.12 + i * upTo(38, 70) / 100
				local from = w0 + 0.2 + at * math.max(0, span - 1.4)
				-- In front of the back wall, which is near in a shallow window.
				local d = math.max(-2.4, back + 0.2)
				local deepest = math.min(d + 1, -0.6)
				glow("lantern", from, from + 1, UP + 6.9 + j, UP + 8.3 + j, d, deepest, { 176, 62, 36 })
				box(
					"cord",
					from + 0.45,
					from + 0.55,
					UP + 8.3 + j,
					ceiling,
					d + 0.3,
					d + 0.4,
					Lib.STEEL,
					METAL
				)
				if deep then
					thing("stool", at, 1.1, 0, 1.9, -back - 4.6, 1.1, { 176, 70, 48 })
				end
			end
		elseif kind == "electronics" then
			local screens: { Rgb } = { { 40, 130, 156 }, { 56, 96, 170 }, { 60, 150, 120 }, { 180, 110, 60 } }
			for i = 0, upTo(2, 1) do
				local from = w0 + 0.5 + i * (span - 1) / upTo(3, 2)
				local w = (span - 1) / upTo(3, 2) - 0.6
				local y0 = 4.2 + (seed + i) % 3 * 0.55
				if deep then
					box(
						"screen frame",
						from - 0.15,
						from + w + 0.15,
						UP + y0 - 0.15,
						UP + y0 + 2.55,
						back + 0.12,
						back + 0.3,
						FRAME,
						METAL
					)
				end
				glow(
					"shop screen",
					from,
					from + w,
					UP + y0,
					UP + y0 + 2.4,
					back + 0.3,
					back + 0.4,
					screens[(seed + i) % #screens + 1]
				)
			end
			if deep then
				thing("bench", 0.5, span - 2, 0, 2 + j, 0.2, off(1.8, 0.7), Lib.EDGE, COUNTER)
			end
			for i = 0, upTo(1, 0) do
				local at = 0.15 + i * 0.7
				thing(
					"plinth",
					at,
					1.6,
					0,
					3 + i * 0.5,
					off(-back - 4.4, 0.35),
					off(1.6, 0.55),
					{ 226, 228, 232 }
				)
				thing(
					"device",
					at,
					1,
					3 + i * 0.5,
					4 + i * 0.5,
					off(-back - 4.1, 0.45),
					off(0.8, 0.35),
					{ 46, 56, 74 },
					METAL
				)
				thing(
					"device light",
					at,
					0.6,
					4 + i * 0.5,
					4.25 + i * 0.5,
					off(-back - 4, 0.5),
					0.3,
					{ 130, 214, 224 },
					Lib.GLOW
				)
			end
		else
			local blooms: { Rgb } =
				{ { 232, 90, 80 }, { 244, 196, 60 }, { 240, 236, 228 }, { 236, 128, 90 }, { 232, 110, 140 } }
			for step = 0, upTo(2, 1) do
				local y = 1 + step * 1.3
				thing(
					"stand",
					0.5,
					span - 1.2 - step * 0.3,
					0,
					y,
					off(0.1 + (2 - step) * 1.1, 0.05 + (2 - step) * 0.25),
					off(1.1, 0.3),
					Lib.TIMBER,
					WOOD
				)
				for i = 0, upTo(2, 1) do
					local at = 0.1 + i * upTo(37, 66) / 100 + step % 2 * 0.08
					local far = off(0.25 + (2 - step) * 1.1, 0.05 + (2 - step) * 0.25)
					thing("pot", at, 1.3, y, y + 0.7, far, off(0.85, 0.3), Lib.STEEL, WOOD)
					thing(
						"bloom",
						at,
						0.85,
						y + 0.7,
						y + 1.35 + i % 2 * 0.3,
						far + 0.04,
						off(0.7, 0.24),
						blooms[(seed + i + step * 2) % #blooms + 1]
					)
				end
			end
		end
	end

	-- The front: a riser, glazing bars, the glass, and a glazed door that stays shut.
	box("riser", w0, w1, UP - 0.08, UP + 1.1 + j, -0.55, -0.06, FRAME, PAINT)
	if deep then
		local count = math.max(1, math.floor(span / 11 + 0.5))
		for n = 0, count - 1 do
			local p0, p1 = w0 + n * span / count, w0 + (n + 1) * span / count
			pane(
				p0 + (if n == 0 then 0 else 0.15),
				p1 - (if n == count - 1 then 0 else 0.15),
				UP + 1.1 + j,
				head
			)
			if n > 0 then
				box("mullion", p0 - 0.15, p0 + 0.15, UP + 1.1 + j, head, -0.5, -0.18, FRAME, PAINT)
			end
		end
		box("door rail", door0 + 0.15, door1 - 0.15, UP + 3.5, UP + 3.9, -0.24, -0.1, Lib.TIMBER, WOOD)
		box("door step", door0, door1, UP - 0.12, UP + 0.2 + j / 6, -0.55, 0.02, FRAME, PAINT)
	else
		pane(w0, w1, UP + 1.1 + j, head)
	end
	local jamb = if doorLeft then door1 else door0 - 0.5
	box("jamb", jamb, jamb + 0.5, UP - 0.03, head, -0.55, 0.05, FRAME, PAINT)
	-- The way in: parts named "door", with their middle 4 above the floor.
	pane(door0 + 0.15, door1 - 0.15, UP + 0.14, UP + 7.86, "door")
	pane(door0 + 0.15, door1 - 0.15, UP + 8.1, head)
	box("transom bar", door0 + 0.15, door1 - 0.15, UP + 7.86, UP + 8.1, -0.5, -0.18, FRAME, PAINT)
	box("head", a0 - 0.17, a1 + 0.17, head, ceiling, -0.55, 0.14 + j / 6, FRAME, PAINT)

	local signWide = math.min(wide - 1.6, 9.4)
	Sign.shop(k, f, (a0 + a1) / 2, UP + ground - 2.55, signWide, trade, turn, deep)

	-- An awning, lifting a little in the wind where one walks close by.
	if seed % 3 ~= 2 then
		local colour = AWNINGS[seed % #AWNINGS + 1]
		local ax, az = f.point((a0 + a1) / 2, 0.2)
		local yaw = math.atan2(f.way[1], f.way[2])
		local long = wide - 0.6
		if
			Lib.clear(
				ax - long / 2 - 2.8,
				UP + 8,
				az - long / 2 - 2.8,
				ax + long / 2 + 2.8,
				UP + 11,
				az + long / 2 + 2.8
			)
		then
			local still = math.abs(ax) > 250 or math.abs(az) > 340
			local group = if still
				then "UpperShops"
				else k.mover(
					"awning",
					k.CF.new(ax, UP + 10.2, az) * k.CF.Angles(0, yaw + math.pi / 2, 0),
					{ { "sway", Degrees = 2.2, Seconds = 4.5 + seed % 5 * 0.4 } },
					{ range = 170, phase = seed * 0.9 }
				)
			local at = k.CF.new(k.V.new(ax, UP + 9.8, az), k.V.new(ax + f.way[1], UP + 9.1, az + f.way[2]))
			local cloth = { material = "Fabric", solid = false }
			k.part(group, "awning", { long, 0.3, 2.8 }, at * k.CF.new(0, 0, -1.3), colour, cloth)
			k.part(
				group,
				"valance",
				{ long, 0.8, 0.2 },
				at * k.CF.new(0, -0.45, -2.75),
				Lib.mix(colour, FRAME, 0.25),
				cloth
			)
		end
	end
end
