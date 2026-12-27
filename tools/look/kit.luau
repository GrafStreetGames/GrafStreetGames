--!strict
-- What a unit uses to place things. It only collects; bake.luau turns the result into Instances.
local Palette = require("./palette")
local Types = require("./types")
local merge = require("./merge")

type Rgb = Types.Rgb

export type PanelOptions = { back: Rgb?, bright: number?, mirror: boolean?, pixels: number? }
-- Without angle it is a point light; with one, a spot light aimed at `face` ("-y" is down).
export type LightOptions = { shadows: boolean?, angle: number?, face: string? }

local NEIGHBOUR_COLOUR = 0.13 -- share of lit panes that take a second colour
local CABLE_STEP = 3

local Kit = {}
Kit.__index = Kit

function Kit.new(name: string)
	return setmetatable({
		name = name,
		current = "Main",
		boxes = {} :: { Types.Box },
		panels = {} :: { Types.Panel },
		lights = {} :: { Types.Light },
		hazes = {} :: { Types.Haze },
		clouds = {} :: { Types.Cloud },
		rains = {} :: { Types.Rain },
		beams = {} :: { Types.Beam },
	}, Kit)
end

export type Kit = typeof(Kit.new(""))

-- Repeatable random numbers from 0 to 1: the same seed always gives the same city.
function Kit.random(seed: number): () -> number
	local state = (seed * 7919 + 104729) % 2147483647
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function pick(list: { [string]: Rgb }, colour: string | Rgb): Rgb
	if typeof(colour) == "string" then
		return assert(list[colour], `no colour named {colour}`)
	end
	return colour :: Rgb
end

-- Everything placed after this lands in a folder with this name.
function Kit.group(self: Kit, name: string)
	self.current = name
end

function Kit.box(
	self: Kit,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	colour: string | Rgb,
	options: Types.BoxOptions?
)
	assert(sx > 0 and sy > 0 and sz > 0, `{self.name}/{self.current}: box without volume at {x}, {y}, {z}`)
	table.insert(self.boxes, {
		x = x,
		y = y,
		z = z,
		sx = sx,
		sy = sy,
		sz = sz,
		colour = pick(Palette.solid, colour),
		glow = false,
		group = self.current,
		options = options or {},
	})
end

-- A Neon box. Use it for lamps, tubes and strips; use windows() or panel() for panes and screens.
function Kit.glow(
	self: Kit,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	colour: string | Rgb,
	options: Types.BoxOptions?
)
	table.insert(self.boxes, {
		x = x,
		y = y,
		z = z,
		sx = sx,
		sy = sy,
		sz = sz,
		colour = pick(Palette.neon, colour),
		glow = true,
		group = self.current,
		options = options or {},
	})
end

-- Voxel model: `at(x, y, z)` returns a solid colour name, "!name" for a neon colour, or nil for air.
function Kit.voxels(
	self: Kit,
	x: number,
	y: number,
	z: number,
	cell: number,
	size: { number },
	at: (number, number, number) -> string?,
	options: Types.BoxOptions?
)
	for _, piece in merge(size[1], size[2], size[3], at) do
		local glows = piece.key:sub(1, 1) == "!"
		local place = if glows then Kit.glow else Kit.box
		place(
			self,
			x + piece.x * cell,
			y + piece.y * cell,
			z + piece.z * cell,
			piece.sx * cell,
			piece.sy * cell,
			piece.sz * cell,
			if glows then piece.key:sub(2) else piece.key,
			options
		)
	end
end

-- Flat, exact colours on a wall: screens, signs and window fields. One part, any number of rectangles.
function Kit.panel(
	self: Kit,
	face: Types.Face,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	panes: { Types.Pane },
	options: PanelOptions?
)
	local given: PanelOptions = options or {}
	table.insert(self.panels, {
		face = face,
		x = x,
		y = y,
		z = z,
		w = w,
		h = h,
		back = given.back,
		bright = given.bright or 1,
		pixels = given.pixels,
		panes = panes,
		mirror = given.mirror or false,
		group = self.current,
	})
end

