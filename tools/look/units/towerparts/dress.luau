--!strict
-- Covers one box-shaped part of a building with storeys and bays, and puts equipment on its roof.
local Fittings = require("./fittings")
local Kit = require("../../kit")
local Palette = require("../../palette")
local Tone = require("./tone")
local Types = require("../../types")
local Wall = require("./wall")

type Rgb = Types.Rgb
type Face = Types.Face
type Random = () -> number
type Tones = Tone.Tone

local DEPTH = Fittings.DEPTH
local BLACK = { 6, 6, 10 }
local POST = 1.6
local FACES: { Face } = { "+z", "+x", "-x", "-z" }

export type Clear = { face: Face, u: number, v: number, w: number, h: number }
export type Spec = {
	tone: Tones,
	lights: { Rgb }, -- main colour first; the others are rare
	lit: number,
	storey: number,
	rich: { [string]: boolean }, -- faces with full relief; the others get flat windows only
	kinds: { [string]: number }, -- weight of each bay kind
	pane: { number }, -- width, gap, height
	glasses: { Fittings.Glass },
	thick: number, -- every how many storeys a thick ledge runs around
	seed: number,
	mirror: boolean?,
	clear: { Clear }?,
	bays: { number }?, -- narrowest and widest bay
	flatBelow: number?, -- under this height (world y) even rich faces stay simple
}

local Dress = {}

