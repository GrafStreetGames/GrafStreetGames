--!strict
-- One wall of a building in its own coordinates: u runs right and v runs up, seen from outside, and depth runs
-- outwards from the wall plane (negative is inside the wall). Panes are collected per depth into few panels.
local Kit = require("../../kit")
local Types = require("../../types")

type Rgb = Types.Rgb
export type Rect = { x: number, z: number, w: number, d: number }

local CHUNK = 90 -- one panel covers at most this height, so its canvas keeps 10 pixels per stud
local MIRROR_TOP = 88 -- the mirrored copy has to stay inside the podium
local SMALL = 5 -- smaller faces than this cast no shadow

local Wall = {}
Wall.__index = Wall

local function build(
	kit: Kit.Kit,
	face: Types.Face,
	rect: Rect,
	base: number,
	height: number,
	mirror: boolean
)
	return setmetatable({
		kit = kit,
		face = face,
		rect = rect,
		base = base,
		height = height,
		length = if face == "+z" or face == "-z" then rect.w else rect.d,
		mirror = mirror,
		pixels = 8 :: number?, -- of the canvas, per stud; far walls need fewer
		layers = {} :: { [string]: { depth: number, bright: number, mirror: boolean, panes: { Types.Pane } } },
		order = {} :: { string },
	}, Wall)
end
Wall.new = build

export type Wall = typeof(build((nil :: any) :: Kit.Kit, "+z", { x = 0, z = 0, w = 1, d = 1 }, 0, 1, false))

-- Lowest corner and size of a box given in wall coordinates.
local function place(self: Wall, u: number, v: number, w: number, h: number, from: number, to: number)
	local r, y = self.rect, self.base + v
	if self.face == "+z" then
		return r.x + u, y, r.z + r.d + from, w, h, to - from
	elseif self.face == "-z" then
		return r.x + r.w - u - w, y, r.z - to, w, h, to - from
	elseif self.face == "+x" then
		return r.x + r.w + from, y, r.z + r.d - u - w, to - from, h, w
	end
	return r.x - to, y, r.z + u, to - from, h, w
end

function Wall.box(
	self: Wall,
	u: number,
	v: number,
	w: number,
	h: number,
	from: number,
	to: number,
	colour: string | Rgb
)
	local x, y, z, sx, sy, sz = place(self, u, v, w, h, from, to)
	self.kit:box(
		x,
		y,
		z,
		sx,
		sy,
		sz,
		colour,
		{ detail = true, shadow = if w * h < SMALL then false else nil }
	)
end

function Wall.glow(
	self: Wall,
	u: number,
	v: number,
	w: number,
	h: number,
	from: number,
	to: number,
	colour: string
)
	local x, y, z, sx, sy, sz = place(self, u, v, w, h, from, to)
	self.kit:glow(x, y, z, sx, sy, sz, colour, { detail = true, mirror = self.mirror and y + h < MIRROR_TOP })
end

-- A flat coloured rectangle on the surface at `depth`. alpha is its transparency.
function Wall.pane(
	self: Wall,
	depth: number,
	u: number,
	v: number,
	w: number,
	h: number,
	colour: Rgb,
	alpha: number?,
	bright: number?
)
	local shine = bright or 1
	local chunk = v // CHUNK
	local key = `{depth}/{shine}/{chunk}`
	local layer = self.layers[key]
	if not layer then
		layer = {
			depth = depth,
			bright = shine,
			mirror = self.mirror and self.base + (chunk + 1) * CHUNK <= MIRROR_TOP + 4,
			panes = {},
		}
		self.layers[key] = layer
		table.insert(self.order, key)
	end
	table.insert(layer.panes, { u = u, v = v, w = w, h = h, colour = colour, alpha = alpha })
end

-- Turns the collected panes into panels, each as tight as its panes allow.
function Wall.finish(self: Wall)
	for _, key in self.order do
		local layer = self.layers[key]
		local left: number, low: number = math.huge, math.huge
		local right: number, high: number = -math.huge, -math.huge
		for _, pane in layer.panes do
			left = math.min(left, pane.u)
			low = math.min(low, pane.v)
			right = math.max(right, pane.u + pane.w)
			high = math.max(high, pane.v + pane.h)
		end
		for _, pane in layer.panes do
			pane.u -= left
			pane.v -= low
		end
		local depth = layer.depth
		local x, y, z = place(self, left, low, right - left, high - low, depth, depth)
		self.kit:panel(self.face, x, y, z, right - left, high - low, layer.panes, {
			bright = layer.bright,
			mirror = layer.mirror,
			pixels = self.pixels,
		})
	end
	self.layers, self.order = {}, {}
end

return Wall