function Kit.windows(self: Kit, rule: Types.WindowRule)
	local nextRandom = Kit.random(rule.seed)
	local columns, rows = rule.w // rule.cellW, rule.h // rule.cellH
	local marginU = (rule.w - columns * rule.cellW + rule.cellW - rule.paneW) / 2
	local marginV = (rule.h - rows * rule.cellH + rule.cellH - rule.paneH) / 2
	local panes: { Types.Pane } = {}
	for row = 0, rows - 1 do
		local before = false
		for column = 0, columns - 1 do
			local lit = nextRandom() < rule.lit
			if column > 0 and nextRandom() < (rule.run or 0) then
				lit = before
			end
			before = lit
			local colour = rule.unlit
			if lit then
				local other = #rule.colours > 1 and nextRandom() < NEIGHBOUR_COLOUR
				local index = if other then 2 + math.floor(nextRandom() * (#rule.colours - 1)) else 1
				colour = rule.colours[math.min(index, #rule.colours)]
			end
			if colour then
				table.insert(panes, {
					u = marginU + column * rule.cellW,
					v = marginV + row * rule.cellH,
					w = rule.paneW,
					h = rule.paneH,
					colour = colour,
				})
			end
		end
	end
	self:panel(rule.face, rule.x, rule.y, rule.z, rule.w, rule.h, panes, {
		back = rule.back,
		bright = rule.bright,
		mirror = rule.mirror,
	})
end

function Kit.light(
	self: Kit,
	x: number,
	y: number,
	z: number,
	colour: string | Rgb,
	range: number,
	brightness: number,
	options: LightOptions?
)
	local given: LightOptions = options or {}
	table.insert(self.lights, {
		x = x,
		y = y,
		z = z,
		colour = pick(Palette.light, colour),
		range = range,
		brightness = brightness,
		shadows = given.shadows or false,
		angle = given.angle,
		face = given.face,
		group = self.current,
	})
end

-- Glowing local fog: slow smoke puffs inside a box. alpha is the transparency of one puff (0.86 to 0.94).
function Kit.haze(
	self: Kit,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	colour: string | Rgb,
	puff: number,
	count: number,
	alpha: number
)
	table.insert(self.hazes, {
		x = x,
		y = y,
		z = z,
		sx = sx,
		sy = sy,
		sz = sz,
		colour = pick(Palette.haze, colour),
		puff = puff,
		count = count,
		alpha = alpha,
		group = self.current,
	})
end

function Kit.cloud(
	self: Kit,
	x: number,
	y: number,
	z: number,
	size: number,
	turn: number,
	colour: string | Rgb,
	bright: number,
	alpha: number
)
	table.insert(self.clouds, {
		x = x,
		y = y,
		z = z,
		size = size,
		turn = turn,
		colour = pick(Palette.cloud, colour),
		bright = bright,
		alpha = alpha,
		group = self.current,
	})
end

function Kit.rain(self: Kit, x: number, y: number, z: number, sx: number, sz: number, rate: number)
	table.insert(self.rains, { x = x, y = y, z = z, sx = sx, sz = sz, rate = rate, group = self.current })
end

-- A cone of light: w0 wide at `from`, w1 wide at `to`, where it has faded out.
function Kit.beam(
	self: Kit,
	from: { number },
	to: { number },
	w0: number,
	w1: number,
	colour: string | Rgb,
	alpha: number
)
	table.insert(self.beams, {
		from = from,
		to = to,
		w0 = w0,
		w1 = w1,
		colour = pick(Palette.haze, colour),
		alpha = alpha,
		group = self.current,
	})
end

-- A sagging cable of short straight blocks, stepped like everything else.
function Kit.cable(
	self: Kit,
	from: { number },
	to: { number },
	sag: number,
	thick: number,
	colour: string | Rgb
)
	local dx, dz = to[1] - from[1], to[3] - from[3]
	local alongX = math.abs(dx) >= math.abs(dz)
	local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dz)) / CABLE_STEP))
	for step = 0, steps - 1 do
		local a = (step + 0.5) / steps
		local x, z = from[1] + dx * a, from[3] + dz * a
		local y = from[2] + (to[2] - from[2]) * a - sag * 4 * a * (1 - a)
		local long = math.max(math.abs(dx), math.abs(dz)) / steps
		local sx = if alongX then long else thick
		local sz = if alongX then thick else long
		self:box(
			x - sx / 2,
			math.round(y * 4) / 4,
			z - sz / 2,
			sx,
			thick,
			sz,
			colour,
			{ detail = true, shadow = false }
		)
	end
end

-- A railing along x or z: posts, top rail, middle rail. (x, y, z) is its lowest corner.
function Kit.railing(self: Kit, axis: "x" | "z", x: number, y: number, z: number, long: number, gap: number)
	local function piece(along: number, up: number, length: number, high: number, thick: number)
		local off = (0.6 - thick) / 2
		if axis == "x" then
			self:box(x + along, y + up, z + off, length, high, thick, "steel", { detail = true })
		else
			self:box(x + off, y + up, z + along, thick, high, length, "steel", { detail = true })
		end
	end
	local posts = math.max(1, math.round(long / gap))
	for index = 0, posts do
		piece(math.min(index * long / posts, long - 0.6), 0, 0.6, 3.4, 0.6)
	end
	piece(0, 3.4, long, 0.4, 0.8)
	piece(0, 1.6, long, 0.35, 0.35)
end

return Kit
