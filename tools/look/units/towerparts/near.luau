--!strict
-- The buildings around the plaza and the canyon, each with its own massing and details.
local Dress = require("./dress")
local Fittings = require("./fittings")
local Kit = require("../../kit")
local Palette = require("../../palette")
local Plan = require("../../plan")
local Rails = require("../../rails")
local Tone = require("./tone")
local Types = require("../../types")
local Wall = require("./wall")

type Kit = Kit.Kit
type Face = Types.Face
type Rect = Wall.Rect

local GUI = Palette.gui
local BLACK = Dress.BLACK
local CORE = Fittings.DEPTH.core

local function inset(rect: Rect, west: number, east: number, north: number, south: number): Rect
	return { x = rect.x + west, z = rect.z + north, w = rect.w - west - east, d = rect.d - north - south }
end

-- Overhanging roof edge in two steps, lighter below.
local function eave(kit: Kit, tone: Tone.Tone, rect: Rect, y: number, out: number)
	kit:box(
		rect.x - out * 0.5,
		y - 1.2,
		rect.z - out * 0.5,
		rect.w + out,
		0.7,
		rect.d + out,
		tone.alt,
		{ detail = true }
	)
	kit:box(
		rect.x - out,
		y - 0.5,
		rect.z - out,
		rect.w + out * 2,
		1,
		rect.d + out * 2,
		tone.light,
		{ detail = true }
	)
end

-- Cloth or tin awning in three steps.
local function awning(wall: Wall.Wall, u: number, v: number, w: number, colour: Types.Rgb)
	for step = 0, 2 do
		wall:box(u, v - step * 0.5, w, 0.65, -1.2, 1.4 + step * 0.9, Tone.shade(colour, 1.1 - step * 0.15))
	end
	for at = 0, w - 1, 2 do
		wall:box(u + at, v - 1.5, 1, 0.5, 2.7, 3.2, Tone.shade(colour, 1.35))
	end
end

-- Large lit shop window with frames and dark shapes of goods in it.
local function shopWindow(
	wall: Wall.Wall,
	tone: Tone.Tone,
	u: number,
	v: number,
	w: number,
	h: number,
	light: Types.Rgb,
	seed: number
)
	local random = Kit.random(seed)
	-- Large panes stay dimmer than small ones: a shop front is lit from inside, it is not a lamp.
	wall:pane(CORE, u, v, w, h, Tone.shade(light, 0.7))
	wall:pane(CORE, u, v + h - 0.8, w, 0.8, Tone.mix(light, GUI.cream, 0.3))
	local at = 0.3
	while at < w - 1 do
		local wide = 0.6 + math.floor(random() * 4) * 0.4
		if random() < 0.75 then
			wall:pane(
				CORE,
				u + at,
				v,
				math.min(wide, w - at),
				0.5 + math.floor(random() * 5) * 0.4,
				Tone.shade(light, 0.35)
			)
		end
		at += wide + 0.3
	end
	wall:box(u - 0.5, v - 0.6, w + 1, 0.6, CORE, 0.7, tone.pale)
	wall:box(u - 0.5, v + h, w + 1, 0.6, CORE, 0.25, tone.light)
	local panes = math.max(1, math.round(w / 3.5))
	for index = 0, panes do
		wall:box(u - 0.4 + index * (w + 0.4) / panes, v, 0.4, h, CORE, 0.1, tone.deep)
	end
end

local function shutter(wall: Wall.Wall, tone: Tone.Tone, u: number, v: number, w: number, h: number)
	wall:box(u, v, w, h, CORE, -0.4, tone.pale)
	for y = 0.5, h - 0.5, 0.8 do
		wall:pane(-0.4, u, v + y, w, 0.3, BLACK, 0.45)
	end
	wall:box(u - 0.5, v, 0.5, h + 0.5, CORE, 0.2, tone.light)
	wall:box(u + w, v, 0.5, h + 0.5, CORE, 0.2, tone.light)
	wall:box(u, v + h, w, 0.9, CORE, 0.45, tone.light)
end

local function door(wall: Wall.Wall, tone: Tone.Tone, u: number, v: number, light: Types.Rgb)
	wall:pane(CORE, u, v, 4, 7, Tone.shade(light, 0.42))
	wall:pane(CORE, u + 0.6, v + 3.4, 2.8, 2.6, light)
	wall:box(u - 0.8, v, 0.8, 7.8, CORE, 0.45, tone.light)
	wall:box(u + 4, v, 0.8, 7.8, CORE, 0.45, tone.light)
	wall:box(u, v + 7, 4, 0.8, CORE, 0.45, tone.light)
	wall:box(u - 0.6, v + 8, 5.2, 0.5, CORE, 1.8, tone.pale)
end

local Near = {}

