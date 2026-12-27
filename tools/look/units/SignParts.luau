--!strict
-- Building blocks for signs. A mount is a wall seen from outside: u runs right, v up, d out from the wall.
local Glyphs = require("./Glyphs")
local Kit = require("../kit")
local Rails = require("../rails")
local Types = require("../types")

type Kit = Kit.Kit
type Rgb = Types.Rgb
type Pane = Types.Pane
export type Wall = "+x" | "-x" | "+z" | "-z"
export type Mount = { kit: Kit, face: Wall, x: number, y: number, z: number, wide: number? }

local BOARD = 0.5 -- thickness of a dark board
local RIM = 0.5
local TUBE = 0.4
local INTO = 1.3 -- brackets reach this far into a wall, past its relief
local PLATE = 0.15
local SPILL_STEPS = 12

local Parts = {}

-- (x, y, z) is the lower left corner of the wall as seen from outside, on its outer plane.
function Parts.mount(kit: Kit, face: Wall, x: number, y: number, z: number, wide: number?): Mount
	return { kit = kit, face = face, x = x, y = y, z = z, wide = wide }
end

local function place(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	t: number
): (number, number, number, number, number)
	if m.face == "+z" then
		return m.x + u, m.y + v, m.z + d, w, t
	elseif m.face == "-z" then
		return m.x - u - w, m.y + v, m.z - d - t, w, t
	elseif m.face == "+x" then
		return m.x + d, m.y + v, m.z - u - w, t, w
	end
	return m.x - d - t, m.y + v, m.z + u, t, w
end

function Parts.solid(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	t: number,
	colour: string | Rgb,
	options: Types.BoxOptions?
)
	local x, y, z, sx, sz = place(m, u, v, d, w, t)
	m.kit:box(x, y, z, sx, h, sz, colour, options or { detail = true, shadow = false })
end

function Parts.tube(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	t: number,
	colour: string,
	mirror: boolean?
)
	local x, y, z, sx, sz = place(m, u, v, d, w, t)
	m.kit:glow(x, y, z, sx, h, sz, colour, { detail = true, mirror = mirror })
end

function Parts.sheet(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	panes: { Pane },
	options: Kit.PanelOptions?
)
	local x, y, z = place(m, u, v, d, w, 0)
	m.kit:panel(m.face, x, y, z, w, h, panes, options)
end

function Parts.lamp(
	m: Mount,
	u: number,
	v: number,
	d: number,
	colour: string,
	range: number,
	brightness: number
)
	local x, y, z = place(m, u, v, d, 0, 0)
	m.kit:light(x, y, z, colour, range, brightness)
end

-- Coloured light on the wall behind a sign, drawn as stepped sheets so it needs no light source.
-- (u, v, w, h) is the sign; reach is how far the glow runs past it. It never runs past the edge of the wall.
function Parts.spill(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	reach: number,
	colour: Rgb,
	strength: number
)
	local panes: { Pane } = {}
	local left = math.max(u - reach, if m.wide then 0 else -math.huge)
	local right = math.min(u + w + reach, m.wide or math.huge)
	local function add(from: number, low: number, to: number, high: number, alpha: number)
		local a, b = math.max(from, left), math.min(to, right)
		if b > a and high > low then
			table.insert(panes, {
				u = a - left,
				v = low - v + reach,
				w = b - a,
				h = high - low,
				colour = colour,
				alpha = alpha,
			})
		end
	end
	for step = 0, SPILL_STEPS - 1 do
		local out = reach * (1 - step / SPILL_STEPS) ^ 1.6
		local notch = out * 0.4
		local alpha = 1 - strength * 5 / SPILL_STEPS
		-- Three rectangles that do not overlap round the corners.
		add(u - out, v - out + notch, u + w + out, v + h + out - notch, alpha)
		add(u - out + notch, v - out, u + w + out - notch, v - out + notch, alpha)
		add(u - out + notch, v + h + out - notch, u + w + out - notch, v + h + out, alpha)
	end
	Parts.sheet(m, left, v - reach, d, right - left, h + reach * 2, panes)
