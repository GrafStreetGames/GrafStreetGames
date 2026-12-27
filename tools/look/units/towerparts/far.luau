--!strict
-- The skyline and the low roofs: strong outlines, ledges and fins, window fields with calm wall between them.
local Dress = require("./dress")
local Fittings = require("./fittings")
local Kit = require("../../kit")
local Palette = require("../../palette")
local Plan = require("../../plan")
local Tone = require("./tone")
local Types = require("../../types")
local Wall = require("./wall")

type Kit = Kit.Kit
type Face = Types.Face
type Rgb = Types.Rgb
type Rect = Wall.Rect
type Random = () -> number

local GUI = Palette.gui
local BRIGHT = 6
local FAR_PIXELS = 5 -- canvas pixels per stud: enough from 100 studs away, and four times faster to load
local GLOW = 1.6 -- large bands and crowns
local WEAR = { area = 110, most = 34 } -- seams and patches on far walls: one per so many square studs
local DARK = Dress.BLACK
local SOUTH = 80 -- buildings beyond this z stand behind the plaza
local ROAD_CLEAR = 20 -- height of the gate over a road

export type Pattern = "dash" | "dots" | "grid" | "column" | "rooms"
type Context = {
	kit: Kit,
	tone: Tone.Tone,
	lights: { Rgb },
	lit: number,
	pattern: Pattern,
	faces: { Face },
	random: Random,
	seed: number,
}

local SECOND: { [string]: { string } } = {
	amber = { "orange", "cream" },
	orange = { "amber", "mint" },
	coral = { "orange", "amber" },
	cream = { "amber", "cyan" },
	cyan = { "mint", "cream" },
	mint = { "cyan", "lime" },
}

local function inset(rect: Rect, by: number): Rect
	return { x = rect.x + by, z = rect.z + by, w = rect.w - by * 2, d = rect.d - by * 2 }
end