-- Long low block with recessed galleries; all its light is coral and sits deep in the slots.
function Near.Arcade(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local coral = GUI[block.light]
	local random = Kit.random(seed)
	local deep = 3
	local body: Rect = { x = block.x, z = block.z, w = block.w - deep, d = block.d }
	Dress.walls(kit, body, block.base, block.top, {
		tone = tone,
		lights = { coral, GUI.orange },
		lit = 0.5,
		storey = 9,
		rich = { ["+z"] = true },
		kinds = { win = 5, calm = 2, balcony = 1, cool = 1 },
		pane = { 1.8, 0.8, 4 },
		glasses = { "notch", "plain" },
		thick = 1,
		seed = seed,
		mirror = false,
		clear = { { face = "+x", u = 0, v = 0, w = block.d, h = 60 } },
	})
	local front = Wall.new(
		kit,
		"+x",
		{ x = block.x, z = block.z, w = block.w, d = block.d },
		block.base,
		block.top - block.base,
		true
	)
	-- Start, length and how far each part of the front stands out.
	local parts = { { 0, 20, 0 }, { 23, 19, 1.4 }, { 45, 27, 0.6 }, { 75, 25, 2 } }
	local glow = Tone.mix(tone.main, { 236, 84, 80 }, 0.18)
	local rails = { { 112, 92, 100 }, { 132, 106, 112 }, { 100, 84, 96 }, { 122, 98, 102 } }
	local back = -deep - 1
	for index, part in parts do
		local u, long, out = part[1], part[2], part[3]
		if index > 1 then
			front:box(u - 3, 0, 3, block.top + index % 2 * 3, back, 0.9 - index * 0.2, tone.deep)
			Fittings.pipe(front, tone, u - 1.9, 0, block.top - 2)
		end
		for floor = 0, 3 do
			local v = floor * 9
			local rail = if floor == 0 then 2.2 else 3.2 + (index + floor) % 2 * 0.6
			local low, high = v + rail, v + (if floor == 3 then 7.4 else 7.8)
			-- Back wall glows; the panes are clusters in it.
			front:pane(back, u, low - 1, long, high - low + 1, { 170, 44, 44 }, 0.78)
			local at, on = u + 0.8, random() < 0.8
			while at < u + long - 2.4 do
				local wide = 1.6 + math.floor(random() * 3) * 0.4
				if random() < (if on then 0.16 else 0.42) then
					on = not on
				end
				if on then
					Fittings.glass(
						front,
						back,
						at,
						low - 0.6,
						wide,
						high - low,
						"notch",
						coral,
						0.5 + random() * 0.18
					)
				else
					front:pane(back, at, low - 0.6, wide, high - low, { 40, 19, 26 })
				end
				at += wide + 1
			end
			if floor == 0 then
				front:box(u, 0, long, 0.65, back, out + 1, tone.alt)
				front:box(u, 0.65, long, rail - 0.65, back + 1.6, out - 0.6, tone.light)
			else
				-- Lit ceiling of the slot below, then the solid rail in front of it.
				front:box(u, v - 1.2, long, 0.8, back, out - 0.8, glow)
				front:box(u, v - 1.2, long, rail + 1.2, out - 0.8, out, rails[index])
				front:box(u, v + rail, long, 0.4, out - 1, out + 0.2, tone.pale)
				Fittings.wash(front, out, u, v - 1.2, long, 1.5, { 236, 70, 66 }, 0.84)
				Fittings.wash(front, out, u, v + rail, long, -1.2, { 236, 90, 84 }, 0.86)
				for seam = 6, long - 3, 7 do
					front:pane(out, u + seam, v + 0.5, 0.3, rail - 2, BLACK, 0.6)
				end
			end
			-- Slim columns stand in the slot.
			for post = 0, long - 1, if index % 2 == 0 then 9 else 6.5 do
				front:box(u + post, low - 0.4, 0.9, high - low + 0.8, back + 1.4, back + 2.3, tone.deep)
			end
		end
		front:box(u - 0.4, 34.6, long + 0.8, 1.4, back, out + 0.8, tone.alt)
		front:box(u - 0.4, 36, long + 0.8, 0.6, back + 1, out + 1.2, tone.pale)
		-- Service clutter on two of the rails.
		if index ~= 1 then
			for unit = 0, index % 3 do
				front:box(u + 4 + unit * 3.8, 9.6 + index * 0.4, 3, 2.2, out, out + 1.5, tone.pale)
				front:pane(out + 1.5, u + 4.4 + unit * 3.8, 9.9 + index * 0.4, 1.6, 1.6, BLACK, 0.3)
			end
		end
	end
	front:finish()
	local roof = Dress.roofEdge(kit, tone, body, block.top, 0.2, 1.4)
	Dress.roof(kit, tone, body, roof, seed, { items = 18, aerials = 3, tall = 4, light = coral })
	for index = 0, 3 do
		kit:box(block.x + 16, roof, block.z + 6 + index * 24, 1, 1.4, 20, tone.alt, { detail = true })
	end
end

-- Corner house: shops below, balconies, a round-cornered oriel and a stepped eave.
function Near.Corner(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local lights = { GUI.amber, GUI.orange, GUI.cyan }
	local rich = { ["+z"] = true, ["+x"] = true }
	local spec: Dress.Spec = {
		tone = tone,
		lights = lights,
		lit = 0.62,
		storey = 8,
		rich = rich,
		kinds = { win = 5, balcony = 3, cool = 2, calm = 1.5, bay = 1, grid = 1 },
		pane = { 1.6, 0.6, 3.4 },
		glasses = { "notch", "cross", "tall", "bars" },
		thick = 2,
		seed = seed,
		mirror = true,
		clear = {
			{ face = "+z", u = 0, v = 0, w = 40, h = 9 },
			{ face = "+x", u = 0, v = 0, w = 40, h = 9 },
			{ face = "+z", u = 24, v = 9, w = 10, h = 32 },
			{ face = "+x", u = 0, v = 9, w = 8, h = 32 },
		},
	}
	Dress.walls(kit, rect, 0, 40, spec)
	local top = inset(rect, 3, 3, 0, 3)
	local upper = table.clone(spec)
	upper.clear = nil
	upper.seed = seed + 40
	upper.kinds = { win = 5, calm = 1, strip = 1 }
	eave(kit, tone, rect, 40.5, 2.6)
	Dress.lightLine(kit, rect, 39.2, 0.9, 0.4, "orange", { "+z", "+x" })
	Dress.walls(kit, top, 41, 56, upper)
	local roof = Dress.roofEdge(kit, tone, top, 56, 1.2, 1.2)
	Dress.roof(kit, tone, top, roof, seed, { items = 5, aerials = 2, tall = 4, light = GUI.amber })

	local street = Wall.new(kit, "+z", rect, 0, 9, true)
	shutter(street, tone, 2.6, 0.6, 7, 6)
	shopWindow(street, tone, 11.6, 1.6, 8.4, 4.8, GUI.amber, seed)
	door(street, tone, 22, 0.4, GUI.orange)
	awning(street, 11, 7.8, 9.6, { 128, 44, 40 })
	street:box(0, 8.2, block.w, 0.7, CORE, 1.7, tone.pale)
	Fittings.wash(street, CORE, 20, 7.6, 9, -7, GUI.orange, 0.8)
	street:finish()
	local side = Wall.new(kit, "+x", rect, 0, 9, true)
	door(side, tone, 5, 0.4, GUI.amber)
	shopWindow(side, tone, 12.5, 1.6, 7, 4.6, GUI.amberPale, seed + 1)
	shutter(side, tone, 22.4, 0.6, 8, 6)
	side:box(0, 8.2, block.d, 0.7, CORE, 1.75, tone.alt)
	side:finish()

	-- Oriel on the corner that faces the plaza: stepped plan, lit all round.
	local ox, oz = block.x + block.w - 7, block.z + block.d - 7
	kit:box(ox, 11, oz, 9, 29, 7.8, tone.alt)
	kit:box(ox, 11, oz, 7.8, 29, 9, tone.alt)
	kit:box(ox - 0.4, 10, oz - 0.4, 8.6, 1, 8.6, tone.light)
	for floor = 0, 3 do
		local y = 11 + floor * 7.2
		kit:box(ox - 0.5, y + 6.2, oz - 0.5, 9.9, 0.8, 9.9, tone.light, { detail = true })
		local lit = ({ 1, 0.45, 0.9, 1 })[floor + 1]
		for _, face in { "+z", "+x" } :: { Face } do
			local x, z = if face == "+z" then ox + 1 else ox + 9, if face == "+z" then oz + 9 else oz + 1
			kit:panel(face, x, y + 1.4, z, 6, 4.2, {
				{ u = 0, v = 0, w = 1.7, h = 4.2, colour = Tone.shade(GUI.amber, lit) },
				{
					u = 2.1,
					v = floor % 2 * 0.8,
					w = 1.7,
					h = 4.2 - floor % 2 * 0.8,
					colour = if floor == 2 then GUI.unlitBlue else Tone.shade(GUI.amberPale, lit),
				},
				{ u = 4.2, v = 1.2, w = 1.7, h = 3, colour = Tone.shade(GUI.amber, lit) },
				{ u = 4.2, v = 0, w = 1.7, h = 0.9, colour = Tone.shade(GUI.orange, 0.8 * lit) },
			}, { mirror = true })
		end
	end
	kit:box(ox + 1, 40, oz + 1, 7, 3, 7, tone.deep)
	kit:box(ox + 2.5, 43, oz + 2.5, 4, 2, 4, tone.light)
end

-- Two thin slabs that slide past each other on a shared foot. Light runs in long broken bands, and both roofs
-- step down like stairs. The strip in the notch and the roof lines belong to the Signs unit.
function Near.Landmark(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local spec: Dress.Spec = {
		tone = tone,
		lights = { GUI.amber, GUI.amberPale, GUI.orange },
		lit = 0.5,
		storey = 8,
		rich = { ["+z"] = true, ["+x"] = true },
		kinds = { win = 4, strip = 2, vent = 1, calm = 1 },
		pane = { 1.4, 0.8, 4.6 },
		glasses = { "tall", "plain" },
		thick = 3,
		seed = seed,
		mirror = true,
		clear = { { face = "+z", u = 6, v = 0, w = 18, h = 23 } },
	}
	Dress.walls(kit, rect, 0, 47, spec)
	-- Entrance: tall lit slots between fins, stepping up to the middle.
	local hall = Wall.new(kit, "+z", rect, 0, 24, true)
	for index = 0, 6 do
		local u = 6.6 + index * 2.5
		local high = 20 - math.abs(index - 3) * 2.6
		hall:pane(CORE, u, 1, 1.5, high, if index % 3 == 0 then GUI.amberPale else GUI.amber)
		for cut = 0, 2 do
			hall:pane(CORE, u, 3 + cut * 4 + index % 2 * 1.5, 1.5, 0.5, Tone.shade(GUI.orange, 0.6))
		end
		hall:box(u - 0.9, 0, 0.7, high + 2, CORE, 1.1, tone.pale)
		hall:box(u - 0.2, high + 1, 1.7, 1, CORE, 0.6, tone.light)
	end
	hall:finish()

	kit:box(rect.x + 0.5, 47, rect.z + 0.5, rect.w - 1, 5, rect.d - 1, tone.deep)
	kit:box(rect.x - 1.2, 51, rect.z - 1.2, rect.w + 2.4, 1, rect.d + 2.4, tone.light)

	for index, slab in
		{
			{ x = 0, z = 0, w = 17, d = 25, top = 112, step = 1 },
			{ x = 13, z = 1, w = 17, d = 28, top = 140, step = -1 },
		}
	do
		local part: Rect = { x = rect.x + slab.x, z = rect.z + slab.z, w = slab.w, d = slab.d }
		local low, high = 52, slab.top
		kit:box(part.x, low, part.z, part.w, high - low, part.d, tone.main)
		for _, face in { "+z", if index == 1 then "-x" else "+x", "-z" } :: { Face } do
			local random = Kit.random(seed * 10 + index + #face)
			local wall = Wall.new(kit, face, part, low, high - low, false)
			local v, row = 2.2, 0
			while v < high - low - 4 do
				row += 1
				local band = row % 5 == 0
				if band then
					wall:box(0, v - 0.4, wall.length, 0.9, 0, 1.1, tone.light)
					v += 2.4
					continue
				end
				-- A dark strip of glass with runs of light in it, longer on some floors than on others.
				wall:pane(0, 0.8, v, wall.length - 1.6, 1.7, GUI.unlit)
				local share = if row % 5 == 3 then 0.9 elseif row % 5 == 1 then 0.25 else 0.55
				local u, on = 1.1, random() < share
				while u < wall.length - 2.2 do
					if random() < 0.24 then
						on = random() < share
					end
					if on then
						local colour = if row % 7 == 2 then GUI.orange else GUI.amber
						Fittings.glass(wall, 0, u, v + 0.2, 1.1, 1.3, "plain", colour, 0.6 + random() * 0.4)
					end
					u += 1.45
				end
				v += 3.1
			end
			-- Uneven upright fins on one half only.
			for fin = 0, 3 do
				wall:box(wall.length - 2 - fin * 2.9, 0, 0.5, high - low - fin * 9, 0, 0.8, tone.alt)
			end
			wall:finish()
		end
		-- Roof steps, the high side next to the other slab.
		for step = 0, 2 do
			local long = part.w - (step + 1) * 4
			local x = if slab.step > 0 then part.x + part.w - long else part.x
			kit:box(
				x,
				high + step * 4,
				part.z + 2,
				long,
				4,
				part.d - 4,
				if step % 2 == 0 then tone.alt else tone.main
			)
			kit:box(
				x - 0.4,
				high + step * 4 + 3.6,
				part.z + 1.6,
				long + 0.8,
				0.6,
				part.d - 3.2,
				tone.light,
				{ detail = true }
			)
		end
	end
	Fittings.aerial(kit, rect.x + 15, 152, rect.z + 12, 26, 3)
end

-- Pile of workshops and flats: boxes hang out of it at different depths.
function Near.Stack(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rust = Tone.of("wallRust")
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local lights = { GUI.orange, GUI.amber, GUI.mint }
	local spec: Dress.Spec = {
		tone = tone,
		lights = lights,
		lit = 0.42,
		storey = 8,
		rich = { ["+z"] = true, ["+x"] = true },
		kinds = { bay = 3, win = 3, vent = 1.5, cool = 2, calm = 2.5, grid = 1.5, balcony = 1 },
		pane = { 1.4, 0.7, 2.6 },
		glasses = { "slats", "plain", "cross" },
		thick = 3,
		seed = seed,
		mirror = true,
		flatBelow = 0,
	}
	Dress.walls(kit, rect, 0, 40, spec)
	eave(kit, tone, rect, 40.5, 2)
	local middle = inset(rect, 3, 0, 2, 4)
	local two = table.clone(spec)
	two.seed = seed + 31
	two.mirror = false
	two.clear = { { face = "+x", u = 2, v = 18, w = 14, h = 12 } } -- the bridge lands here
	Dress.walls(kit, middle, 41, 73, two)
	eave(kit, tone, middle, 73.5, 2.4)
	Dress.lightLine(kit, middle, 72, 0.9, 0.4, "orange", { "+z", "+x" })
	local top = inset(rect, 10, 8, 10, 8)
	local three = table.clone(two)
	three.seed = seed + 62
	three.clear = nil
	three.tone = rust
	three.kinds = { win = 3, strip = 2, calm = 2 }
	Dress.walls(kit, top, 74, 96, three)
	local shoulder = 74
	Dress.roof(
		kit,
		tone,
		{ x = top.x + top.w, z = middle.z, w = middle.x + middle.w - top.x - top.w, d = middle.d },
		shoulder,
		seed + 5,
		{ items = 4, aerials = 1, tall = 2 }
	)
	-- The Signs unit has a lit roof house on the northern part.
	local roof = Dress.roofEdge(kit, rust, top, 96, 1.6, 1)
	Dress.roof(
		kit,
		tone,
		inset(top, 0, 0, 27, 0),
		roof,
		seed,
		{ items = 5, aerials = 3, tall = 5, light = GUI.orange }
	)
	-- Landing of the bridge: a deep lit portal.
	local landing = Wall.new(kit, "+x", middle, 41, 32, false)
	local at = middle.z + middle.d - (Plan.bridge.z + Plan.bridge.d)
	landing:pane(CORE, at, 23, Plan.bridge.d, 7, Tone.shade(GUI.orange, 0.34))
	landing:pane(CORE, at + 2.4, 23, 3.2, 5.6, Tone.shade(GUI.amber, 0.9))
	landing:box(at - 1, 23, 1, 8, CORE, 0.8, tone.pale)
	landing:box(at + Plan.bridge.d, 23, 1, 8, CORE, 0.8, tone.pale)
	landing:box(at - 1, 31, Plan.bridge.d + 2, 1, CORE, 2, tone.pale)
	landing:finish()
end

local function planter(kit: Kit, x: number, y: number, z: number, long: number, seed: number)
	local random = Kit.random(seed)
	kit:box(x, y, z, 2.4, 1.4, long, "trimLight", { detail = true })
	for index = 0, long // 2 - 1 do
		local high = 1 + math.floor(random() * 3) * 0.8
		kit:box(x + 0.3, y + 1.4, z + 0.3 + index * 2, 1.8, high, 1.6, "leaf", { detail = true })
	end
end

-- Terraced flats that step back towards the top, with solid balconies all round.
function Near.Terraces(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local spec: Dress.Spec = {
		tone = tone,
		lights = { GUI.amber, GUI.orange, GUI.cream },
		lit = 0.55,
		storey = 8,
		rich = { ["+z"] = true, ["-x"] = true },
		kinds = { win = 4, balcony = 4, calm = 1.5, cool = 1, strip = 1 },
		pane = { 1.7, 0.6, 3.6 },
		glasses = { "notch", "bars", "tall" },
		thick = 1,
		seed = seed,
		flatBelow = -14,
	}
	Dress.walls(kit, rect, block.base, 26, spec)
	local steps = {
		{ rect = inset(rect, 6, 0, 0, 5), low = 27, high = 51 },
		{ rect = inset(rect, 14, 2, 3, 13), low = 52, high = 70 },
	}
	local below = rect
	for index, step in steps do
		local floor = Dress.roofEdge(kit, tone, below, step.low - 1, 1.4, 1.6)
		Dress.lightLine(
			kit,
			below,
			step.low - 2.2,
			0.6,
			0.35,
			if index == 1 then "ember" else "orange",
			{ "+z", "-x" }
		)
		planter(kit, below.x + 1, floor, below.z + 8, 14, seed + index)
		planter(kit, below.x + 1, floor, below.z + 27, 10, seed + index + 9)
		kit:box(below.x + 10, floor, below.z + below.d - 3.4, 6, 1.6, 2, "wood", { detail = true })
		local part = table.clone(spec)
		part.seed = seed + index * 20
		part.flatBelow = nil
		Dress.walls(kit, step.rect, step.low - 0.5, step.high, part)
		below = step.rect
	end
	local roof = Dress.roofEdge(kit, tone, below, 70, 1.8, 1.2)
	Dress.lightLine(kit, below, 68.9, 0.6, 0.4, "orangeHot", { "+z", "-x" })
	Dress.roof(kit, tone, below, roof, seed, { items = 9, aerials = 3, tall = 4, light = GUI.amber })
end

-- Market house at walkway height: a row of shops where the deck lands, flats above, workshops below.
function Near.Shops(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rust = Tone.of("wallRust")
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local street = Plan.floor.deck
	local rich = { ["+z"] = true, ["-x"] = true }
	local spec: Dress.Spec = {
		tone = tone,
		lights = { GUI.orange, GUI.amber, GUI.mint },
		lit = 0.42,
		storey = 8,
		rich = rich,
		kinds = { win = 4, bay = 2, vent = 1.5, cool = 1.2, calm = 4, grid = 1.5, balcony = 1.5 },
		pane = { 1.2, 0.5, 2.4 },
		glasses = { "cross", "slats", "notch", "bars" },
		thick = 2,
		seed = seed,
		flatBelow = -22,
	}
	Dress.walls(kit, rect, block.base, street - 1, spec)

	-- Shop storey.
	local high = 11
	kit:box(rect.x + 1, street - 1, rect.z + 1, rect.w - 2, high + 1, rect.d - 2, tone.main)
	kit:box(rect.x - 1.6, street - 1, rect.z - 1.6, rect.w + 3.2, 0.7, rect.d + 3.2, tone.light)
	local deckSide = Wall.new(kit, "-x", rect, street, high, false)
	local south = Wall.new(kit, "+z", rect, street, high, false)
	local link = Plan.deckLink.z1 - rect.z
	door(deckSide, tone, link + 1.4, 0, GUI.amberPale)
	shopWindow(deckSide, tone, link + 7, 1.4, 4.6, 5.2, GUI.amber, seed + 3)
	shopWindow(deckSide, tone, 3, 1.4, 9, 5.2, GUI.amber, seed + 4)
	shutter(deckSide, tone, 14, 0, 7, 6.6)
	shopWindow(deckSide, tone, 23, 2.2, 8, 3.6, GUI.orange, seed + 5)
	shopWindow(deckSide, tone, 48, 1.4, 9.4, 5.2, GUI.orange, seed + 6)
	awning(deckSide, 2.4, 9, 10.2, { 140, 50, 42 })
	awning(deckSide, 47.4, 9, 10.6, { 40, 92, 92 })
	Fittings.cooler(deckSide, tone, 24, 7)
	Fittings.cooler(deckSide, tone, 27.6, 7)
	Fittings.vent(deckSide, tone, 14.4, 8, 6, 2)
	shutter(south, tone, 3, 0, 8, 6.6)
	shopWindow(south, tone, 13, 1.4, 11, 5.4, GUI.amber, seed + 7)
	door(south, tone, 27, 0, GUI.orange)
	shopWindow(south, tone, 34, 2, 8.6, 4, GUI.amberPale, seed + 8)
	awning(south, 12.4, 9, 12.2, { 140, 50, 42 })
	Fittings.cooler(south, tone, 5, 7.6)
	Fittings.pipe(south, tone, 33, 0, 10)
	for _, wall in { deckSide, south } do
		Fittings.wash(wall, CORE, 2, high - 1, wall.length - 4, -4, GUI.orange, 0.84)
		wall:finish()
	end
	-- Gallery in front of the shops, left open where the deck link lands.
	for _, part in { { 1, link - 0.2 }, { link + 12, rect.d - 1 } } do
		local z, long = rect.z + part[1], part[2] - part[1]
		kit:box(rect.x - 5, street - 0.6, z, 5, 0.6, long, "trimLight")
		for at = 1, long - 1, 9 do
			kit:box(rect.x - 4.4, street - 3.6, z + at, 3.4, 3, 0.8, "steel", { detail = true })
		end
	end

	-- Its rail meets the rails of the deck link in one post.
	local edge = rect.x - 5 + Rails.edge
	for _, part in
		{
			{ rect.z + 1 + Rails.edge, rect.z + link + 0.2 },
			{ rect.z + rect.d - 1 - Rails.edge, rect.z + link + 11.5 },
		}
	do
		Rails.run(kit, {
			{ rect.x + 1.6, street, part[1] },
			{ edge, street, part[1] },
			{ edge, street, part[2] },
		}, { gap = 5, from = "wall", to = "joined" })
	end

	local eaveY = street + high
	eave(kit, tone, rect, eaveY + 0.5, 3)
	Dress.lightLine(kit, rect, eaveY - 1.1, 1.8, 0.45, "orange", { "+z", "-x" })
	local top = inset(rect, 4, 0, 0, 5)
	local upper = table.clone(spec)
	upper.seed = seed + 50
	upper.flatBelow = nil
	upper.tone = rust
	upper.lit = 0.72
	upper.storey = 8
	upper.kinds = { win = 5, balcony = 2, cool = 1.5, calm = 1 }
	upper.pane = { 1.7, 0.6, 3.2 }
	Dress.walls(kit, top, eaveY + 1, 64, upper)
	local ledge, back = eaveY + 1, rect.z + rect.d
	Rails.run(kit, {
		{ rect.x + 5.5, ledge, rect.z + 0.4 },
		{ rect.x - 2, ledge, rect.z + 0.4 },
		{ rect.x - 2, ledge, back + 2 },
		{ rect.x + rect.w - 0.4, ledge, back + 2 },
		{ rect.x + rect.w - 0.4, ledge, back - 6.5 },
	}, { from = "wall", to = "wall" })
	-- The landing pad of the Signs unit covers the southern half of this roof.
	local roof = Dress.roofEdge(kit, rust, top, 64, 1.6, 1)
	Dress.roof(
		kit,
		tone,
		inset(top, 0, 0, 0, 29),
		roof,
		seed,
		{ items = 10, aerials = 2, tall = 4, light = GUI.orange }
	)
end

-- Plant building: ducts, louvres and tall narrow mint slots instead of rooms.
function Near.Machine(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local spec: Dress.Spec = {
		tone = tone,
		lights = { GUI.mint, GUI.cyan, GUI.amberPale },
		lit = 0.5,
		storey = 10,
		rich = { ["+z"] = true, ["-x"] = true },
		kinds = { vent = 3, calm = 4, strip = 2.5, grid = 2, cool = 1, bay = 1 },
		pane = { 1.2, 0.6, 3 },
		glasses = { "slats", "plain" },
		thick = 2,
		bays = { 6, 11 },
		seed = seed,
		flatBelow = -30,
	}
	Dress.walls(kit, rect, block.base, 30, spec)
	eave(kit, tone, rect, 30.5, 1.6)
	local top = inset(rect, 7, 4, 4, 8)
	local upper = table.clone(spec)
	upper.seed = seed + 11
	upper.flatBelow = nil
	Dress.walls(kit, top, 31, 50, upper)
	Dress.roofEdge(kit, tone, top, 50, 0.6, 1)
	-- Fat ducts climb both visible faces and bend over the edge.
	for index, at in { 6, 11, 33 } do
		local high = 30 + index * 2
		kit:box(rect.x + at, -40, rect.z + rect.d + 0.6, 3.4, high + 40, 3, tone.light)
		kit:box(rect.x + at, high, rect.z + rect.d - 7.6, 3.4, 3, 11.2, tone.light)
		for y = -30, 20, 12 do
			kit:box(rect.x + at - 0.4, y, rect.z + rect.d + 0.4, 4.2, 1, 3.6, tone.deep, { detail = true })
		end
	end
	for index, at in { 12, 38, 43 } do
		kit:box(rect.x - 3.2, -40, rect.z + at, 2.6, 66 + index * 3, 3, tone.alt)
		for y = -26, 18, 11 do
			kit:box(rect.x - 3.6, y, rect.z + at - 0.4, 3, 0.9, 3.8, tone.deep, { detail = true })
		end
	end
	-- Tall slots of light between the ducts.
	local slots = Wall.new(kit, "+z", rect, block.base, 100, false)
	for index = 0, 3 do
		local u = 18 + index * 3
		slots:box(u - 0.6, 48, 2.2, 42, CORE, 1.4, tone.deep)
		slots:pane(1.4, u, 50 + index * 3, 1, 34 - index * 5, GUI.mint, nil, 1.35)
	end
	slots:finish()
	-- Two flat cooling towers on the roof, below the bridge.
	for index = 0, 1 do
		local x, z = top.x + 4 + index * 16, top.z + 18 - index * 8
		kit:box(x + 2, 50.5, z, 8, 3, 12, tone.light)
		kit:box(x, 50.5, z + 2, 12, 3, 8, tone.light)
		kit:box(x + 1, 50.5, z + 1, 10, 3.7, 10, tone.alt)
		kit:box(x + 2.5, 54.2, z + 2.5, 7, 0.3, 7, "black", { detail = true })
	end
	Dress.roof(
		kit,
		tone,
		inset(top, 0, 0, 0, 30),
		50.5,
		seed,
		{ items = 4, aerials = 0, tall = 2, light = GUI.mint }
	)
end

-- Slim tower of balconies with a wide lit head.
function Near.Tenement(kit: Kit, block: Plan.Block, seed: number)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	local spec: Dress.Spec = {
		tone = tone,
		lights = { GUI.orange, GUI.amber, GUI.cyan },
		lit = 0.55,
		storey = 7,
		rich = { ["+z"] = true, ["-x"] = true, ["+x"] = true },
		kinds = { balcony = 3, win = 4, cool = 0.7, calm = 2 },
		pane = { 1.4, 0.6, 2.8 },
		glasses = { "plain", "notch", "slats" },
		thick = 4,
		seed = seed,
		flatBelow = 0,
	}
	Dress.walls(kit, rect, block.base, 77, spec)
	eave(kit, tone, rect, 77.5, 1.4)
	local head: Rect = { x = rect.x - 3, z = rect.z - 2, w = rect.w + 6, d = rect.d + 5 }
	kit:box(head.x + 2, 78, head.z + 2, head.w - 4, 4, head.d - 4, tone.deep)
	local upper = table.clone(spec)
	upper.seed = seed + 9
	upper.flatBelow = nil
	upper.storey = 9
	upper.kinds = { win = 5, strip = 2 }
	upper.pane = { 2, 0.5, 4.4 }
	upper.lit = 0.8
	Dress.walls(kit, head, 82, 100, upper)
	Dress.lightLine(kit, head, 81.4, 0.7, 0.5, "orangeHot", { "+z", "-x", "+x" })
	eave(kit, tone, head, 100.5, 2.4)
	local cap = inset(head, 5, 5, 5, 5)
	kit:box(cap.x, 101, cap.z, cap.w, 3, cap.d, tone.main)
	Dress.roof(kit, tone, cap, 104, seed, { items = 2, aerials = 2, tall = 3, light = GUI.amber })
	-- Lift shaft up the side.
	kit:box(rect.x + rect.w - 0.5, block.base, rect.z + 9, 5, 156, 7, tone.deep)
	for y = -10, 80, 15 do
		kit:box(rect.x + rect.w - 0.4, y, rect.z + 8.3, 5.3, 0.8, 8.2, tone.light, { detail = true })
	end
end

-- Houses on the south edge of the plaza. A row of shops at street level, flats above, a set-back top.
type Front = { any } -- {kind, u, width}
type House = {
	rich: { [string]: boolean },
	kinds: { [string]: number },
	lights: { Types.Rgb },
	pane: { number },
	glasses: { Fittings.Glass },
	storey: number,
	fronts: { Front },
	split: number, -- where the top part begins
	set: { number }, -- how far the top part steps back: west, east, north, south
	line: string,
	face: Face,
}

local STREET = 10 -- height of the shop storey

local function house(kit: Kit, block: Plan.Block, seed: number, look: House)
	local tone = Tone.of(block.wall)
	local rect: Rect = { x = block.x, z = block.z, w = block.w, d = block.d }
	kit:box(rect.x + 1, -70, rect.z + 1, rect.w - 2, 70, rect.d - 2, tone.deep)
	local spec: Dress.Spec = {
		tone = tone,
		lights = look.lights,
		lit = 0.5,
		storey = look.storey,
		rich = look.rich,
		kinds = look.kinds,
		pane = look.pane,
		glasses = look.glasses,
		thick = 2,
		seed = seed,
	}
	local street = table.clone(spec)
	street.storey = STREET
	street.clear = { { face = look.face, u = 0, v = 0, w = 99, h = STREET } }
	Dress.walls(kit, rect, 0, STREET, street)
	-- Fills the joint under the upper storeys, so that they stand on the shop storey.
	kit:box(rect.x + 1, STREET - 0.5, rect.z + 1, rect.w - 2, 0.5, rect.d - 2, tone.deep)
	Dress.walls(kit, rect, STREET, look.split, spec)
	local shops = Wall.new(kit, look.face, rect, 0, STREET, false)
	for index, front in look.fronts do
		local kind, u, w = front[1], front[2], front[3]
		if kind == "shop" then
			shopWindow(shops, tone, u, 1.6, w, 4.8, look.lights[1 + index % #look.lights], seed + index)
			awning(shops, u - 0.4, 8, w + 0.8, if index % 2 == 0 then { 128, 44, 40 } else { 44, 72, 88 })
		elseif kind == "door" then
			door(shops, tone, u, 0, look.lights[1])
		else
			shutter(shops, tone, u, 0, w, 6)
			Fittings.cooler(shops, tone, u + 1, 7.4)
		end
	end
	Fittings.wash(shops, CORE, 1, STREET - 1.2, shops.length - 2, -5, GUI.orange, 0.86)
	shops:finish()
	eave(kit, tone, rect, look.split + 0.5, 2)
	Dress.lightLine(kit, rect, look.split - 1, 0.9, 0.35, look.line, { look.face })
	local set = look.set
	local top = inset(rect, set[1], set[2], set[3], set[4])
	local upper = table.clone(spec)
	upper.seed = seed + 40
	upper.tone = Tone.of(if block.wall == "wallRust" then "wallSlate" else "wallRust")
	upper.kinds = { win = 5, balcony = 1.5, calm = 2, strip = 1 }
	Dress.walls(kit, top, look.split + 1, block.top, upper)
	local roof = Dress.roofEdge(kit, tone, top, block.top, 1.4, 1.2)
	Dress.roof(kit, tone, top, roof, seed, { items = 5, aerials = 3, tall = 4, light = look.lights[1] })
end

function Near.Quay(kit: Kit, block: Plan.Block, seed: number)
	house(kit, block, seed, {
		face = "-z",
		rich = { ["-z"] = true, ["+x"] = true },
		kinds = { win = 5, balcony = 3, cool = 2, calm = 2, bay = 1 },
		lights = { GUI.orange, GUI.amber, GUI.cyan },
		pane = { 1.4, 0.6, 3 },
		glasses = { "cross", "notch", "bars" },
		storey = 8,
		fronts = { { "shop", 2, 7 }, { "door", 11, 4 }, { "shutter", 17.5, 7 } },
		split = 34,
		set = { 3, 4, 4, 3 },
		line = "orange",
	})
	-- Bridge house over the gap to the next block.
	local tone = Tone.of("wallSlate")
	local far = Plan.near[10]
	local x, long = block.x + block.w - 1, far.x - block.x - block.w + 2
	kit:box(x, 25, block.z + 5, long, 8, 9, tone.main)
	kit:box(x, 24, block.z + 4, long, 1, 11, tone.light)
	kit:box(x, 33, block.z + 4, long, 1, 11, tone.light)
	local wall = Wall.new(kit, "-z", { x = x, z = block.z + 5, w = long, d = 9 }, 25, 8, false)
	for pane = 0, 6 do
		Fittings.glass(
			wall,
			0,
			1.4 + pane * 2.3,
			2.4,
			1.6,
			3,
			"plain",
			GUI.amber,
			if pane % 3 == 1 then 0.35 else 0.85
		)
		wall:box(1 + pane * 2.3, 0, 0.35, 8, 0, 0.5, tone.alt)
	end
	wall:finish()
	kit:glow(x + 2, 23.7, block.z + 6, long - 4, 0.3, 0.6, "lampSoft", { detail = true })
end

function Near.Press(kit: Kit, block: Plan.Block, seed: number)
	house(kit, block, seed, {
		face = "-z",
		rich = { ["-z"] = true, ["-x"] = true },
		kinds = { win = 4, bay = 2, vent = 2, calm = 2.5, grid = 1.5, cool = 1 },
		lights = { GUI.amber, GUI.orange, GUI.mint },
		pane = { 1.3, 0.6, 2.8 },
		glasses = { "slats", "plain", "bars" },
		storey = 8,
		fronts = { { "shutter", 2, 6 }, { "shop", 10, 9 } },
		split = 42,
		set = { 4, 0, 4, 2 },
		line = "ember",
	})
end

function Near.Depot(kit: Kit, block: Plan.Block, seed: number)
	house(kit, block, seed, {
		face = "-z",
		rich = { ["-z"] = true },
		kinds = { win = 4, calm = 2, cool = 2, balcony = 1 },
		lights = { GUI.coral, GUI.amber },
		pane = { 1.4, 0.6, 3 },
		glasses = { "notch", "plain" },
		storey = 8,
		fronts = { { "door", 3, 4 } },
		split = 34,
		set = { 2, 2, 3, 2 },
		line = "ember",
	})
end

function Near.Annex(kit: Kit, block: Plan.Block, seed: number)
	house(kit, block, seed, {
		face = "+x",
		rich = { ["+x"] = true, ["-z"] = true },
		kinds = { win = 5, balcony = 2, calm = 2, vent = 1, cool = 1 },
		lights = { GUI.amber, GUI.coral, GUI.cyan },
		pane = { 1.4, 0.7, 3.2 },
		glasses = { "tall", "notch", "cross" },
		storey = 9,
		fronts = { { "shop", 2, 8 }, { "door", 12, 4 }, { "shop", 19, 8 } },
		split = 50,
		set = { 4, 4, 5, 3 },
		line = "orange",
	})
end

return Near