local function pickKind(kinds: { [string]: number }, value: number): string
	local names = {}
	local total = 0
	for name, weight in kinds do
		table.insert(names, name)
		total += weight
	end
	table.sort(names)
	local left = value * total
	for _, name in names do
		left -= kinds[name]
		if left <= 0 then
			return name
		end
	end
	return names[#names]
end

-- Slow noise that makes whole patches of a wall lit or dark, 0 to about 1.7.
local function patch(seed: number, column: number, row: number): number
	local value = Kit.random(seed * 131 + (column // 2) * 37 + (row // 2) * 101)
	value()
	local roll = value()
	return if roll < 0.32 then 0.12 else 0.5 + roll * 1.2
end

local function colourFor(spec: Spec, random: Random): Rgb
	if #spec.lights > 1 and random() < 0.12 then
		return spec.lights[2 + math.floor(random() * (#spec.lights - 1) * 0.999)]
	end
	return spec.lights[1]
end

local function blocked(spec: Spec, face: Face, u: number, v: number, w: number, h: number): boolean
	for _, clear in spec.clear or {} do
		if
			clear.face == face
			and u < clear.u + clear.w
			and u + w > clear.u
			and v < clear.v + clear.h
			and v + h > clear.v
		then
			return true
		end
	end
	return false
end

local function boxBay(
	wall: Wall.Wall,
	spec: Spec,
	random: Random,
	u: number,
	v: number,
	w: number,
	h: number,
	lit: number
)
	local tone = spec.tone
	local out = 2.1
	wall:box(u, v + 0.6, w, h - 1.2, DEPTH.core, out, tone.alt)
	wall:box(u - 0.3, v + h - 0.6, w + 0.6, 0.6, DEPTH.core, out + 0.4, tone.light)
	wall:box(u + 0.4, v + 1.6, w - 0.8, 0.4, out, out + 0.35, tone.pale)
	local colour = colourFor(spec, random)
	local count = math.max(2, math.floor((w - 0.8) / 1.9))
	local each = (w - 0.8) / count
	local on = random() < lit * 1.3
	for index = 0, count - 1 do
		local left = u + 0.4 + index * each + 0.2
		if on and random() < 0.85 then
			Fittings.glass(
				wall,
				out,
				left,
				v + 2.1,
				each - 0.4,
				h - 3.2,
				spec.glasses[1],
				colour,
				0.85 + random() * 0.15
			)
		else
			Fittings.darkGlass(wall, out, left, v + 2.1, each - 0.4, h - 3.2)
		end
	end
	Fittings.shade(wall, DEPTH.core, u, v + 0.6, w, 2)
end

-- Small square panes in two rows, several colours: workshops and stair halls.
local function smallGrid(
	wall: Wall.Wall,
	spec: Spec,
	random: Random,
	u: number,
	v: number,
	w: number,
	lit: number
)
	local tone = spec.tone
	local columns = math.floor((w - 0.4) / 1.1)
	local wide = columns * 1.1
	wall:box(u, v - 0.4, wide + 0.3, 0.4, DEPTH.core, DEPTH.sill, tone.light)
	wall:box(u, v + 2.4, wide + 0.3, 0.4, DEPTH.core, DEPTH.frame, tone.alt)
	local on = random() < lit * 1.6
	for row = 0, 1 do
		for column = 0, columns - 1 do
			local colour = if random() < 0.3 then spec.lights[#spec.lights] else spec.lights[1]
			if on and random() < 0.85 then
				wall:pane(
					DEPTH.core,
					u + 0.3 + column * 1.1,
					v + 0.2 + row * 1.1,
					0.8,
					0.8,
					Tone.shade(colour, 0.75 + random() * 0.25)
				)
			else
				wall:pane(
					DEPTH.core,
					u + 0.3 + column * 1.1,
					v + 0.2 + row * 1.1,
					0.8,
					0.8,
					Palette.gui.unlitBlue
				)
			end
		end
	end
end

local function cell(
	wall: Wall.Wall,
	spec: Spec,
	random: Random,
	kind: string,
	u: number,
	v: number,
	w: number,
	h: number,
	lit: number
)
	local tone = spec.tone
	local pane, gap, high = spec.pane[1], spec.pane[2], spec.pane[3]
	if kind == "win" or kind == "balcony" or kind == "cool" then
		local room = if kind == "cool" then w - 4 else w - 1.6
		local count = math.max(1, math.floor((room + gap) / (pane + gap)))
		local group: Fittings.Group = {
			count = count,
			pane = pane,
			gap = gap,
			height = if kind == "balcony" then h - 1.8 else math.min(high, h - 2.6),
			glass = spec.glasses[1 + math.floor(random() * #spec.glasses * 0.999)],
			colour = colourFor(spec, random),
			lit = lit,
			hood = random() < 0.3,
		}
		local wide = Fittings.groupWidth(group)
		if kind == "balcony" then
			Fittings.windows(wall, tone, random, u + (w - wide) / 2, v + 1.1, group)
			Fittings.balcony(wall, tone, u + 0.2, v, w - 0.4, random() < 0.45)
		elseif kind == "cool" then
			Fittings.windows(wall, tone, random, u + 0.8, v + h - group.height - 1.4, group)
			Fittings.cooler(wall, tone, u + w - 3.3, v + 1 + math.floor(random() * 2))
		else
			Fittings.windows(wall, tone, random, u + (w - wide) / 2, v + h - group.height - 1.3, group)
		end
	elseif kind == "strip" then
		-- One long low window, office style.
		local high2 = 1.5
		local colour = colourFor(spec, random)
		wall:box(u + 0.2, v + h - 4.2, w - 0.4, 0.4, DEPTH.core, DEPTH.sill, tone.light)
		local at = u + 0.4
		while at < u + w - 1.6 do
			local long = math.min(1.4 + math.floor(random() * 3) * 0.9, u + w - 0.4 - at)
			if random() < lit then
				wall:pane(
					DEPTH.core,
					at,
					v + h - 3.7,
					long - 0.3,
					high2,
					Tone.shade(colour, 0.8 + random() * 0.2)
				)
			else
				Fittings.darkGlass(wall, DEPTH.core, at, v + h - 3.7, long - 0.3, high2)
			end
			at += long
		end
	elseif kind == "grid" then
		smallGrid(wall, spec, random, u + 0.6, v + h - 4.2, w - 1.2, lit)
	elseif kind == "bay" then
		boxBay(wall, spec, random, u + 0.3, v, w - 0.6, h, lit)
	elseif kind == "vent" then
		Fittings.vent(wall, tone, u + 0.8, v + 1.2, w - 1.6, h - 2.6)
	else
		Fittings.calm(wall, tone, random, u, v, w, h, 0.6)
	end
end

-- Flat windows for walls no camera sees from close by.
local function flatWall(wall: Wall.Wall, spec: Spec, random: Random, from: number, to: number, seed: number)
	local pitch = spec.pane[1] + spec.pane[2] + 0.6
	for v = from, to - spec.storey, spec.storey do
		local run = false
		for index = 0, (wall.length - 4) // pitch - 1 do
			local lit = spec.lit * patch(seed, index // 2, v // spec.storey)
			if random() < 0.55 then
				run = random() < lit
			end
			if run and not blocked(spec, wall.face, 2 + index * pitch, v, pitch, spec.storey) then
				wall:pane(
					DEPTH.core,
					2.4 + index * pitch,
					v + spec.storey - spec.pane[3] - 1.4,
					spec.pane[1],
					spec.pane[3],
					Tone.shade(colourFor(spec, random), 0.6 + random() * 0.4)
				)
			end
		end
	end
end

local function richWall(wall: Wall.Wall, spec: Spec, random: Random, seed: number)
	local tone, storey = spec.tone, spec.storey
	local narrow, wide = 5, 9
	if spec.bays then
		narrow, wide = spec.bays[1], spec.bays[2]
	end
	local start = 0
	if spec.flatBelow and spec.flatBelow > wall.base then
		start = math.min(math.ceil((spec.flatBelow - wall.base) / storey) * storey, wall.height)
		flatWall(wall, spec, random, 0, start, seed)
	end
	if start >= wall.height - 2 then
		return
	end
	-- Bays of uneven width; each keeps its kind on most storeys.
	local bays: { { u: number, w: number, kind: string } } = {}
	local at = 2.2
	while at < wall.length - 2.2 - narrow * 0.6 do
		local w = narrow + math.floor(random() * (wide - narrow + 1))
		if wall.length - 2.2 - at - w < narrow then
			w = wall.length - 2.2 - at
		end
		table.insert(bays, { u = at, w = w, kind = pickKind(spec.kinds, random()) })
		at += w
	end
	local rows = (wall.height - start) // storey
	for row = 0, rows - 1 do
		local v = start + row * storey
		local h = if row == rows - 1 then wall.height - v else storey
		h = math.min(h, storey + 2)
		for column, bay in bays do
			if not blocked(spec, wall.face, bay.u, v, bay.w, h) then
				local kind = if random() < 0.36 then pickKind(spec.kinds, random()) else bay.kind
				local lit = math.min(0.96, spec.lit * patch(seed, column, row))
				cell(wall, spec, random, kind, bay.u, v + 0.6, bay.w, h - 0.6, lit)
			end
		end
		Fittings.shade(wall, DEPTH.core, 1.6, v + h, wall.length - 3.2, 1.2)
	end
	-- Piers on some bay lines, pipes on others.
	for column = 2, #bays do
		local line = bays[column].u
		local roll = random()
		local low = start + math.floor(random() * math.min(3, rows)) * storey
		if blocked(spec, wall.face, line - 1.5, low, 3, wall.height - low) then
			continue
		end
		if roll < 0.4 then
			wall:box(line - 0.5, low, 1, wall.height - low - 0.5, DEPTH.core, 0.35, tone.alt)
		elseif roll < 0.6 then
			Fittings.pipe(wall, tone, line - 0.35, low, wall.height - 1, if random() < 0.5 then 2 else nil)
		end
	end
end

-- Walls of the box `rect` from `base` to `top`, all four faces.
function Dress.walls(kit: Kit.Kit, rect: Wall.Rect, base: number, top: number, spec: Spec)
	local tone = spec.tone
	local high = top - base
	kit:box(rect.x + 1, base, rect.z + 1, rect.w - 2, high - 0.5, rect.d - 2, tone.main)
	for _, corner in
		{ { 0, 0 }, { rect.w - POST, 0 }, { 0, rect.d - POST }, { rect.w - POST, rect.d - POST } }
	do
		kit:box(rect.x + corner[1], base, rect.z + corner[2], POST, high - 0.5, POST, tone.alt)
	end
	local rows = high // spec.storey
	for row = 0, rows do
		local y = base + row * spec.storey
		if y > top - 3 then
			break
		end
		local heavy = row % spec.thick == 0
		local out = if heavy then 1.25 else 0.4
		kit:box(
			rect.x - out,
			y,
			rect.z - out,
			rect.w + out * 2,
			if heavy then 0.9 else 0.5,
			rect.d + out * 2,
			if heavy then tone.light else tone.alt,
			{ detail = true }
		)
	end
	for index, face in FACES do
		local wall = Wall.new(kit, face, rect, base, high, spec.mirror or false)
		local seed = spec.seed * 10 + index
		local random = Kit.random(seed)
		if spec.rich[face] then
			richWall(wall, spec, random, seed)
		else
			flatWall(wall, spec, random, 0, high, seed)
		end
		wall:finish()
	end
end

-- Roof slab with a raised edge. Returns the height things stand on.
function Dress.roofEdge(
	kit: Kit.Kit,
	tone: Tones,
	rect: Wall.Rect,
	y: number,
	out: number,
	high: number
): number
	kit:box(rect.x - out, y - 0.5, rect.z - out, rect.w + out * 2, 1, rect.d + out * 2, tone.deep)
	local x, z, w, d = rect.x - out, rect.z - out, rect.w + out * 2, rect.d + out * 2
	local floor = y + 0.5
	kit:box(x, floor, z, w, high, 1, tone.light)
	kit:box(x, floor, z + d - 1, w, high, 1, tone.light)
	kit:box(x, floor, z + 1, 1, high, d - 2, tone.light)
	kit:box(x + w - 1, floor, z + 1, 1, high, d - 2, tone.light)
	return floor
end

-- Thin light line around a box, just under an edge.
function Dress.lightLine(
	kit: Kit.Kit,
	rect: Wall.Rect,
	y: number,
	out: number,
	thick: number,
	colour: string,
	faces: { Face }
)
	local x, z, w, d = rect.x - out, rect.z - out, rect.w + out * 2, rect.d + out * 2
	-- The ledge that carries it.
	kit:box(x, y + 0.08, z, w, thick - 0.16, d, "trim", { detail = true, shadow = false })
	for _, face in faces do
		local options: Types.BoxOptions = { detail = true }
		if face == "+z" then
			kit:glow(x, y, z + d, w, thick, 0.4, colour, options)
		elseif face == "-z" then
			kit:glow(x, y, z - 0.4, w, thick, 0.4, colour, options)
		elseif face == "+x" then
			kit:glow(x + w, y, z, 0.4, thick, d, colour, options)
		else
			kit:glow(x - 0.4, y, z, 0.4, thick, d, colour, options)
		end
	end
end

export type RoofPlan = { items: number, aerials: number, tall: number, light: Rgb?, spare: number? }

-- Equipment in uneven groups. `spare` is the share of roof cells that stay empty on purpose.
function Dress.roof(kit: Kit.Kit, tone: Tones, rect: Wall.Rect, y: number, seed: number, plan: RoofPlan)
	local random = Kit.random(seed * 17 + 3)
	local cell2 = 9
	local columns, rows = math.max(1, (rect.w - 4) // cell2), math.max(1, (rect.d - 4) // cell2)
	local sx, sz = (rect.w - 4) / columns, (rect.d - 4) / rows
	local cells: { { x: number, z: number, key: number } } = {}
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			table.insert(cells, { x = rect.x + 2 + column * sx, z = rect.z + 2 + row * sz, key = random() })
		end
	end
	table.sort(cells, function(a: { key: number }, b: { key: number }): boolean
		return a.key < b.key
	end)
	for index = 1, math.min(plan.items, #cells) do
		local at = cells[index]
		local w, d = math.min(sx, 9) - 1, math.min(sz, 9) - 1
		local roll = if index == 1 then 0 else random()
		if roll < 0.24 and w >= 5 and d >= 4 then
			-- Stair hut with a lit door.
			local high = 4 + math.floor(random() * plan.tall)
			kit:box(at.x, y, at.z, w, high, d * 0.8, tone.main)
			kit:box(
				at.x - 0.4,
				y + high,
				at.z - 0.4,
				w + 0.8,
				0.6,
				d * 0.8 + 0.8,
				tone.light,
				{ detail = true }
			)
			if plan.light then
				kit:panel("+z", at.x + 0.8, y + 0.6, at.z + d * 0.8, w - 1.6, 3, {
					{ u = 0, v = 0, w = 1.6, h = 2.8, colour = plan.light },
					{ u = 2.6, v = 1.4, w = w - 4.6, h = 1.2, colour = Tone.shade(plan.light, 0.6) },
				})
			end
		elseif roll < 0.62 or d < 5 then
			Fittings.roofUnit(
				kit,
				tone,
				at.x,
				y,
				at.z,
				w,
				math.min(d, 5 + random() * 4),
				2.4 + math.floor(random() * 3)
			)
		elseif roll < 0.76 and math.min(w, d) >= 5 then
			Fittings.tank(kit, tone, at.x + 0.5, y, at.z + 0.5, math.min(w, d, 7) - 0.5)
		elseif roll < 0.9 then
			-- Duct with an elbow.
			kit:box(at.x, y + 0.8, at.z + 1, w, 1.6, 1.8, tone.alt, { detail = true })
			kit:box(at.x + w - 1.8, y, at.z + 2.8, 1.8, 2.4, d - 3, tone.alt, { detail = true })
			kit:box(at.x + 1, y, at.z + 0.6, 0.6, 2.8, 2.6, tone.deep, { detail = true })
		else
			for pipe = 0, 2 do
				kit:box(
					at.x + 1 + pipe * 1.8,
					y,
					at.z + 2,
					1,
					3 + pipe * 1.5,
					1,
					tone.light,
					{ detail = true }
				)
				kit:box(
					at.x + 0.7 + pipe * 1.8,
					y + 3 + pipe * 1.5,
					at.z + 1.7,
					1.6,
					0.5,
					1.6,
					"trim",
					{ detail = true }
				)
			end
		end
	end
	for index = 1, plan.aerials do
		local at = cells[1 + (plan.items + index) % #cells]
		Fittings.aerial(kit, at.x + sx / 2, y, at.z + sz / 2, 8 + random() * 10, 1 + math.floor(random() * 3))
	end
end

Dress.pickKind = pickKind
Dress.patch = patch
Dress.BLACK = BLACK

return Dress
