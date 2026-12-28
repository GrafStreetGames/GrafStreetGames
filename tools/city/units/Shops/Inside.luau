--!strict
-- What stands and hangs inside a shop room: six kinds of shop, each with its own floor, walls, lamp and props, so that
-- one is told from another at a glance. Walls, ceiling and floor are painted on their faces (a SurfaceGui that does
-- not take the night's dark), so a room is lit without a single real light. Not a unit: Rooms.build calls it.
local Kit = require("../../kit")

type Rgb = { number }

export type Wall = "back" | "low" | "high"
-- A box standing against a wall: `u` runs along the wall (the back wall: along the front; a side wall: the depth, from
-- -deep to 0), `t` out from the wall into the room.
export type Place = (
	name: string,
	wall: Wall,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	t0: number,
	t1: number,
	rgb: Rgb,
	options: any?
) -> any
export type Span = { number } -- u0, u1: a free stretch of wall, the longest there is
export type Room = {
	place: Place,
	face: (wall: Wall) -> string, -- the side of a part on that wall that looks into the room
	y: number,
	seed: number,
}

export type Kind = {
	name: string,
	floor: Rgb,
	material: string,
	joint: Rgb, -- the pattern on the floor
	tiles: number, -- studs from joint to joint
	wall: Rgb,
	foot: Rgb, -- the lower band of the wall
	ceiling: Rgb,
	lamp: Rgb, -- for Neon
	light: Rgb, -- the pool it paints
	goods: { Rgb },
}

local Inside = {}

local DECOR = { solid = false, shadow = false }
local SOLID = { shadow = false }
local GLOW = { material = "Neon", solid = false, shadow = false }
local METAL = { material = "Metal", solid = false, shadow = false }

Inside.kinds = {
	{
		name = "noodles",
		floor = { 112, 66, 44 },
		material = "WoodPlanks",
		joint = { 74, 42, 30 },
		tiles = 2,
		wall = { 150, 62, 48 },
		foot = { 92, 56, 40 },
		ceiling = { 92, 66, 54 },
		lamp = { 178, 108, 58 },
		light = { 255, 176, 96 },
		goods = { { 236, 228, 208 }, { 200, 74, 48 }, { 222, 168, 60 }, { 96, 130, 90 } },
	},
	{
		name = "parts",
		floor = { 70, 76, 86 },
		material = "DiamondPlate",
		joint = { 40, 46, 56 },
		tiles = 3,
		wall = { 44, 78, 92 },
		foot = { 36, 46, 58 },
		ceiling = { 48, 66, 80 },
		lamp = { 56, 150, 170 },
		light = { 120, 220, 240 },
		goods = { { 196, 128, 56 }, { 120, 132, 148 }, { 70, 150, 160 }, { 200, 196, 184 } },
	},
	{
		name = "clinic",
		floor = { 190, 208, 204 },
		material = "SmoothPlastic",
		joint = { 140, 168, 166 },
		tiles = 2.5,
		wall = { 168, 202, 192 },
		foot = { 84, 146, 140 },
		ceiling = { 154, 178, 180 },
		lamp = { 150, 172, 176 },
		light = { 236, 252, 255 },
		goods = { { 236, 242, 240 }, { 70, 170, 160 }, { 90, 130, 190 }, { 230, 150, 90 } },
	},
	{
		name = "arcade",
		floor = { 34, 40, 72 },
		material = "Fabric",
		joint = { 112, 158, 80 },
		tiles = 3.5,
		wall = { 36, 46, 96 },
		foot = { 24, 28, 58 },
		ceiling = { 34, 40, 76 },
		lamp = { 112, 160, 70 },
		light = { 110, 150, 255 },
		goods = { { 240, 196, 60 }, { 60, 210, 220 }, { 240, 112, 60 }, { 160, 220, 80 } },
	},
	{
		name = "clothes",
		floor = { 204, 186, 164 },
		material = "Marble",
		joint = { 164, 144, 126 },
		tiles = 4,
		wall = { 200, 160, 146 },
		foot = { 126, 92, 88 },
		ceiling = { 172, 148, 136 },
		lamp = { 184, 164, 132 },
		light = { 255, 232, 200 },
		goods = { { 224, 104, 72 }, { 58, 142, 132 }, { 240, 232, 208 }, { 228, 178, 60 }, { 70, 90, 150 } },
	},
	{
		name = "repair",
		floor = { 118, 114, 100 },
		material = "Concrete",
		joint = { 190, 150, 50 },
		tiles = 4.5,
		wall = { 150, 124, 56 },
		foot = { 78, 72, 56 },
		ceiling = { 96, 86, 58 },
		lamp = { 180, 140, 60 },
		light = { 255, 214, 130 },
		goods = { { 196, 90, 50 }, { 80, 96, 110 }, { 200, 196, 184 }, { 70, 120, 100 } },
	},
} :: { Kind }

-- Painted faces.

local function colour(k: Kit.Kit, rgb: Rgb): any
	return k.C.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function mix(a: Rgb, b: Rgb, t: number): Rgb
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
Inside.mix = mix

-- A canvas on one side of a part. `influence`: how much of the world's light it takes (0 = shows its own colours).
function Inside.paint(k: Kit.Kit, part: any, face: string, wide: number, high: number, influence: number): any
	return k.effect(part, "SurfaceGui", {
		Face = k.r.Enum.NormalId[face],
		CanvasSize = k.r.Vector2.new(math.floor(wide * 24), math.floor(high * 24)),
		LightInfluence = influence,
		MaxDistance = 220,
	})
end

-- One rectangle of a canvas, as fractions of it, x from the left and y from the top.
function Inside.rect(
	k: Kit.Kit,
	gui: any,
	x: number,
	y: number,
	w: number,
	h: number,
	rgb: Rgb,
	clear: number?
): any
	return k.effect(gui, "Frame", {
		Position = k.r.UDim2.fromScale(x, y),
		Size = k.r.UDim2.fromScale(w, h),
		BackgroundColor3 = colour(k, rgb),
		BackgroundTransparency = clear or 0,
		BorderSizePixel = 0,
	})
end

-- Colour that runs from top to bottom.
local function shade(k: Kit.Kit, frame: any, stops: { Rgb })
	local points = {}
	for i, rgb in stops do
		table.insert(points, k.r.ColorSequenceKeypoint.new((i - 1) / (#stops - 1), colour(k, rgb)))
	end
	frame.BackgroundColor3 = k.C.fromRGB(255, 255, 255)
	k.effect(frame, "UIGradient", { Rotation = 90, Color = k.r.ColorSequence.new(points) })
end

local function round(k: Kit.Kit, frame: any)
	k.effect(frame, "UICorner", { CornerRadius = k.r.UDim.new(0.5, 0) })
end

-- A wall: bright under the lamp, darker low down, a band at the foot, upright joints.
function Inside.wall(k: Kit.Kit, part: any, face: string, kind: Kind, wide: number, high: number)
	local gui = Inside.paint(k, part, face, wide, high, 0)
	local back = Inside.rect(k, gui, 0, 0, 1, 1, kind.wall)
	local dark = { 14, 16, 24 }
	shade(k, back, { mix(kind.wall, kind.light, 0.25), kind.wall, mix(kind.wall, dark, 0.3) })
	Inside.rect(k, gui, 0, 1 - 2.2 / high, 1, 2.2 / high, mix(kind.foot, dark, 0.15))
	Inside.rect(k, gui, 0, 1 - 2.35 / high, 1, 0.15 / high, mix(kind.wall, kind.light, 0.45))
	for n = 1, math.floor(wide / 4) do
		local x = n * 4 / wide
		if x < 0.97 then
			Inside.rect(k, gui, x, 0, 0.07 / wide, 1 - 2.35 / high, dark, 0.7)
		end
	end
end

-- The wall over a way through: the foot's darker colour, and a lit line along its lower edge.
function Inside.lintel(k: Kit.Kit, part: any, face: string, kind: Kind, wide: number, high: number)
	local gui = Inside.paint(k, part, face, wide, high, 0)
	Inside.rect(k, gui, 0, 0, 1, 1, mix(kind.foot, { 14, 16, 24 }, 0.15))
	Inside.rect(k, gui, 0, 1 - 0.22 / high, 1, 0.22 / high, mix(kind.wall, kind.light, 0.5))
end

-- The floor, with the pool of the lamp in the middle.
function Inside.floor(k: Kit.Kit, part: any, kind: Kind, wide: number, deep: number, alongX: boolean)
	local w, h = if alongX then wide else deep, if alongX then deep else wide
	local gui = Inside.paint(k, part, "Top", w, h, 0.12)
	Inside.rect(k, gui, 0, 0, 1, 1, kind.floor)
	for n = 1, math.floor(w / kind.tiles) do
		Inside.rect(k, gui, n * kind.tiles / w, 0, 0.12 / w, 1, kind.joint, 0.35)
	end
	if kind.material ~= "WoodPlanks" then
		for n = 1, math.floor(h / kind.tiles) do
			Inside.rect(k, gui, 0, n * kind.tiles / h, 1, 0.12 / h, kind.joint, 0.35)
		end
	end
	for _, size in { 0.95, 0.78, 0.6, 0.44, 0.28 } do
		round(k, Inside.rect(k, gui, (1 - size) / 2, (1 - size) / 2, size, size, kind.light, 0.96))
	end
end

-- The ceiling: a muted colour with light around the lamp, never black.
function Inside.ceiling(k: Kit.Kit, part: any, kind: Kind, wide: number, deep: number, alongX: boolean)
	local w, h = if alongX then wide else deep, if alongX then deep else wide
	local gui = Inside.paint(k, part, "Bottom", w, h, 0)
	Inside.rect(k, gui, 0, 0, 1, 1, mix(kind.ceiling, { 14, 16, 24 }, 0.15))
	for _, size in { 0.96, 0.82, 0.68, 0.54, 0.4, 0.28 } do
		round(k, Inside.rect(k, gui, (1 - size) / 2, (1 - size) / 2, size, size, kind.light, 0.955))
	end
	-- The lamp itself, painted: a long thin light down the middle.
	local long, thin = math.min(5 / w, 0.6), 0.6 / h
	Inside.rect(k, gui, (1 - long) / 2, (1 - thin) / 2, long, thin, mix(kind.light, { 255, 255, 255 }, 0.5))
end

-- Props. Each gets a wall and the free stretch of it; what does not fit is left out.

-- A thin glowing strip.
local function strip(room: Room, wall: Wall, u0: number, u1: number, y: number, t: number, rgb: Rgb)
	-- One that is meant for the wall reaches back to it.
	local back = if t < 0.3 then 0.07 else t
	room.place("light strip", wall, u0, u1, y, y + 0.18, back, t + 0.12, rgb, GLOW)
end

-- A dark board with a picture on it, small and lit.
local function board(
	k: Kit.Kit,
	room: Room,
	wall: Wall,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	t: number,
	rgb: Rgb,
	draw: (gui: any) -> ()
)
	local part = room.place("board", wall, u0, u1, y0, y1, t, t + 0.25, rgb, DECOR)
	local gui = Inside.paint(k, part, room.face(wall), u1 - u0, y1 - y0, 0.1)
	Inside.rect(k, gui, 0, 0, 1, 1, rgb)
	draw(gui)
end

-- A shelf with goods on it and a strip of light behind them.
local function shelf(
	room: Room,
	kind: Kind,
	wall: Wall,
	u0: number,
	u1: number,
	y: number,
	deep: number,
	count: number,
	seed: number
)
	strip(room, wall, u0 + 0.2, u1 - 0.2, y + 0.3, 0.14, kind.lamp)
	room.place("shelf", wall, u0, u1, y - 0.22, y, 0.1, deep, { 120, 112, 110 }, DECOR)
	count = math.max(2, count - 1)
	local slot = (u1 - u0) / count
	for n = 0, count - 1 do
		local pick = (seed * 7 + n * 3) % 5
		local from = u0 + n * slot + 0.15 + pick * 0.06
		local wide = math.min(slot - 0.4, 1.3 + pick % 3 * 0.45)
		if wide > 0.4 then
			local rgb = kind.goods[(seed + n) % #kind.goods + 1]
			room.place(
				"goods",
				wall,
				from,
				from + wide,
				y,
				y + 0.6 + (seed + n * 2) % 4 * 0.25,
				0.3,
				deep - 0.1 - pick * 0.04,
				rgb,
				DECOR
			)
		end
	end
end

local function middle(span: Span, most: number): (number, number)
	local wide = math.min(span[2] - span[1], most)
	local mid = (span[1] + span[2]) / 2
	return mid - wide / 2, mid + wide / 2
end

type Draw = (k: Kit.Kit, room: Room, kind: Kind, wall: Wall, span: Span) -> ()

local noodles: { Draw } = {
	-- The bar: a menu board over a counter with pots.
	function(k, room, kind, wall, span)
		local y, seed = room.y, room.seed
		local u0, u1 = middle(span, 10)
		if u1 - u0 < 4 then
			return
		end
		board(k, room, wall, u0 + 0.4, u1 - 0.4, y + 5.4, y + 7.6, 0.14, { 40, 24, 22 }, function(gui)
			for column = 0, 2 do
				local x = 0.05 + column * 0.32
				Inside.rect(k, gui, x, 0.1, 0.24, 0.13, { 255, 190, 100 })
				for row = 0, 2 do
					Inside.rect(k, gui, x, 0.36 + row * 0.2, 0.12 + (seed + row + column) % 3 * 0.03, 0.08, {
						236,
						226,
						200,
					})
					Inside.rect(k, gui, x + 0.21, 0.36 + row * 0.2, 0.04, 0.08, { 255, 150, 90 })
				end
			end
		end)
		strip(room, wall, u0 + 0.4, u1 - 0.4, y + 5.05, 0.14, kind.lamp)
		room.place("counter", wall, u0, u1, y, y + 3, 0.1, 1.6, { 120, 68, 42 }, {
			material = "WoodPlanks",
			shadow = false,
		})
		room.place(
			"counter top",
			wall,
			u0 - 0.15,
			u1 + 0.15,
			y + 3,
			y + 3.3,
			0.1,
			1.85,
			{ 214, 196, 166 },
			DECOR
		)
		for n, x in { u0 + 0.6, u1 - 2 } do
			room.place(
				"pot",
				wall,
				x,
				x + 1.4,
				y + 3.3,
				y + 4.2 + n * 0.2,
				0.25,
				1.4,
				{ 150, 156, 164 },
				METAL
			)
		end
		for n = 0, 1 do
			local x = (u0 + u1) / 2 - 1 + n * 1.1
			room.place("bowl", wall, x, x + 0.7, y + 3.3, y + 3.75, 0.8, 1.5, kind.goods[n + 1], DECOR)
		end
	end,
	-- An eating ledge with stools.
	function(_, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 8)
		if u1 - u0 < 3 then
			return
		end
		room.place("ledge", wall, u0, u1, y + 2.8, y + 3.05, 0.1, 1.1, { 214, 196, 166 }, DECOR)
		strip(room, wall, u0 + 0.3, u1 - 0.3, y + 4.6, 0.12, kind.lamp)
		for n = 0, math.floor((u1 - u0) / 2.2) - 1 do
			local x = u0 + 0.6 + n * 2.2
			room.place("stool post", wall, x + 0.3, x + 0.6, y, y + 1.6, 1.4, 1.7, { 50, 46, 50 }, METAL)
			room.place("stool", wall, x, x + 0.9, y + 1.6, y + 1.95, 1.1, 2, { 196, 70, 48 }, DECOR)
		end
	end,
	-- Jars and bowls.
	function(_, room, kind, wall, span)
		local u0, u1 = middle(span, 7)
		if u1 - u0 < 3 then
			return
		end
		shelf(room, kind, wall, u0, u1, room.y + 3.6, 1, 3, room.seed)
		shelf(room, kind, wall, u0, u1, room.y + 6, 1, 3, room.seed + 2)
	end,
}

local parts: { Draw } = {
	-- A rack of crates and parts.
	function(_, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 11)
		if u1 - u0 < 3.5 then
			return
		end
		for _, u in { u0 - 0.07, u1 - 0.23 } do
			room.place("upright", wall, u, u + 0.3, y, y + 7.6, 1.1, 1.45, { 130, 140, 152 }, METAL)
		end
		for row, high in { 1.4, 3.7, 6 } do
			shelf(
				room,
				kind,
				wall,
				u0,
				u1,
				y + high,
				1.5,
				math.max(2, math.floor((u1 - u0) / 2.2)),
				room.seed + row
			)
		end
	end,
	-- A workbench with a motor under a cable coil.
	function(k, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3.5 then
			return
		end
		local mid = (u0 + u1) / 2
		room.place("bench", wall, u0, u1, y + 2.3, y + 2.65, 0.1, 1.8, { 110, 118, 132 }, METAL)
		room.place("bench base", wall, u0 + 0.3, u1 - 0.3, y, y + 2.3, 0.1, 1.3, { 40, 50, 62 }, SOLID)
		room.place("motor", wall, mid - 1, mid + 0.6, y + 2.65, y + 3.75, 0.4, 1.5, { 196, 128, 56 }, METAL)
		room.place("shaft", wall, mid + 0.6, mid + 1.4, y + 3, y + 3.4, 0.75, 1.15, { 200, 204, 210 }, METAL)
		board(k, room, wall, u0 + 0.5, u1 - 0.5, y + 4.6, y + 7, 0.14, { 24, 34, 46 }, function(gui)
			for n = 0, 2 do
				local ring = Inside.rect(k, gui, 0.08 + n * 0.31, 0.2, 0.24, 0.6, kind.goods[n + 1])
				round(k, ring)
				round(k, Inside.rect(k, gui, 0.14 + n * 0.31, 0.35, 0.12, 0.3, { 24, 34, 46 }))
			end
		end)
		strip(room, wall, u0 + 0.5, u1 - 0.5, y + 7.2, 0.14, kind.lamp)
	end,
	-- A wall of small drawers.
	function(k, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3 then
			return
		end
		board(k, room, wall, u0, u1, y + 0.6, y + 6.4, 0.75, { 96, 108, 124 }, function(gui)
			for row = 0, 5 do
				for n = 0, 3 do
					local x, top = 0.03 + n * 0.243, 0.03 + row * 0.161
					Inside.rect(k, gui, x, top, 0.22, 0.14, { 62, 74, 92 })
					local tag = kind.goods[(row + n * 2 + room.seed) % #kind.goods + 1]
					Inside.rect(k, gui, x + 0.06, top + 0.045, 0.1, 0.04, tag)
				end
			end
		end)
		room.place("cabinet", wall, u0 + 0.1, u1 - 0.1, y, y + 6.3, 0.1, 0.75, { 46, 56, 70 }, SOLID)
		strip(room, wall, u0, u1, y + 6.4, 0.75, kind.lamp)
	end,
}

local clinic: { Draw } = {
	-- White cabinets with screens over them.
	function(k, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 10)
		if u1 - u0 < 3.5 then
			return
		end
		room.place("cabinet", wall, u0, u1, y, y + 3, 0.1, 1.4, { 226, 234, 232 }, SOLID)
		room.place(
			"cabinet top",
			wall,
			u0 - 0.15,
			u1 + 0.15,
			y + 3,
			y + 3.25,
			0.1,
			1.6,
			{ 70, 140, 136 },
			DECOR
		)
		room.place(
			"cabinet line",
			wall,
			u0 + 0.2,
			u1 - 0.2,
			y + 1.6,
			y + 1.75,
			1.4,
			1.46,
			{ 110, 150, 150 },
			DECOR
		)
		local count = math.clamp(math.floor((u1 - u0) / 2.6), 1, 3)
		local slot = (u1 - u0) / count
		for n = 0, count - 1 do
			local x = u0 + n * slot + (slot - 2.2) / 2
			board(k, room, wall, x, x + 2.2, y + 4.6, y + 6.3, 0.14, { 16, 40, 46 }, function(gui)
				if (n + room.seed) % 3 == 2 then
					for bar = 0, 4 do
						local high = 0.2 + (bar * 3 + room.seed) % 5 * 0.12
						Inside.rect(k, gui, 0.12 + bar * 0.16, 0.85 - high, 0.1, high, { 120, 200, 255 })
					end
				else
					-- A pulse.
					for i, p in
						{
							{ 0.05, 0.55 },
							{ 0.3, 0.55 },
							{ 0.38, 0.2 },
							{ 0.46, 0.8 },
							{ 0.54, 0.55 },
							{ 0.8, 0.55 },
						}
					do
						local wide = if i == 1 or i == 6 then 0.25 else if i == 5 then 0.26 else 0.08
						Inside.rect(
							k,
							gui,
							p[1],
							math.min(p[2], 0.55),
							wide,
							math.max(0.08, math.abs(p[2] - 0.55)),
							{
								110,
								240,
								200,
							}
						)
					end
				end
			end)
		end
		strip(room, wall, u0 + 0.3, u1 - 0.3, y + 6.9, 0.12, kind.lamp)
	end,
	-- An examination couch.
	function(_, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3.5 then
			return
		end
		room.place("couch base", wall, u0 + 0.6, u1 - 0.6, y, y + 1.6, 0.3, 1.5, { 120, 140, 150 }, METAL)
		room.place("couch", wall, u0, u1, y + 1.6, y + 2.15, 0.1, 2, { 70, 170, 160 }, SOLID)
		room.place("pillow", wall, u0 + 0.2, u0 + 1.3, y + 2.15, y + 2.6, 0.3, 1.7, { 236, 242, 240 }, DECOR)
		strip(room, wall, u0, u1, y + 4.4, 0.12, kind.lamp)
		room.place("arm", wall, u1 - 0.8, u1 - 0.55, y + 2.15, y + 5.8, 0.15, 0.4, { 200, 208, 212 }, METAL)
		room.place(
			"lamp head",
			wall,
			u1 - 1.8,
			u1 - 0.55,
			y + 5.8,
			y + 6.3,
			0.15,
			1.3,
			{ 226, 234, 232 },
			DECOR
		)
	end,
	-- Medicine shelves.
	function(_, room, kind, wall, span)
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3 then
			return
		end
		for row, high in { 2.4, 4.4, 6.4 } do
			shelf(room, kind, wall, u0, u1, room.y + high, 0.9, 4, room.seed + row)
		end
	end,
}

local function cabinet(k: Kit.Kit, room: Room, kind: Kind, wall: Wall, u: number, n: number)
	local y = room.y
	local side = kind.goods[(room.seed + n) % #kind.goods + 1]
	room.place("machine", wall, u, u + 2.2, y, y + 3.2, 0.1, 1.9, mix(side, { 20, 20, 40 }, 0.45), SOLID)
	board(k, room, wall, u, u + 2.2, y + 3.2, y + 5.8, 1.1, { 14, 16, 30 }, function(gui)
		local a, b = kind.goods[(n + 1) % 4 + 1], kind.goods[(n + 2) % 4 + 1]
		Inside.rect(k, gui, 0.1, 0.1, 0.8, 0.8, { 24, 34, 72 })
		for i = 0, 3 do
			Inside.rect(k, gui, 0.18 + i * 0.17, 0.2 + (i + n) % 2 * 0.1, 0.11, 0.1, a)
		end
		Inside.rect(k, gui, 0.25 + n % 3 * 0.15, 0.55, 0.12, 0.12, b)
		Inside.rect(k, gui, 0.35, 0.74, 0.3, 0.07, { 236, 240, 244 })
	end)
	local marquee = room.place(
		"marquee",
		wall,
		u,
		u + 2.2,
		y + 5.8,
		y + 6.5,
		0.1,
		1.5,
		mix(side, { 20, 20, 40 }, 0.45),
		DECOR
	)
	-- Its light is painted on: parts are few.
	local lit = Inside.paint(k, marquee, room.face(wall), 2.2, 0.7, 0)
	Inside.rect(k, lit, 0, 0, 1, 1, mix(side, { 20, 20, 40 }, 0.45))
	Inside.rect(k, lit, 0.09, 0.28, 0.82, 0.44, mix(side, { 255, 255, 255 }, 0.35))
end

local arcade: { Draw } = {
	-- A row of machines.
	function(k, room, kind, wall, span)
		local count = math.min(math.floor((span[2] - span[1]) / 2.8), 3)
		if count < 1 then
			return
		end
		local u0 = middle(span, count * 2.8)
		for n = 0, count - 1 do
			cabinet(k, room, kind, wall, u0 + n * 2.8 + 0.3, n)
		end
		strip(room, wall, u0, u0 + count * 2.8, room.y + 7.3, 0.12, kind.lamp)
	end,
	function(k, room, kind, wall, span)
		if span[2] - span[1] < 2.6 then
			return
		end
		local u0 = middle(span, 2.2)
		cabinet(k, room, kind, wall, u0, 3)
		if span[2] - span[1] > 6 then
			cabinet(k, room, kind, wall, u0 + 2.8, 4)
		end
	end,
	-- Prizes behind a token counter.
	function(_, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3 then
			return
		end
		room.place("counter", wall, u0, u1, y, y + 2.8, 0.1, 1.5, { 46, 56, 120 }, SOLID)
		strip(room, wall, u0, u1, y + 2.5, 1.5, kind.lamp)
		shelf(room, kind, wall, u0, u1, y + 4, 0.9, 3, room.seed)
		shelf(room, kind, wall, u0, u1, y + 6, 0.9, 3, room.seed + 1)
	end,
}

local clothes: { Draw } = {
	-- A rail of garments under a shelf of folded ones.
	function(_, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 10)
		if u1 - u0 < 3.5 then
			return
		end
		room.place("rail", wall, u0, u1, y + 5.2, y + 5.4, 0.8, 1, { 214, 176, 90 }, METAL)
		for n = 0, math.floor((u1 - u0 - 0.4) / 1.25) - 1 do
			local x = u0 + 0.3 + n * 1.25
			local rgb = kind.goods[(room.seed + n * 2) % #kind.goods + 1]
			local low = y + 2 + (n + room.seed) % 3 * 0.55
			room.place("garment", wall, x, x + 0.9, low, y + 5.2, 0.08, 1.4, rgb, DECOR) -- against the wall: rail and clothes hang on it
		end
		shelf(room, kind, wall, u0, u1, y + 6.2, 1, math.max(2, math.floor((u1 - u0) / 2.4)), room.seed)
	end,
	-- A tall mirror and a bench.
	function(k, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3 then
			return
		end
		local mid = (u0 + u1) / 2
		board(k, room, wall, mid - 1.45, mid + 1.45, y + 0.8, y + 6.8, 0.14, { 170, 200, 208 }, function(gui)
			-- Gold frame with a lit edge, painted: parts are few.
			for _, x in { 0, 0.91 } do
				Inside.rect(k, gui, x, 0, 0.09, 1, { 214, 176, 90 })
				Inside.rect(k, gui, x + 0.02, 0, 0.05, 1, mix(kind.lamp, { 255, 255, 255 }, 0.5))
			end
			for n, x in { 0.24, 0.55 } do
				local glint = Inside.rect(k, gui, x, 0.1, 0.1 / n, 0.8, { 236, 250, 255 }, 0.3)
				glint.Rotation = 8
			end
		end)
		room.place("bench", wall, u0, u1, y + 1.3, y + 1.8, 0.38, 1.9, { 126, 80, 88 }, SOLID)
	end,
	-- Folded stacks and shoes.
	function(_, room, kind, wall, span)
		local u0, u1 = middle(span, 7)
		if u1 - u0 < 3 then
			return
		end
		for row, high in { 1.2, 3.4, 5.6 } do
			shelf(room, kind, wall, u0, u1, room.y + high, 1.2, 3, room.seed + row * 2)
		end
	end,
}

local repair: { Draw } = {
	-- A board of tools over a bench with a drone on it.
	function(k, room, kind, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 9)
		if u1 - u0 < 4 then
			return
		end
		board(k, room, wall, u0 + 0.3, u1 - 0.3, y + 4.2, y + 7.4, 0.14, { 196, 172, 120 }, function(gui)
			local dark = { 52, 48, 46 }
			for n = 0, 6 do
				local x = 0.05 + n * 0.135
				if (n + room.seed) % 3 == 0 then
					Inside.rect(k, gui, x + 0.03, 0.3, 0.025, 0.55, dark)
					Inside.rect(k, gui, x, 0.12, 0.085, 0.2, dark)
				elseif (n + room.seed) % 3 == 1 then
					Inside.rect(k, gui, x + 0.03, 0.15, 0.03, 0.5, dark)
					Inside.rect(k, gui, x + 0.015, 0.62, 0.06, 0.25, { 196, 70, 48 })
				else
					round(k, Inside.rect(k, gui, x, 0.2, 0.1, 0.32, dark))
					round(k, Inside.rect(k, gui, x + 0.025, 0.28, 0.05, 0.16, { 196, 172, 120 }))
				end
			end
		end)
		strip(room, wall, u0 + 0.3, u1 - 0.3, y + 3.85, 0.14, kind.lamp)
		room.place("bench", wall, u0, u1, y + 2.3, y + 2.65, 0.1, 1.9, { 120, 80, 48 }, {
			material = "WoodPlanks",
			shadow = false,
		})
		for _, x in { u0 + 0.2, u1 - 0.7 } do
			room.place("bench leg", wall, x, x + 0.5, y, y + 2.3, 0.3, 1.6, { 60, 62, 70 }, METAL)
		end
		local mid = (u0 + u1) / 2
		room.place("drone", wall, mid - 0.7, mid + 0.7, y + 2.65, y + 3.55, 0.5, 1.6, { 80, 96, 110 }, METAL)
		room.place(
			"drone arm",
			wall,
			mid - 1.8,
			mid + 1.8,
			y + 3.2,
			y + 3.4,
			0.9,
			1.15,
			{ 40, 42, 48 },
			DECOR
		)
		for _, x in { mid - 2.1, mid + 1.2 } do
			room.place("rotor", wall, x, x + 0.9, y + 3.4, y + 3.55, 0.6, 1.5, { 196, 90, 50 }, DECOR)
		end
	end,
	-- A tool chest and a stack of wheels.
	function(_, room, _, wall, span)
		local y = room.y
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3.5 then
			return
		end
		room.place("tool chest", wall, u0, u0 + 2.4, y, y + 3.2, 0.1, 1.5, { 190, 62, 42 }, METAL)
		for row = 1, 3 do
			room.place("drawer", wall, u0 + 0.25, u0 + 2.15, y + row * 0.8, y + row * 0.8 + 0.14, 1.5, 1.58, {
				226,
				220,
				208,
			}, DECOR)
		end
		for row = 0, 2 do
			local x = u0 + 3 + row % 2 * 0.2
			room.place(
				"wheel",
				wall,
				x,
				x + 1.8,
				y + row * 0.85,
				y + row * 0.85 + 0.75,
				0.2,
				2,
				{ 34, 34, 40 },
				SOLID
			)
		end
	end,
	-- Spare parts.
	function(_, room, kind, wall, span)
		local u0, u1 = middle(span, 6)
		if u1 - u0 < 3 then
			return
		end
		shelf(room, kind, wall, u0, u1, room.y + 3.4, 1.2, 3, room.seed)
		shelf(room, kind, wall, u0, u1, room.y + 5.8, 1.2, 3, room.seed + 2)
	end,
}

local PROPS: { [string]: { Draw } } = {
	noodles = noodles,
	parts = parts,
	clinic = clinic,
	arcade = arcade,
	clothes = clothes,
	repair = repair,
}

-- A prop keeps its colour in a room without real lights: dim Neon, far below where it would bloom.
local function selfLit(place: Place): Place
	return function(name, wall, u0, u1, y0, y1, t0, t1, rgb, options)
		local o = table.clone(options or {})
		if o.material ~= "Neon" then
			o.material = "Neon"
			local lifted = mix(rgb, { 255, 255, 255 }, 0.08)
			rgb = { lifted[1] * 0.52, lifted[2] * 0.52, lifted[3] * 0.52 }
		end
		return place(name, wall, u0, u1, y0, y1, t0, t1, rgb, o)
	end
end

-- The props of one shop: the main piece on the best wall, the two others on the walls that are left.
function Inside.furnish(k: Kit.Kit, room: Room, kind: Kind, spans: { [string]: Span })
	local order: { Wall } = { "back", "low", "high" }
	local function long(wall: Wall): number
		local s = spans[wall]
		return if s then s[2] - s[1] else 0
	end
	if long("back") < 6 then
		table.sort(order, function(a, b)
			return long(a) > long(b)
		end)
	elseif room.seed % 2 == 1 then
		order = { "back", "high", "low" }
	end
	room = table.clone(room)
	room.place = selfLit(room.place)
	for n, wall in order do
		local span = spans[wall]
		if span then
			PROPS[kind.name][n](k, room, kind, wall, span)
		end
	end
end

return Inside