end

-- Four thin bars around (u, v, w, h). A gap leaves the lower right corner open, as if a tube had failed.
function Parts.outline(
	u: number,
	v: number,
	w: number,
	h: number,
	thick: number,
	put: (u: number, v: number, w: number, h: number) -> (),
	gap: number?
)
	local open = gap or 0
	put(u, v, w - open, thick)
	put(u, v + h - thick, w, thick)
	put(u, v + thick, thick, h - thick * 2)
	put(u + w - thick, v + thick + open, thick, h - thick * 2 - open)
end

-- Dark board with a raised rim and brackets to the wall behind it. Returns the depth of its front.
function Parts.board(m: Mount, u: number, v: number, d: number, w: number, h: number): number
	Parts.solid(m, u, v, d, w, h, BOARD, "black")
	Parts.outline(u - RIM, v - RIM, w + RIM * 2, h + RIM * 2, RIM, function(pu, pv, pw, ph)
		Parts.solid(m, pu, pv, d - 0.2, pw, ph, BOARD + 0.6, "steel")
	end)
	if d > 0.8 then
		for _, at in { u + w * 0.18, u + w * 0.78 } do
			for _, up in { v + h * 0.2, v + h * 0.75 } do
				Parts.solid(m, at, up, -INTO, 0.6, 0.6, d + INTO, "steel")
			end
		end
	end
	return d + BOARD
end

-- Brackets that hold a tube or sheet far off a wall that steps back. (u, v) is the lower left end of a level one.
function Parts.stays(m: Mount, u: number, v: number, w: number, back: number, d: number)
	for _, at in { 0.1, 0.5, 0.9 } do
		Parts.solid(m, u + w * at - 0.3, v + 0.1, back, 0.6, 0.6, d - back + 0.1, "steel")
	end
end

-- Glyphs built from glowing tubes on one dark plate each, reading right. `foot` recolours the lowest rows.
function Parts.word(
	m: Mount,
	picks: { number },
	u: number,
	v: number,
	d: number,
	pixel: number,
	colour: string,
	foot: string?,
	mirror: boolean?,
	bare: boolean?
): number
	local step = (Glyphs.WIDE + 1.5) * pixel
	for index, pick in picks do
		local panes: { Pane } = {}
		Glyphs.panes(panes, Glyphs.set[pick], 0, 0, pixel, { 0, 0, 0 })
		if not bare then
			local left = u + (index - 1) * step
			Parts.solid(m, left, v, d - PLATE, Glyphs.WIDE * pixel, Glyphs.HIGH * pixel, PLATE, "black")
		end
		for _, pane in panes do
			local low = pane.v < pixel * 1.5
			Parts.tube(
				m,
				u + (index - 1) * step + pane.u,
				v + pane.v,
				d,
				pane.w,
				pane.h,
				TUBE,
				if low and foot then foot else colour,
				mirror
			)
		end
	end
	return #picks * step - 1.5 * pixel
end

