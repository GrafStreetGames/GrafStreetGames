--!strict
-- Shapes the street pieces share: a wall-relative frame, truss bars, voxel foliage.
local Kit = require("../../kit")
local Palette = require("../../palette")
local Rails = require("../../rails")
local Types = require("../../types")

type Kit = Kit.Kit
type Rgb = Types.Rgb
type Colour = string | Rgb

local Shapes = {}

Shapes.detail = { detail = true } :: Types.BoxOptions
Shapes.soft = { detail = true, shadow = false } :: Types.BoxOptions
Shapes.brace = { name = "Rail", detail = true, shadow = false } :: Types.BoxOptions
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

-- Straight truss bar from (a1, y1) to (a2, y2) along one axis; `across` is its lower side on the other one.
function Shapes.diagonal(
	kit: Kit,
	axis: "x" | "z",
	across: number,
	a1: number,
	y1: number,
	a2: number,
	y2: number,
	thick: number,
	colour: Colour
)
	local middle = across + thick / 2
	local from = if axis == "x" then { a1, y1, middle } else { middle, y1, a1 }
	local to = if axis == "x" then { a2, y2, middle } else { middle, y2, a2 }
	Rails.bar(kit, from, to, thick, thick, colour, Shapes.brace)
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
