--!strict
-- Shapes the street pieces share: a wall-relative frame, chunky railings, stepped diagonals, voxel foliage.
local Kit = require("../../kit")
local Palette = require("../../palette")
local Types = require("../../types")

type Kit = Kit.Kit
type Rgb = Types.Rgb
type Colour = string | Rgb

local RAIL_HIGH = 3.5
local RAIL_THICK = 0.8

local Shapes = {}

Shapes.detail = { detail = true } :: Types.BoxOptions
Shapes.soft = { detail = true, shadow = false } :: Types.BoxOptions
Shapes.mirrored = { detail = true, mirror = true } :: Types.BoxOptions

-- A named solid colour made a little lighter or darker (1 is unchanged).
function Shapes.shade(name: string, amount: number): Rgb
	local colour = Palette.solid[name]
	return {
		math.clamp(math.round(colour[1] * amount), 0, 255),
		math.clamp(math.round(colour[2] * amount), 0, 255),
		math.clamp(math.round(colour[3] * amount), 0, 255),
	}
end

-- Repeatable value from 0 to 1 for one cell.
function Shapes.hash(x: number, y: number, z: number): number
	local value = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453
	return value - math.floor(value)
end

-- Places things on a wall: u runs right and v up as seen from outside, w runs out of the wall.
-- (x, z) is the wall's lower left corner seen from outside.
local Wall = {}
Wall.__index = Wall

function Shapes.wall(kit: Kit, face: "+x" | "+z", x: number, y: number, z: number)
	return setmetatable({ kit = kit, face = face, x = x, y = y, z = z }, Wall)
end
export type Wall = typeof(Shapes.wall(nil :: any, "+x", 0, 0, 0))

local function corner(
	self: Wall,
	u: number,
	w: number,
	su: number,
	sw: number
): (number, number, number, number)
	if self.face == "+x" then
		return self.x + w, self.z - u - su, sw, su
	end
	return self.x + u, self.z + w, su, sw
end

function Wall.box(
	self: Wall,
	u: number,
	v: number,
	w: number,
	su: number,
	sv: number,
	sw: number,
	colour: Colour,
	options: Types.BoxOptions?
)
	local x, z, sx, sz = corner(self, u, w, su, sw)
	self.kit:box(x, self.y + v, z, sx, sv, sz, colour, options)
end

function Wall.glow(
	self: Wall,
	u: number,
	v: number,
	w: number,
	su: number,
	sv: number,
	sw: number,
	colour: Colour,
	mirror: boolean?
)
	local x, z, sx, sz = corner(self, u, w, su, sw)
	self.kit:glow(x, self.y + v, z, sx, sv, sz, colour, { detail = true, mirror = mirror })
end

function Wall.panel(
	self: Wall,
	u: number,
	v: number,
	w: number,
	su: number,
	sv: number,
	panes: { Types.Pane },
	options: Kit.PanelOptions?
)
	local x, z = corner(self, u, w, su, 0)
	self.kit:panel(self.face, x, self.y + v, z, su, sv, panes, options)
end

function Wall.light(
	self: Wall,
	u: number,
	v: number,
	w: number,
	colour: Colour,
	range: number,
	brightness: number,
	shadows: boolean?
)
	local x, z = corner(self, u, w, 0, 0)
	self.kit:light(x, self.y + v, z, colour, range, brightness, { shadows = shadows })
end

function Wall.haze(
	self: Wall,
	u: number,
	v: number,
	w: number,
	su: number,
	sv: number,
	sw: number,
	colour: Colour,
	alpha: number
)
	local x, z, sx, sz = corner(self, u, w, su, sw)
	self.kit:haze(x, self.y + v, z, sx, sv, sz, colour, 9, 8, alpha)
end