local function pick(context: Context): Rgb
	local colours = context.lights
	if context.random() < 0.1 then
		return Tone.glow(colours[2 + math.floor(context.random() * (#colours - 1) * 0.999)])
	end
	return Tone.glow(colours[1])
end

-- A field of windows on a wall. Runs and slow noise keep it from looking even.
local function field(
	wall: Wall.Wall,
	context: Context,
	u: number,
	v: number,
	w: number,
	h: number,
	pattern: Pattern,
	lit: number
)
	local random = context.random
	local seed = context.seed + math.floor(u * 3 + v)
	if pattern == "dash" then
		for row = 0, h // 3 - 1 do
			if row % 2 == 0 then
				wall:pane(0, u, v + row * 3 - 0.2, w, 1.3, DARK, 0.6)
			end
			local at = random() * 3
			while at < w - 2 do
				local long = 1.2 + math.floor(random() * 4) * 0.9
				if random() < lit * Dress.patch(seed, at // 6, row // 2) * 1.3 and at + long < w then
					wall:pane(
						0,
						u + at,
						v + row * 3,
						long,
						0.9,
						Tone.shade(pick(context), 0.7 + random() * 0.3),
						nil,
						BRIGHT
					)
				end
				at += long + 0.6 + (if random() < 0.3 then 2 else 0)
			end
		end
	elseif pattern == "column" then
		for row = 0, h // 1.7 - 1 do
			if random() < 0.9 then
				local cut = random()
				local colour = Tone.shade(pick(context), 0.75 + random() * 0.25)
				if cut < 0.4 then
					wall:pane(0, u, v + row * 1.7, w * 0.45, 1, colour, nil, BRIGHT)
				end
				if cut > 0.2 then
					wall:pane(0, u + w * 0.52, v + row * 1.7, w * 0.48, 1, colour, nil, BRIGHT)
				end
			end
		end
	else
		local pitchU, pitchV, paneU, paneV = 3.2, 4.2, 1.4, 2
		local run = 0
		if pattern == "grid" then
			pitchU, pitchV, paneU, paneV = 2.8, 3.8, 1.4, 2.2
		elseif pattern == "rooms" then
			pitchU, pitchV, paneU, paneV, run = 2.6, 5.4, 1.9, 2.6, 0.5
		end
		local columns, rows = math.floor(w / pitchU), math.floor(h / pitchV)
		local left = u + (w - columns * pitchU + pitchU - paneU) / 2
		for column = 0, columns - 1 do
			-- One dark strip per column stands for all the unlit windows.
			wall:pane(0, left + column * pitchU - 0.2, v, paneU + 0.4, rows * pitchV - 0.6, DARK, 0.6)
		end
		for row = 0, rows - 1 do
			local before = false
			for column = 0, columns - 1 do
				local share = if pattern == "grid" then lit else lit * Dress.patch(seed, column // 2, row)
				local on = random() < share
				if random() < run then
					on = before
				end
				before = on
				if on then
					wall:pane(
						0,
						left + column * pitchU,
						v + row * pitchV,
						paneU,
						paneV,
						Tone.shade(pick(context), 0.65 + random() * 0.35),
						nil,
						BRIGHT
					)
				end
			end
		end
	end
end

-- Plates, boxes and shafts that break up a calm wall.
local function greeble(
	wall: Wall.Wall,
	context: Context,
	u: number,
	v: number,
	w: number,
	h: number,
	count: number
)
	local random, tone = context.random, context.tone
	for index = 1, count do
		local tall = random() < 0.4
		local bw = if tall then 1 + math.floor(random() * 2) else 4 + math.floor(random() * 6)
		local bh = if tall then 12 + math.floor(random() * 22) else 2 + math.floor(random() * 7)
		bw, bh = math.min(bw, w), math.min(bh, h)
		local at, up = u + math.floor(random() * (w - bw)), v + math.floor(random() * (h - bh))
		local colour = if random() < 0.35 then tone.light elseif random() < 0.5 then tone.deep else tone.alt
		wall:box(at, up, bw, bh, 0, 0.7 + (index % 5) * 0.35, colour)
	end
end

-- Seams, stains and paler plates drawn flat on the wall. They cost no parts.
local function wear(wall: Wall.Wall, context: Context, long: number, tall: number)
	local random = context.random
	for _ = 1, math.min(WEAR.most, long * tall // WEAR.area) do
		local roll = random()
		if roll < 0.35 then
			wall:pane(0, 0.5, math.floor(random() * tall), long - 1, 0.35, DARK, 0.55)
		elseif roll < 0.55 then
			local high = math.min(tall, 14 + random() * 30)
			wall:pane(0, math.floor(random() * long), random() * (tall - high), 0.4, high, DARK, 0.5)
		else
			local w, h = 2 + math.floor(random() * 6), 1.5 + math.floor(random() * 5)
			w, h = math.min(w, long), math.min(h, tall)
			local colour = if roll < 0.78 then context.tone.light else DARK
			wall:pane(0, random() * (long - w), random() * (tall - h), w, h, colour, 0.72)
		end
	end
end

-- One box of a tower: mass, ledges, windows on the faces the cameras see.
local function tier(
	context: Context,
	rect: Rect,
	low: number,
	high: number,
	ledge: number,
	fields: (Wall.Wall, number, number) -> ()
)
	local kit, tone = context.kit, context.tone
	kit:box(rect.x, low, rect.z, rect.w, high - low, rect.d, tone.main)
	if ledge > 0 then
		for y = low + ledge, high - 6, ledge do
			local out = 0.6 + context.random() * 0.9
			kit:box(
				rect.x - out,
				y - 0.8,
				rect.z - out,
				rect.w + out * 2,
				0.8,
				rect.d + out * 2,
				tone.alt,
				{ detail = true }
			)
		end
	end
	for _, face in context.faces do
		local wall = Wall.new(kit, face, rect, low, high - low, false)
		wall.pixels = FAR_PIXELS
		wear(wall, context, wall.length, high - low)
		fields(wall, wall.length, high - low)
		wall:finish()
	end
end

local function cap(context: Context, rect: Rect, y: number, out: number, thick: number)
	context.kit:box(
		rect.x - out,
		y,
		rect.z - out,
		rect.w + out * 2,
		thick,
		rect.d + out * 2,
		context.tone.light,
		{ detail = true }
	)
end

local function machinery(context: Context, rect: Rect, y: number, count: number, aerials: number)
	local kit, tone, random = context.kit, context.tone, context.random
	for _ = 1, count do
		local w = math.min(4 + math.floor(random() * rect.w * 0.35), rect.w - 2)
		local d = math.min(4 + math.floor(random() * rect.d * 0.35), rect.d - 2)
		kit:box(
			rect.x + 1 + math.floor(random() * (rect.w - w - 1)),
			y,
			rect.z + 1 + math.floor(random() * (rect.d - d - 1)),
			w,
			3 + math.floor(random() * 9),
			d,
			if random() < 0.5 then tone.alt else tone.deep
		)
	end
	for _ = 1, aerials do
		Fittings.aerial(
			kit,
			rect.x + 3 + random() * (rect.w - 6),
			y,
			rect.z + 3 + random() * (rect.d - 6),
			18 + random() * 22,
			2
		)
	end
end

-- Glowing outline or bar on a wall, exact colour with a little bloom.
local function lightBar(wall: Wall.Wall, u: number, v: number, w: number, h: number, colour: Rgb)
	wall:box(u - 0.6, v - 0.6, w + 1.2, h + 1.2, 0, 1.6, Palette.solid.trim)
	wall:pane(1.6, u, v, w, h, colour, nil, GLOW)
end

local Shape = {}

-- Piles of different widths with dark necks between them.
function Shape.stacked(context: Context, rect: Rect, low: number, top: number)
	local random = context.random
	local y = low
	local step = 0
	while y < top - 12 do
		local high = math.min(top, y + 26 + math.floor(random() * 4) * 7)
		if top - high < 18 then
			high = top
		end
		local by = if step == 0 then 0 else math.floor(random() * 4) * 1.5 + (y - low) / (top - low) * 5
		local part = inset(rect, by)
		part.x += math.floor((random() - 0.5) * by * 1.4)
		tier(context, part, y, high - 4, 7, function(wall, long, tall)
			field(
				wall,
				context,
				2,
				2,
				long - 4,
				tall - 3,
				context.pattern,
				context.lit * (0.7 + random() * 0.8)
			)
			greeble(wall, context, 1, 1, long - 2, tall - 2, 6)
		end)
		cap(context, part, high - 5, 2 + random() * 1.5, 1.2)
		if high < top then
			context.kit:box(part.x + 3, high - 3.8, part.z + 3, part.w - 6, 4, part.d - 6, context.tone.deep)
		else
			machinery(context, part, high - 3.8, 4, 2)
		end
		y = high
		step += 1
	end
end

-- Classic steps: each tier smaller, corner fins, ribs on the lowest.
function Shape.setback(context: Context, rect: Rect, low: number, top: number)
	local kit, tone, random = context.kit, context.tone, context.random
	local cuts = { 0, 0.58, 0.82, 1 }
	for index = 1, 3 do
		local y, high = low + (top - low) * cuts[index] // 1, low + (top - low) * cuts[index + 1] // 1
		local part = inset(rect, (index - 1) * math.min(rect.w, rect.d) * 0.13 // 1)
		tier(context, part, y, high, 28, function(wall, long, tall)
			local third = long / 3
			for strip = 0, 2 do
				local share = if strip == index % 3 then 0.35 else 1.25
				field(
					wall,
					context,
					strip * third + 1.4,
					3,
					third - 2.8,
					tall - 6,
					context.pattern,
					context.lit * share
				)
				wall:box(strip * third - 0.6, 0, 1.2, tall, 0, 1.1, tone.alt)
			end
			greeble(wall, context, 1, 2, long - 2, tall - 4, 9)
		end)
		for _, corner in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
			kit:box(
				part.x - 1.5 + corner[1] * part.w,
				y,
				part.z - 1.5 + corner[2] * part.d,
				3,
				high - y + (if index < 3 then 5 else 2),
				3,
				tone.alt
			)
		end
		cap(context, part, high, 1.9, 1.4)
	end
	local crown = inset(rect, 2 * (math.min(rect.w, rect.d) * 0.13 // 1) + 2)
	machinery(context, crown, top + 1.4, 3 + math.floor(random() * 2), 1)
end

-- Two slabs with a dark slot; a column of light runs up beside it.
function Shape.pair(context: Context, rect: Rect, low: number, top: number)
	local kit, tone = context.kit, context.tone
	local left: Rect = { x = rect.x, z = rect.z + 5, w = rect.w * 0.44 // 1, d = rect.d - 5 }
	local right: Rect = { x = rect.x + left.w + 5, z = rect.z, w = rect.w - left.w - 5, d = rect.d }
	kit:box(rect.x + left.w - 1, low, rect.z + 8, 7, top - low - 30, rect.d - 14, tone.deep)
	for y = low + 40, top - 40, 34 do
		kit:box(rect.x + left.w - 1, y, rect.z + rect.d - 7, 7, 3, 4, tone.light, { detail = true })
	end
	tier(context, left, low, top - 34, 40, function(wall, long, tall)
		field(wall, context, long / 2 - 2.2, 20, 4.4, tall - 30, "column", 1)
		wall:box(long / 2 - 3.6, 10, 0.9, tall - 14, 0, 1.3, tone.light)
		wall:box(long / 2 + 2.7, 10, 0.9, tall - 14, 0, 1.3, tone.light)
		greeble(wall, context, 1, 2, long - 2, tall - 4, 9)
	end)
	cap(context, left, top - 34, 1.2, 2)
	machinery(context, left, top - 32, 2, 2)
	tier(context, right, low, top, 24, function(wall, long, tall)
		field(wall, context, 2, tall * 0.55, long - 4, tall * 0.38, context.pattern, context.lit * 1.6)
		field(wall, context, 2, 4, long - 4, tall * 0.48, context.pattern, context.lit * 0.8)
		greeble(wall, context, 1, 2, long - 2, tall - 4, 14)
	end)
	cap(context, right, top, 1.6, 2)
	machinery(context, right, top + 2, 4, 1)
end

-- Vertical ribs over the full height with light only in some of the gaps.
function Shape.ribbed(context: Context, rect: Rect, low: number, top: number)
	local tone, random = context.tone, context.random
	tier(context, rect, low, top - 16, 0, function(wall, long, tall)
		local gaps = math.floor(long / 7)
		local each = long / gaps
		for gap = 0, gaps - 1 do
			wall:box(
				gap * each - 0.7,
				0,
				1.4,
				tall - random() * 12 // 1,
				0,
				2,
				if gap % 2 == 0 then tone.alt else tone.light
			)
			if gap % 3 ~= 1 then
				field(
					wall,
					context,
					gap * each + 1,
					4,
					each - 2,
					tall - 8,
					context.pattern,
					context.lit * 1.5
				)
			else
				for v = 8, tall - 12, 16 do
					wall:box(gap * each + 1, v, each - 2, 5, 0, 1, tone.deep)
				end
			end
		end
		for v = 46, tall - 10, 46 do
			wall:box(0, v, long, 2.4, 0, 2.5, tone.light)
		end
	end)
	local head = inset(rect, -2)
	tier(context, head, top - 16, top - 4, 0, function(wall, long, _)
		field(wall, context, 2, 3, long - 4, 6, "grid", 0.7)
	end)
	cap(context, head, top - 4, 1, 1.4)
	machinery(context, rect, top - 2.6, 5, 2)
end

-- Tapering mast tower with rings and arms.
function Shape.spire(context: Context, rect: Rect, low: number, top: number)
	local kit, tone = context.kit, context.tone
	local steps = 6
	for index = 0, steps - 1 do
		local y = low + (top - low) * (index / steps) // 1
		local high = low + (top - low) * ((index + 1) / steps) // 1
		local part = inset(rect, index * math.min(rect.w, rect.d) * 0.065 // 1)
		tier(context, part, y, high, 0, function(wall, long, tall)
			field(wall, context, 2, 3, long - 4, tall * 0.55, context.pattern, context.lit * 1.6)
			for slat = 0, 3 do
				wall:box(1, tall * 0.66 + slat * 3.2, long - 2, 1.2, 0, 1.4 + slat % 2 * 0.7, tone.light)
			end
			greeble(wall, context, 1, 2, long - 2, tall * 0.5, 2)
		end)
		cap(context, part, high - 3, 3.5 - index * 0.3, 2)
		if index == 3 then
			kit:box(part.x - 26, high - 12, part.z + part.d / 2 - 1.5, part.w + 40, 3, 3, tone.alt)
			kit:box(part.x - 26, high - 9, part.z + part.d / 2 - 0.5, 14, 1, 1, tone.light, { detail = true })
			kit:glow(
				part.x - 26.8,
				high - 11,
				part.z + part.d / 2 - 0.8,
				1.6,
				1.6,
				1.6,
				"red",
				{ detail = true }
			)
			kit:glow(
				part.x + part.w + 13,
				high - 11,
				part.z + part.d / 2 - 0.8,
				1.6,
				1.6,
				1.6,
				"red",
				{ detail = true }
			)
		end
	end
	local tip = inset(rect, rect.w * 0.4)
	Fittings.aerial(kit, tip.x, top, tip.z, 46, 3)
	Fittings.aerial(kit, tip.x + 5, top, tip.z + 3, 34, 2)
end

-- Huge calm wall with a few clusters of light and heavy shoulders.
function Shape.monolith(context: Context, rect: Rect, low: number, top: number)
	local kit, tone, random = context.kit, context.tone, context.random
	local neck = top - (top - low) * 0.2 // 1
	tier(context, rect, low, neck, 0, function(wall, long, tall)
		local columns = math.max(2, long // 15)
		for column = 0, columns - 1 do
			local u, w = column * long / columns, long / columns
			wall:box(u - 0.5, 0, 1, tall, 0, 1.2, tone.alt)
			local v = 6
			while v < tall - 20 do
				local high = 18 + math.floor(random() * 5) * 8
				high = math.min(high, tall - v - 4)
				if random() < 0.68 then
					field(
						wall,
						context,
						u + 1.5,
						v,
						w - 3,
						high,
						context.pattern,
						context.lit * (1 + random() * 1.4)
					)
				else
					wall:box(
						u + 2,
						v,
						w - 4,
						high - 3,
						0,
						1.6,
						if random() < 0.5 then tone.deep else tone.alt
					)
				end
				v += high + 3
			end
		end
		greeble(wall, context, 1, 2, long - 2, tall - 4, 18)
	end)
	cap(context, rect, neck, 3, 3)
	local head = inset(rect, 6)
	tier(context, head, neck + 3, top, 12, function(wall, long, tall)
		field(wall, context, 3, 3, long - 6, tall - 6, context.pattern, context.lit * 1.4)
	end)
	kit:box(rect.x - 3, neck - 22, rect.z + 6, rect.w + 6, 16, rect.d - 12, tone.alt)
	cap(context, head, top, 1.5, 2)
	machinery(context, head, top + 2, 5, 2)
end

-- The two feet of a building that stands over the highway.
local function legs(context: Context, block: Plan.Block, left: number, right: number, top: number)
	local road = Plan.highway
	for _, foot in { { block.x, left }, { road.x + road.w + 1, right } } do
		local rect: Rect = { x = foot[1], z = block.z, w = foot[2], d = block.d }
		tier(context, rect, block.base, top, 11, function(wall, long, tall)
			if long > 6 then
				field(wall, context, 1, 30, long - 2, tall - 32, "rooms", 0.45)
				greeble(wall, context, 0.5, 26, long - 1, tall - 28, 6)
			end
		end)
	end
end

type Look = { shape: string, pattern: Pattern, lit: number? }
local LOOKS: { [string]: Look } = {
	T01 = { shape = "spire", pattern = "dash" },
	T02 = { shape = "setback", pattern = "rooms" },
	T03 = { shape = "pair", pattern = "dots" },
	T04 = { shape = "stacked", pattern = "rooms" },
	T05 = { shape = "setback", pattern = "dash" },
	T06 = { shape = "monolith", pattern = "dots" },
	T07 = { shape = "stacked", pattern = "dash" },
	T08 = { shape = "ribbed", pattern = "dash" },
	T09 = { shape = "spire", pattern = "dash" },
	T10 = { shape = "monolith", pattern = "dots" },
	T11 = { shape = "pair", pattern = "dash" },
	T12 = { shape = "stacked", pattern = "rooms" },
	T13 = { shape = "stacked", pattern = "rooms" },
	T14 = { shape = "ribbed", pattern = "dots" },
	T15 = { shape = "setback", pattern = "rooms" },
	T16 = { shape = "setback", pattern = "dash" },
	T17 = { shape = "stacked", pattern = "rooms" },
	T18 = { shape = "monolith", pattern = "dash" },
	T19 = { shape = "ribbed", pattern = "rooms" },
	T20 = { shape = "pair", pattern = "dots" },
}

-- Large lights that give three skyline towers a face of their own.
local function accents(context: Context, block: Plan.Block)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local kit = context.kit
	local front = Wall.new(kit, "+z", rect, block.base, block.top - block.base, false)
	local tall = block.top - block.base
	if block.name == "T05" then
		-- Rows of mint louvres near the top of the lowest tier.
		for row = 0, 2 do
			lightBar(front, 5, 124 + row * 6, 34, 1.8, Tone.shade(GUI.mint, 0.92))
		end
	elseif block.name == "T06" then
		local crown: Rect = inset(rect, 7)
		for _, face in { "+z", "-x" } :: { Face } do
			local top = Wall.new(kit, face, crown, block.top + 2, 6, false)
			top:pane(0.4, 1, 1, top.length - 2, 3.4, GUI.cream, nil, GLOW)
			top:box(0, 0, top.length, 5.6, -1, 0.4, "trim")
			top:finish()
		end
	elseif block.name == "T10" then
		-- Three broken upright lines of amber light, each shorter than the last.
		for _, bar in
			{
				{ 12, tall - 150, 2.4, 58 },
				{ 12, tall - 86, 2.4, 22 },
				{ 19, tall - 138, 2.4, 34 },
				{ 19, tall - 98, 2.4, 12 },
				{ 26, tall - 126, 2.4, 18 },
			}
		do
			front:box(bar[1], bar[2], bar[3], bar[4], -6, 2.5, "trim")
			front:pane(2.6, bar[1], bar[2], bar[3], bar[4], GUI.amber, nil, GLOW)
		end
	elseif block.name == "T08" then
		for row = 0, 4 do
			lightBar(front, 16, tall - 60 + row * 5, 14, 2, GUI.cyan)
		end
	end
	front:finish()
end

local Far = {}

function Far.tower(kit: Kit, block: Plan.Block, seed: number)
	local look = assert(LOOKS[block.name], `no look for {block.name}`)
	local lights = { GUI[block.light] }
	for _, name in SECOND[block.light] do
		table.insert(lights, GUI[name])
	end
	local centre = block.x + block.w / 2
	-- The city is seen from the plaza: towers south of it show their north side.
	local street: Face = if block.z > SOUTH then "-z" else "+z"
	local faces: { Face } = if centre >= 60
		then { street, "-x" }
		elseif centre <= 20 then { street, "+x" }
		else { street, "+x", "-x" }
	local context: Context = {
		kit = kit,
		tone = Tone.of(block.wall),
		lights = lights,
		lit = math.min(0.7, block.lit * 2.3),
		pattern = look.pattern,
		faces = faces,
		random = Kit.random(seed),
		seed = seed,
	}
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local low = block.base
	local road = Plan.highway
	if block.x < road.x and block.x + block.w > road.x + road.w then
		-- The highway runs through: two legs and a lit gate.
		low = road.top + ROAD_CLEAR
		local left, right = road.x - 1 - block.x, block.x + block.w - road.x - road.w - 1
		legs(context, block, left, right, low)
		kit:box(
			road.x - 2,
			low - 2,
			block.z + block.d,
			road.w + 4,
			2,
			1.5,
			context.tone.pale,
			{ detail = true }
		)
		for z = block.z + 6, block.z + block.d - 6, 10 do
			kit:glow(road.x + 3, low - 0.4, z, road.w - 6, 0.5, 1, "lampSoft", { detail = true })
		end
	end
	Shape[look.shape](context, rect, low, block.top)
	accents(context, block)
	local rail = Plan.viaduct
	if rail.z1 < block.z + block.d and rail.x + rail.w > block.x and rail.x < block.x + block.w then
		-- Mouth of the rail tunnel.
		local z = block.z + block.d
		local left, wide = rail.x, math.min(rail.w, block.x + block.w - rail.x)
		kit:panel("+z", left, rail.top, z + 1.4, wide, 12, {
			{ u = 0, v = 0, w = wide, h = 12, colour = { 14, 13, 20 } },
			{ u = 1, v = 10, w = wide - 2, h = 0.8, colour = context.lights[1] },
		})
		kit:box(left - 2, rail.top, z, 2, 14, 3, context.tone.light)
		kit:box(left + wide, rail.top, z, 2, 14, 3, context.tone.light)
		kit:box(left, rail.top + 12, z, wide, 2, 3, context.tone.light)
	end
end

local ROOF_LINES = { "orange", "", "teal", "ember", "", "orangeHot", "" }
local LOW_KINDS: { Pattern } = { "rooms", "dots", "rooms", "dash" }

-- A roof far below the plaza, seen mostly from above.
function Far.roof(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local random = Kit.random(seed)
	local faces: { Face } = { "+z", if block.x + block.w / 2 < 70 then "+x" else "-x" }
	local lights = { GUI[block.light] }
	for _, name in SECOND[block.light] do
		table.insert(lights, GUI[name])
	end
	local context: Context = {
		kit = kit,
		tone = tone,
		lights = lights,
		lit = math.min(0.85, block.lit * 1.8),
		pattern = LOW_KINDS[1 + seed % #LOW_KINDS],
		faces = faces,
		random = random,
		seed = seed,
	}
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local low = block.base
	local road = Plan.highway
	if block.top > road.top and block.x < road.x + road.w and block.x + block.w > road.x then
		-- Stands over the highway like a bridge house.
		low = road.top + 14
		legs(context, block, road.x - 1 - block.x, 4, low)
		rect.w = road.x + road.w + 5 - block.x
		kit:glow(
			road.x + 2,
			low - 0.4,
			block.z + block.d - 3,
			road.w - 4,
			0.4,
			1,
			"lampSoft",
			{ detail = true }
		)
	end
	local step = if block.top - low > 40 then 12 + math.floor(random() * 8) else 0
	tier(context, rect, low, block.top - step, 11, function(wall, long, tall)
		field(
			wall,
			context,
			1.5,
			math.max(1, tall - 52),
			long - 3,
			math.min(tall - 2, 50),
			context.pattern,
			context.lit
		)
		greeble(wall, context, 1, math.max(0, tall - 46), long - 2, math.min(tall, 44), 4)
	end)
	local floor = Dress.roofEdge(kit, tone, rect, block.top - step, 1, 1.2)
	local line = ROOF_LINES[1 + seed % #ROOF_LINES]
	local top = rect
	if step > 0 then
		top = { x = rect.x + 3, z = rect.z + 2, w = rect.w * 0.6 // 1, d = rect.d * 0.62 // 1 }
		tier(context, top, floor, block.top, 0, function(wall, long, tall)
			field(wall, context, 1, 2, long - 2, tall - 3, "rooms", 0.7)
		end)
		Dress.roof(
			kit,
			tone,
			{ x = rect.x, z = top.z + top.d, w = rect.w, d = rect.z + rect.d - top.z - top.d },
			floor,
			seed + 1,
			{ items = 3, aerials = 0, tall = 2, light = lights[1] }
		)
		floor = Dress.roofEdge(kit, tone, top, block.top, 1, 1)
	end
	if line ~= "" then
		Dress.lightLine(kit, top, block.top - 1.2, 0.5, 0.5, line, faces)
	end
	Dress.roof(kit, tone, top, floor, seed, {
		items = 6 + math.floor(random() * 7),
		aerials = seed % 3,
		tall = 3,
		light = lights[1],
	})
end

return Far
