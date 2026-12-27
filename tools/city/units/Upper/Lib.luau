--!strict
-- Shared by the pieces of the upper city only: its colours, faces of buildings, and what must stay bare.
local Kit = require("../../kit")
local Layout = require("../../layout")

export type Rgb = { number }

local UP = Layout.UP
local Lib = {}

Lib.STONE = { 216, 209, 194 }
Lib.STONE_WARM = { 222, 205, 180 }
Lib.PAVE = { 188, 189, 188 }
Lib.PAVE_DARK = { 168, 170, 174 }
Lib.INLAY = { 132, 134, 142 }
Lib.EDGE = { 236, 232, 222 }
Lib.PLINTH = { 120, 118, 118 }
Lib.STEEL = { 58, 63, 72 }
Lib.TIMBER = { 150, 104, 66 }
Lib.LEAF = { 122, 178, 86 }
Lib.LEAF2 = { 160, 208, 104 }
Lib.LEAF3 = { 96, 158, 90 }
Lib.SOIL = { 92, 72, 58 }
Lib.WARM_LINE = { 196, 150, 88 } -- Neon: looks brighter than this
Lib.HAZE = { 170, 196, 222 }

Lib.GLOW = { material = "Neon", solid = false, shadow = false }
Lib.DECOR = { solid = false, shadow = false }
Lib.SOFT = { solid = false }
Lib.METAL = { material = "Metal", solid = false }

function Lib.mix(a: Rgb, b: Rgb, t: number): Rgb
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- A repeatable number from 0 to 1.
function Lib.noise(a: number, b: number?): number
	return math.abs(math.sin(a * 12.9898 + (b or 0) * 78.233) * 43758.5453) % 1
end

-- True if a box keeps out of the bare space in front of every wall run and portal gate of the upper level.
function Lib.clear(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): boolean
	if y0 > UP + 18 or y1 < UP + 0.3 then
		return true
	end
	local function meets(face: string, at: number, from: number, to: number, deep: number): boolean
		local n = Layout.WAY[face]
		if n[1] ~= 0 then
			local a, b = at + n[1] * 0.05, at + n[1] * deep
			return x1 > math.min(a, b) and x0 < math.max(a, b) and z1 > from and z0 < to
		end
		local a, b = at + n[2] * 0.05, at + n[2] * deep
		return z1 > math.min(a, b) and z0 < math.max(a, b) and x1 > from and x0 < to
	end
	for _, w in Layout.runs do
		if meets(w.face, w.at, math.min(w.from, w.to), math.max(w.from, w.to), 4.2) then
			return false
		end
	end
	for _, g in Layout.gates do
		local along = Layout.WAY[g.face][1] ~= 0
		local at, mid = if along then g.x else g.z, if along then g.z else g.x
		if meets(g.face, at, mid - 12, mid + 12, 13) then
			return false
		end
	end
	return true
end

-- One face of a box building. `d` counts outwards from the wall, `a` runs along it.
export type Face = {
	name: string,
	way: { number },
	at: number,
	from: number,
	to: number,
	box: (
		group: string,
		name: string,
		a0: number,
		a1: number,
		y0: number,
		y1: number,
		d0: number,
		d1: number,
		rgb: Rgb,
		options: Kit.Options?
	) -> any,
	point: (a: number, d: number) -> (number, number),
}

function Lib.faces(k: Kit.Kit, b: { number }): { Face }
	local list: { Face } = {}
	for _, name in { "+x", "-x", "+z", "-z" } do
		local n = Layout.WAY[name]
		local alongZ = n[1] ~= 0
		local at = if alongZ then (if n[1] > 0 then b[3] else b[1]) else (if n[2] > 0 then b[4] else b[2])
		local way = if alongZ then n[1] else n[2]
		local function point(a: number, d: number): (number, number)
			if alongZ then
				return at + way * d, a
			end
			return a, at + way * d
		end
		table.insert(list, {
			name = name,
			way = n,
			at = at,
			from = if alongZ then b[2] else b[1],
			to = if alongZ then b[4] else b[3],
			point = point,
			box = function(group, part, a0, a1, y0, y1, d0, d1, rgb, options): any
				local x0, z0 = point(a0, d0)
				local x1, z1 = point(a1, d1)
				x0, x1 = math.min(x0, x1), math.max(x0, x1)
				z0, z1 = math.min(z0, z1), math.max(z0, z1)
				if d1 > 0.05 and not Lib.clear(x0, y0, z0, x1, y1, z1) then
					return nil
				end
				return k.box(group, part, x0, y0, z0, x1, y1, z1, rgb, options)
			end,
		})
	end
	return list
end

return Lib