-- Chunky railing in welded frames. Posts and hand rail can be leaned on, the rest is relief.
function Shapes.rail(
	kit: Kit,
	axis: "x" | "z",
	x: number,
	y: number,
	z: number,
	long: number,
	frame: number,
	fine: boolean?
)
	local function piece(
		along: number,
		up: number,
		length: number,
		high: number,
		thick: number,
		colour: Colour,
		detail: boolean
	)
		local off = (RAIL_THICK - thick) / 2
		local options: Types.BoxOptions = { detail = detail }
		if axis == "x" then
			kit:box(x + along, y + up, z + off, length, high, thick, colour, options)
		else
			kit:box(x + off, y + up, z + along, thick, high, length, colour, options)
		end
	end
	local count = math.max(1, math.round(long / frame))
	local step = long / count
	for index = 0, count - 1 do
		local start = index * step
		piece(start, 0, 0.7, RAIL_HIGH, 0.7, "steel", false)
		if fine then
			-- Every frame has its own second post, so the row reads as separate welded pieces.
			piece(start + step - 0.5, 0, 0.3, RAIL_HIGH, 0.5, "trim", true)
			piece(start + 0.7, 0.5, step - 1.2, 0.3, 0.3, "steel", true)
		end
		piece(start + 0.7, 1.8, step - 1.2, 0.3, 0.3, "steel", true)
	end
	piece(long - 0.7, 0, 0.7, RAIL_HIGH, 0.7, "steel", false)
	piece(0, RAIL_HIGH, long, 0.5, RAIL_THICK, "trimLight", false)
end

-- Stepped diagonal from (a1, y1) to (a2, y2) along one axis: the voxel version of a truss bar.
function Shapes.diagonal(
	kit: Kit,
	axis: "x" | "z",
	across: number,
	a1: number,
	y1: number,
	a2: number,
	y2: number,
	thick: number,
	steps: number,
	colour: Colour
)
	local along, up = (a2 - a1) / steps, (y2 - y1) / steps
	for index = 0, steps - 1 do
		local a = math.min(a1 + along * index, a1 + along * (index + 1))
		local y = math.min(y1 + up * index, y1 + up * (index + 1))
		local long, high = math.abs(along), math.abs(up) + thick * 0.4
		if axis == "x" then
			kit:box(a, y, across, long, high, thick, colour, Shapes.soft)
		else
			kit:box(across, y, a, thick, high, long, colour, Shapes.soft)
		end
	end
end

-- Thin stepped wire between two points, hanging `sag` studs in the middle.
function Shapes.string(kit: Kit, from: { number }, to: { number }, sag: number)
	local dx, dz = to[1] - from[1], to[3] - from[3]
	local steps = math.ceil(math.max(math.abs(dx), math.abs(dz)))
	local alongX = math.abs(dx) > math.abs(dz)
	for step = 0, steps - 1 do
		local a = (step + 0.5) / steps
		local x, z = from[1] + dx * a, from[3] + dz * a
		local y = from[2] + (to[2] - from[2]) * a - sag * 4 * a * (1 - a)
		local slope = math.abs(to[2] - from[2] - sag * 4 * (1 - 2 * a)) / steps
		kit:box(
			x - (if alongX then 0.5 else 0.1),
			y - slope / 2 - 0.1,
			z - (if alongX then 0.1 else 0.5),
			if alongX then 1 else 0.2,
			slope + 0.2,
			if alongX then 0.2 else 1,
			"black",
			Shapes.soft
		)
	end
end

-- A ragged ball of leaves in 1-stud voxels around (x, y, z).
function Shapes.foliage(kit: Kit, x: number, y: number, z: number, wide: number, high: number, seed: number)
	local cells = wide * 2 + 1
	kit:voxels(x - wide - 0.5, y, z - wide - 0.5, 1, { cells, high, cells }, function(cx, cy, cz)
		local u, v = (cx - wide) / (wide + 0.4), (cz - wide) / (wide + 0.4)
		local h = (cy + 0.5) / high * 2 - 1
		local ragged = Shapes.hash(cx + seed, cy, cz) * 0.6
		if u * u + v * v + h * h * 0.9 + ragged > 1.05 then
			return nil
		end
		return "leaf"
	end, { detail = true })
end

return Shapes
