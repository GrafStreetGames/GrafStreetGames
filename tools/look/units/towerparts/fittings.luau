--!strict
-- Things fixed to walls and roofs: windows with frames, cooling units, pipes, vents, balconies, tanks, aerials.
local Kit = require("../../kit")
local Palette = require("../../palette")
local Tone = require("./tone")
local Types = require("../../types")
local Wall = require("./wall")

type Rgb = Types.Rgb
type Tones = Tone.Tone
type Random = () -> number

-- How far things stand out from the wall plane. No two kinds share a depth, so faces never lie in one plane.
local DEPTH = {
	core = -1,
	frame = 0.15,
	sill = 0.55,
	hood = 0.95,
	pipe = 0.7,
	unit = 1.45,
	slab = 2.6,
}
local BLACK = { 6, 6, 10 }
local GLASS = 2.7 -- emission of small windows
local HALO = 0.955 -- transparency of the glow painted on the wall next to a lit window

local Fittings = {}
Fittings.DEPTH = DEPTH

export type Glass = "plain" | "notch" | "bars" | "slats" | "cross" | "tall"

-- One pane of glass. dim below 1 is a room with weak light.
function Fittings.glass(
	wall: Wall.Wall,
	depth: number,
	u: number,
	v: number,
	w: number,
	h: number,
	kind: Glass,
	colour: Rgb,
	dim: number
)
	local lit = Tone.shade(Tone.glow(colour), dim)
	local low = Tone.shade(Tone.glow(colour), dim * 0.68)
	if kind == "notch" then
		wall:pane(depth, u, v, w, h, lit, nil, GLASS)
		wall:pane(depth, u + (if (u * 7) % 2 < 1 then 0 else w * 0.5), v, w * 0.5, h * 0.3, low, nil, GLASS)
	elseif kind == "bars" then
		local count = math.max(2, math.round(w / 0.9))
		for index = 0, count - 1 do
			wall:pane(
				depth,
				u + index * w / count,
				v,
				w / count - 0.3,
				h,
				if index % 3 == 1 then low else lit,
				nil,
				GLASS
			)
		end
	elseif kind == "slats" then
		for index = 0, 2 do
			wall:pane(depth, u, v + index * h / 3, w, h / 3 - 0.35, lit, nil, GLASS)
		end
	elseif kind == "cross" then
		for index = 0, 3 do
			wall:pane(
				depth,
				u + (index % 2) * (w / 2 + 0.1),
				v + (index // 2) * (h / 2 + 0.1),
				w / 2 - 0.1,
				h / 2 - 0.1,
				if index == 0 then low else lit,
				nil,
				GLASS
			)
		end
	elseif kind == "tall" then
		wall:pane(depth, u, v + h * 0.3, w, h * 0.7, lit, nil, GLASS)
		wall:pane(depth, u, v, w, h * 0.3 - 0.3, low, nil, GLASS)
	else
		wall:pane(depth, u, v, w, h, lit, nil, GLASS)
	end
end

function Fittings.darkGlass(wall: Wall.Wall, depth: number, u: number, v: number, w: number, h: number)
	wall:pane(depth, u, v, w, h, Palette.gui.unlitBlue)
	wall:pane(depth, u, v + h - 0.4, w, 0.4, Tone.shade(Palette.gui.unlitBlue, 1.7))
end

export type Group = {
	count: number, -- panes side by side
	pane: number,
	gap: number,
	height: number,
	glass: Glass,
	colour: Rgb,
	lit: number, -- 0 leaves every pane dark
	hood: boolean?,
}

function Fittings.groupWidth(group: Group): number
	return group.count * group.pane + (group.count - 1) * group.gap
end

-- A recessed row of windows with frame, sill and the glow it leaves on the wall.
function Fittings.windows(wall: Wall.Wall, tone: Tones, random: Random, u: number, v: number, group: Group)
	local wide, high = Fittings.groupWidth(group), group.height
	local states = {}
	local anyLit = false
	for index = 1, group.count do
		states[index] = random() < group.lit
		anyLit = anyLit or states[index]
	end
	if anyLit then
		wall:pane(DEPTH.core, u - 2, v - 2, wide + 4, high + 3.2, group.colour, 0.98)
		wall:pane(DEPTH.core, u - 1.1, v - 1.1, wide + 2.2, high + 2.2, group.colour, HALO)
	end
	for index = 1, group.count do
		local left = u + (index - 1) * (group.pane + group.gap)
		if states[index] then
			local dim = if random() < 0.24 then 0.5 + random() * 0.2 else 0.86 + random() * 0.14
			Fittings.glass(wall, DEPTH.core, left, v, group.pane, high, group.glass, group.colour, dim)
		else
			Fittings.darkGlass(wall, DEPTH.core, left, v, group.pane, high)
		end
	end
	local frame = if anyLit then Tone.mix(tone.light, group.colour, 0.1) else tone.light
	wall:box(u - 0.5, v - 0.5, wide + 1, 0.5, DEPTH.core, DEPTH.sill, frame)
	wall:box(
		u - 0.5,
		v + high,
		wide + 1,
		0.5,
		DEPTH.core,
		if group.hood then DEPTH.hood else DEPTH.frame,
		tone.alt
	)
	wall:box(u - 0.5, v, 0.5, high, DEPTH.core, DEPTH.frame, tone.alt)
	wall:box(u + wide, v, 0.5, high, DEPTH.core, DEPTH.frame, tone.alt)
end

-- Outdoor unit of a cooling system, 3 x 2.4, with a fan and a drip stain.
function Fittings.cooler(wall: Wall.Wall, tone: Tones, u: number, v: number)
	wall:box(u, v, 3, 2.4, DEPTH.core, DEPTH.unit, tone.pale)
	wall:pane(DEPTH.unit, u + 0.35, v + 0.4, 1.6, 1.6, BLACK, 0.4)
	wall:pane(DEPTH.unit, u + 1, v + 0.4, 0.3, 1.6, tone.alt, 0.5)
	wall:pane(DEPTH.unit, u + 0.4, v + 1, 0.6, 0.3, tone.alt, 0.5)
	wall:pane(DEPTH.unit, u + 1.4, v + 1, 0.6, 0.3, tone.alt, 0.5)
	wall:pane(DEPTH.unit, u + 2.35, v + 0.4, 0.35, 1.5, BLACK, 0.45)
	wall:pane(DEPTH.core, u + 0.4, v - 2.5, 0.7, 2.5, BLACK, 0.65)
end

function Fittings.vent(wall: Wall.Wall, tone: Tones, u: number, v: number, w: number, h: number)
	wall:box(u, v, w, h, DEPTH.core, 0.05, tone.alt)
	for y = 0.4, h - 0.6, 0.8 do
		wall:pane(0.05, u + 0.4, v + y, w - 0.8, 0.45, BLACK, 0.25)
	end
end

-- Vertical pipe with a sideways step and collars.
function Fittings.pipe(wall: Wall.Wall, tone: Tones, u: number, low: number, high: number, step: number?)
	local colour = tone.light
	local out, thick = DEPTH.pipe, 0.7
	if step and high - low > 8 then
		local bend = low + math.floor((high - low) * 0.55)
		wall:box(u, low, thick, bend - low, out - thick, out, colour)
		wall:box(math.min(u, u + step), bend, math.abs(step) + thick, thick, out - thick, out, colour)
		wall:box(u + step, bend + thick, thick, high - bend - thick, out - thick, out, colour)
	else
		wall:box(u, low, thick, high - low, out - thick, out, colour)
	end
	for v = low + 3, high - 3, 14 do
		wall:box(u - 0.2, v, thick + 0.4, 0.5, DEPTH.core, out + 0.15, tone.deep)
	end
end

function Fittings.balcony(wall: Wall.Wall, tone: Tones, u: number, v: number, w: number, solid: boolean)
	local out = DEPTH.slab
	wall:box(u, v, w, 0.6, DEPTH.core, out, tone.light)
	if solid then
		wall:box(u, v + 0.6, w, 2, out - 0.5, out - 0.1, tone.main)
		wall:box(u, v + 2.6, w, 0.35, out - 0.6, out + 0.1, tone.pale)
	else
		wall:box(u, v + 2.7, w, 0.35, out - 0.5, out - 0.1, tone.pale)
		for index = 0, 3 do
			wall:box(u + index * (w - 0.35) / 3, v + 0.6, 0.35, 2.1, out - 0.45, out - 0.15, tone.light)
		end
	end
	for _, left in { u, u + w - 0.35 } do
		wall:box(left, v + 2.7, 0.35, 0.35, DEPTH.core, out - 0.5, tone.light)
	end
	wall:pane(DEPTH.core, u, v - 2, w, 2, BLACK, 0.5)
end

-- Panels, seams and stains on calm wall. They cost no parts apart from one raised plate now and then.
function Fittings.calm(
	wall: Wall.Wall,
	tone: Tones,
	random: Random,
	u: number,
	v: number,
	w: number,
	h: number,
	plate: number
)
	if random() < plate then
		-- One or two raised plates with seams, bolts and worn patches.
		local count = if w > 5 and random() < 0.6 then 2 else 1
		local share = if count == 2 then 0.35 + random() * 0.3 else 1
		local at = u + 0.4
		for index = 1, count do
			local wide = (w - 0.8 - (count - 1) * 0.5) * (if index == 1 then share else 1 - share)
			local low = v + 0.5 + math.floor(random() * 2) * 0.5
			local high = h - 1 - math.floor(random() * 3) * 0.5
			local to = -0.55 + math.floor(random() * 3) * 0.2
			local roll = random()
			local colour = if roll < 0.45 then tone.alt elseif roll < 0.68 then tone.light else tone.main
			wall:box(at, low, wide, high, DEPTH.core, to, colour)
			wall:pane(to, at, low + math.floor(high * 0.45), wide, 0.25, BLACK, 0.35)
			for _ = 1, 3 do
				local long = math.min(1 + math.floor(random() * 3), wide)
				wall:pane(
					to,
					at + math.floor(random() * (wide - long) * 2) / 2,
					low + math.floor(random() * (high - 0.5) * 2) / 2,
					long,
					0.5,
					if random() < 0.7 then BLACK else tone.pale,
					0.72
				)
			end
			if wide > 3 and random() < 0.5 then
				wall:pane(to, at + 0.5, low + 0.6, 0.7, 0.7, BLACK, 0.3)
				wall:pane(to, at + 1.6, low + 0.6, 0.7, 0.7, BLACK, 0.3)
			end
			at += wide + 0.5
		end
	else
		for _ = 1, 2 + math.floor(random() * 3) do
			local bw = 1 + math.floor(random() * 4)
			local at = u + math.floor(random() * math.max(1, w - bw))
			local colour = if random() < 0.55 then BLACK else tone.pale
			wall:pane(DEPTH.core, at, v + math.floor(random() * (h - 1)), bw, 0.5, colour, 0.68)
		end
	end
end

-- Shade under something that sticks out: two steps, darkest at the top.
function Fittings.shade(wall: Wall.Wall, depth: number, u: number, top: number, w: number, high: number)
	wall:pane(depth, u, top - high * 0.4, w, high * 0.4, BLACK, 0.45)
	wall:pane(depth, u, top - high, w, high * 0.6, BLACK, 0.72)
end

-- Light that falls on a wall from a strip or a window: steps fading away from `from` over `long` studs.
function Fittings.wash(
	wall: Wall.Wall,
	depth: number,
	u: number,
	from: number,
	w: number,
	long: number,
	colour: Rgb,
	alpha: number
)
	local steps = 5
	local each = long / steps
	for index = 0, steps - 1 do
		local v = if long > 0 then from + index * each else from + (index + 1) * each
		wall:pane(depth, u, v, w, math.abs(each), colour, alpha + (1 - alpha) * index / steps)
	end
end

function Fittings.aerial(kit: Kit.Kit, x: number, y: number, z: number, high: number, arms: number)
	local dark = Palette.solid.trim
	kit:box(x - 0.6, y, z - 0.6, 1.2, high * 0.55, 1.2, dark, { detail = true })
	kit:box(x - 0.3, y + high * 0.55, z - 0.3, 0.6, high * 0.45, 0.6, dark, { detail = true })
	for index = 1, arms do
		local long = 5 - index
		kit:box(
			x - long / 2,
			y + high * (0.4 + index * 0.13),
			z - 0.2,
			long,
			0.4,
			0.4,
			dark,
			{ detail = true, shadow = false }
		)
	end
	kit:glow(x - 0.35, y + high, z - 0.35, 0.7, 0.7, 0.7, "red", { detail = true })
end

-- Water tank on legs, stepped so it reads round.
function Fittings.tank(kit: Kit.Kit, tone: Tones, x: number, y: number, z: number, size: number)
	local high = size * 1.1
	for _, leg in { { 0.8, 0.8 }, { size - 1.6, 0.8 }, { 0.8, size - 1.6 }, { size - 1.6, size - 1.6 } } do
		kit:box(x + leg[1], y, z + leg[2], 0.8, 3, 0.8, "steel", { detail = true })
	end
	kit:box(x + 1, y + 3, z, size - 2, high, size, tone.alt)
	kit:box(x, y + 3, z + 1, size, high, size - 2, tone.alt)
	kit:box(x - 0.2, y + 3 + high * 0.6, z + 0.8, size + 0.4, 0.5, size - 1.6, tone.deep, { detail = true })
	kit:box(x + 1.5, y + 3 + high, z + 1.5, size - 3, 1, size - 3, tone.light)
end

-- Roof cooling unit with a dark fan well on top.
function Fittings.roofUnit(
	kit: Kit.Kit,
	tone: Tones,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	h: number
)
	kit:box(x, y, z, w, 0.6, d, "trim")
	kit:box(x + 0.4, y + 0.6, z + 0.4, w - 0.8, h, d - 0.8, tone.light)
	local size = math.min(w, d) - 2
	kit:box(x + 1, y + h + 0.6, z + 1, size, 0.4, size, "black", { detail = true })
	kit:box(
		x + 1 + size / 2 - 0.3,
		y + h + 1,
		z + 1,
		0.6,
		0.2,
		size,
		tone.pale,
		{ detail = true, shadow = false }
	)
	kit:box(
		x + 1,
		y + h + 1.25,
		z + 0.7 + size / 2,
		size,
		0.2,
		0.6,
		tone.pale,
		{ detail = true, shadow = false }
	)
	for up = 1.2, h - 0.4, 1 do
		kit:box(x + 1, y + up, z + d - 0.45, w - 2, 0.4, 0.3, "trim", { detail = true, shadow = false })
	end
end

return Fittings