-- A lit box that sticks out of the wall, readable from both sides along the street.
-- (u, v) is its lower edge on the wall, gap the bare bracket, reach its width, thick its depth along the wall.
function Parts.blade(
	m: Mount,
	u: number,
	v: number,
	gap: number,
	reach: number,
	h: number,
	paint: (into: { Pane }, w: number, h: number) -> (),
	rim: string?,
	bright: number?,
	mirror: boolean?
)
	local thick = 1
	Parts.solid(m, u, v, gap, thick, h, reach, "black")
	Parts.solid(m, u - 0.25, v - 0.5, gap - 0.25, thick + 0.5, 0.5, reach + 0.5, "steel")
	Parts.solid(m, u - 0.25, v + h, gap - 0.25, thick + 0.5, 0.5, reach + 0.5, "steel")
	Parts.solid(m, u + 0.2, v + h * 0.16, -INTO, 0.6, 0.6, gap + INTO, "steel")
	Parts.solid(m, u + 0.2, v + h * 0.82, -INTO, 0.6, 0.6, gap + INTO, "steel")
	Parts.solid(m, u + 0.2, v + h + 0.5, 0, 0.6, 0.6, gap + reach * 0.7, "steel")
	if rim then
		-- Tubes on the narrow outer edge: one long, one short, so it is not a plain frame.
		Parts.tube(m, u + 0.2, v + h * 0.22, gap + reach, 0.6, h * 0.78, 0.35, rim, mirror)
		Parts.tube(m, u + 0.2, v, gap + reach, 0.6, h * 0.14, 0.35, rim, mirror)
	end
	local panes: { Pane } = {}
	paint(panes, reach, h)
	local x, y, z, sx, sz = place(m, u, v, gap, thick, reach)
	local options: Kit.PanelOptions = { bright = bright or 1.35, mirror = mirror }
	if m.face == "+x" or m.face == "-x" then
		m.kit:panel("+z", x, y, z + sz, sx, h, panes, options)
		m.kit:panel("-z", x, y, z, sx, h, panes, options)
	else
		m.kit:panel("+x", x + sx, y, z, sz, h, panes, options)
		m.kit:panel("-x", x, y, z, sz, h, panes, options)
	end
end

-- Lattice frame that carries a sign on a roof: two chords, posts and braces.
function Parts.truss(m: Mount, u: number, v: number, d: number, w: number, h: number)
	Parts.solid(m, u, v + h - 0.6, d, w, 0.6, 0.8, "steel")
	Parts.solid(m, u, v + 0.8, d, w, 0.5, 0.8, "steel")
	local bays = math.max(2, math.round(w / 6))
	for bay = 0, bays do
		Parts.solid(m, u + (w - 0.7) * bay / bays, v, d, 0.7, h, 0.8, "steel")
		Parts.solid(m, u + (w - 0.7) * bay / bays, v, d - 3, 0.7, 0.7, 3, "steel")
		if bay < bays and bay % 2 == 0 then
			local long = w / bays
			local x1, y1, z1 = place(m, u + long * bay + 0.4, v + 1, d + 0.4, 0, 0)
			local x2, y2, z2 = place(m, u + long * (bay + 1), v + h - 0.3, d + 0.4, 0, 0)
			Rails.bar(
				m.kit,
				{ x1, y1, z1 },
				{ x2, y2, z2 },
				0.4,
				0.4,
				"steelRed",
				{ name = "Rail", detail = true }
			)
		end
	end
end

-- Band of light around a building corner: panes between mullions, dark lips above and below.
function Parts.lightbox(
	m: Mount,
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	shades: { Rgb },
	cell: number,
	edge: string,
	bright: number,
	mirror: boolean?
)
	Parts.solid(m, u, v - 0.8, 0, w, 0.8, d + 0.6, "trim")
	Parts.solid(m, u, v + h, 0, w, 0.8, d + 0.6, "trim")
	Parts.solid(m, u, v, 0, w, h, d, "black")
	Parts.tube(m, u, v + h + 0.8, d - 0.2, w, 0.4, 0.4, edge, mirror)
	Parts.tube(m, u, v - 1.2, d - 0.2, w, 0.4, 0.4, edge, mirror)
	local panes: { Pane } = {}
	local count = math.max(1, math.round(w / cell))
	local wide = w / count
	for index = 0, count - 1 do
		local left = index * wide + 0.35
		-- Hotter in the middle, like a tube behind frosted glass.
		table.insert(panes, { u = left, v = 0.3, w = wide - 0.7, h = h - 0.6, colour = shades[1] })
		table.insert(panes, { u = left, v = h * 0.24, w = wide - 0.7, h = h * 0.52, colour = shades[2] })
		if index % 3 == 1 then
			Glyphs.panes(
				panes,
				Glyphs.set[(index * 5) % #Glyphs.set + 1],
				left + wide * 0.3,
				h * 0.2,
				h * 0.085,
				shades[3]
			)
		end
	end
	Parts.sheet(m, u, v, d, w, h, panes, { bright = bright, mirror = mirror })
end

return Parts
