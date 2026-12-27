--!strict
-- Every railing and stair of the city. A rail is a line through points on the walking surface: posts, hand rail and
-- lower bars run through from point to point, follow stairs, and share one post wherever the line turns.
local Kit = require("./kit")
local Types = require("./types")

type Kit = Kit.Kit
type Colour = string | Types.Rgb
export type Point = { number } -- x, y, z; y is the surface you stand on

-- "post" closes the line with its own post. "wall" runs into something solid. "joined" ends on another line's post.
export type End = "post" | "wall" | "joined"
export type RunOptions = {
	gap: number?, -- largest distance between posts
	from: End?,
	to: End?,
}

local HIGH = 3.5 -- top of the hand rail above the surface
local HAND = { high = 0.4, wide = 0.7 }
local BAR = 0.25 -- thickness of the lower bars
local MIDDLE, LOW = 1.75, 0.5
local POST = 0.5
local JOINT = { high = 0.6, wide = 0.9 } -- block that covers a corner or an end of the hand rail
local GAP = 7

local TREAD = { rise = 0.5, thick = 0.5, tuck = 0.25 } -- tuck: how far a tread reaches under the next one
local STRINGER = { wide = 0.4, high = 1.2 }
local SLAB = 0.8
local EDGE = 0.35 -- from the middle of a rail to the edge of the slab it stands on
local COLUMN = 1
local CABLE_PIECE = 4

local CABLE: Types.BoxOptions = { name = "Cable", detail = true, shadow = false }
local STEEL: Types.BoxOptions = { detail = true }
local HELD: Types.BoxOptions = { name = "Rail" }
local HELD_DETAIL: Types.BoxOptions = { name = "Rail", detail = true }

-- What stops a player: one smooth, invisible sheet under the hand rail. Bars alone would be climbed like a ladder.
-- Shots pass between the bars.
local BLOCK: Types.BoxOptions = { name = "RailBlock", transparency = 1, shadow = false, query = false }
local BLOCK_WIDE = 0.8 -- wider than the hand rail, so nothing sticks out of it
local BLOCK_SHORT = 0.6 -- a tilted sheet ends this far before a corner, or its edges would stand out there

local Rails = {}

Rails.high = HIGH
Rails.edge = EDGE

-- One straight bar between two points on its middle line, at any angle. Level ones along x or z stay plain boxes.
function Rails.bar(
	kit: Kit,
	from: Point,
	to: Point,
	wide: number,
	high: number,
	colour: Colour,
	options: Types.BoxOptions?
)
	local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local flat = math.sqrt(dx * dx + dz * dz)
	local long = math.sqrt(flat * flat + dy * dy)
	local given: Types.BoxOptions = table.clone(options or {} :: Types.BoxOptions)
	local sx, sz = wide, long
	if math.abs(dy) < 0.001 and math.abs(dz) < 0.001 then
		sx, sz = long, wide
	elseif math.abs(dy) > 0.001 or math.abs(dx) > 0.001 then
		given.turn = { yaw = math.atan2(dx, dz), pitch = -math.atan2(dy, flat) }
	end
	kit:box(
		(from[1] + to[1] - sx) / 2,
		(from[2] + to[2] - high) / 2,
		(from[3] + to[3] - sz) / 2,
		sx,
		high,
		sz,
		colour,
		given
	)
end

-- A cable between two points, hanging `sag` studs in the middle. Both ends must lie in something solid.
function Rails.cable(kit: Kit, from: Point, to: Point, sag: number, thick: number, colour: Colour)
	local long = math.sqrt((to[1] - from[1]) ^ 2 + (to[2] - from[2]) ^ 2 + (to[3] - from[3]) ^ 2)
	local pieces = math.max(4, math.ceil(long / CABLE_PIECE))
	local function at(index: number): Point
		local a = index / pieces
		return {
			from[1] + (to[1] - from[1]) * a,
			from[2] + (to[2] - from[2]) * a - sag * 4 * a * (1 - a),
			from[3] + (to[3] - from[3]) * a,
		}
	end
	for index = 1, pieces do
		Rails.bar(kit, at(index - 1), at(index), thick, thick, colour, CABLE)
	end
end

local function lift(point: Point, by: number): Point
	return { point[1], point[2] + by, point[3] }
end

local function post(kit: Kit, at: Point, foot: number)
	local high = HIGH - HAND.high / 2 + foot
	kit:box(at[1] - POST / 2, at[2] - foot, at[3] - POST / 2, POST, high, POST, "steel", STEEL)
end

local function joint(kit: Kit, at: Point)
	kit:box(
		at[1] - JOINT.wide / 2,
		at[2] + HIGH - HAND.high / 2 - JOINT.high / 2,
		at[3] - JOINT.wide / 2,
		JOINT.wide,
		JOINT.high,
		JOINT.wide,
		"trimLight",
		STEEL
	)
end

local function block(kit: Kit, from: Point, to: Point)
	local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local flat = math.sqrt(dx * dx + dz * dz)
	local long = math.sqrt(flat * flat + dy * dy)
	local cut = if dy == 0 then 0 else BLOCK_SHORT / long
	local high = HIGH - 0.1
	local function at(a: number): Point
		return { from[1] + dx * a, from[2] + dy * a + high / 2, from[3] + dz * a }
	end
	Rails.bar(kit, at(cut), at(1 - cut), BLOCK_WIDE, high * flat / long, "steel", BLOCK)
end

-- A railing through all points. Posts and lower bars are relief: see BLOCK for what players touch.
function Rails.run(kit: Kit, points: { Point }, options: RunOptions?)
	local given: RunOptions = options or {}
	for index = 1, #points do
		local at, after, before = points[index], points[index + 1], points[index - 1]
		local kind: End = if index == 1
			then given.from or "post"
			elseif index == #points then given.to or "post"
			else "post"
		if kind == "post" then
			-- Where a stair begins or ends the post also reaches into its stringer.
			local slopes = (after and after[2] ~= at[2]) or (before and before[2] ~= at[2])
			post(kit, at, if slopes then 0.2 else 0)
			joint(kit, at)
		end
		if not after then
			continue
		end
		Rails.bar(
			kit,
			lift(at, HIGH - HAND.high / 2),
			lift(after, HIGH - HAND.high / 2),
			HAND.wide,
			HAND.high,
			"trimLight",
			HELD
		)
		Rails.bar(kit, lift(at, MIDDLE), lift(after, MIDDLE), BAR, BAR, "steel", HELD_DETAIL)
		Rails.bar(kit, lift(at, LOW), lift(after, LOW), BAR, BAR, "steel", HELD_DETAIL)
		block(kit, at, after)
		local long = math.max(math.abs(after[1] - at[1]), math.abs(after[3] - at[3]))
		local bays = math.max(1, math.ceil(long / (given.gap or GAP) - 0.01))
		for bay = 1, bays - 1 do
			local a = bay / bays
			local spot = {
				at[1] + (after[1] - at[1]) * a,
				at[2] + (after[2] - at[2]) * a,
				at[3] + (after[3] - at[3]) * a,
			}
			post(kit, spot, if after[2] ~= at[2] then 0.2 else 0)
		end
	end
end

export type Flight = {
	axis: "x" | "z",
	side: number, -- lower edge of the treads across the flight
	wide: number,
	foot: number, -- where the climb starts along the axis
	head: number, -- where it ends, on either side of the foot
	base: number,
	top: number,
}

-- Treads between two stringers. Its rails stand on the stringers: see Rails.beside.
function Rails.flight(kit: Kit, f: Flight)
	local steps = math.round((f.top - f.base) / TREAD.rise)
	local rise, run = (f.top - f.base) / steps, (f.head - f.foot) / steps
	local tuck = if run > 0 then TREAD.tuck else -TREAD.tuck
	for step = 0, steps - 1 do
		local a = f.foot + step * run
		local b = a + run + (if step < steps - 1 then tuck else 0)
		local low, long = math.min(a, b), math.abs(b - a)
		local y = f.base + (step + 1) * rise - TREAD.thick
		if f.axis == "x" then
			kit:box(low, y, f.side, long, TREAD.thick, f.wide, "trimLight")
		else
			kit:box(f.side, y, low, f.wide, TREAD.thick, long, "trimLight")
		end
	end
	for _, across in { f.side - STRINGER.wide / 2, f.side + f.wide + STRINGER.wide / 2 } do
		local from: Point = if f.axis == "x" then { f.foot, f.base, across } else { across, f.base, f.foot }
		local to: Point = if f.axis == "x" then { f.head, f.top, across } else { across, f.top, f.head }
		Rails.bar(kit, from, to, STRINGER.wide, STRINGER.high, "steelRed", HELD)
	end
end

-- Foot and head of the rail on one side of a flight (-1 is the lower side, 1 the higher one).
function Rails.beside(f: Flight, side: number): (Point, Point)
	local across = if side < 0 then f.side - STRINGER.wide / 2 else f.side + f.wide + STRINGER.wide / 2
	if f.axis == "x" then
		return { f.foot, f.base, across }, { f.head, f.top, across }
	end
	return { across, f.base, f.foot }, { across, f.top, f.head }
end

export type Tower = {
	axis: "x" | "z", -- the way the flights run
	side: number, -- lower edge across, treads of the first flight
	start: number, -- foot of the first flight, which climbs towards higher values
	base: number,
	flights: number,
	rise: number, -- height of one flight
	wide: number,
	deep: number, -- landings, along the axis
	ground: number?, -- where the columns stand, if not at the base
	exit: { Point }?, -- where the outer rail goes on from the last flight
}

-- Stairs that turn back on themselves, with landings on columns. One rail runs up the outside from the ground to the
-- exit, one up the middle. Returns the top of the middle rail, for the caller to close the last landing.
function Rails.tower(kit: Kit, t: Tower): Point
	local run = t.rise / TREAD.rise
	local middle = STRINGER.wide * 2 + 0.2
	local lanes = { t.side, t.side + t.wide + middle }
	local west, east = t.side - STRINGER.wide / 2, lanes[2] + t.wide + STRINGER.wide / 2
	local centre = t.side + t.wide + middle / 2
	local near, far = t.start, t.start + run
	local function at(across: number, y: number, along: number): Point
		return if t.axis == "z" then { across, y, along } else { along, y, across }
	end
	local function slab(
		across: number,
		y: number,
		along: number,
		sizeAcross: number,
		high: number,
		sizeAlong: number,
		colour: string
	)
		local corner = at(across, y, along)
		if t.axis == "z" then
			kit:box(corner[1], y, corner[3], sizeAcross, high, sizeAlong, colour)
		else
			kit:box(corner[1], y, corner[3], sizeAlong, high, sizeAcross, colour)
		end
	end

	local outer: { Point } = { at(west, t.base, near) }
	local inner: { Point } = { at(centre, t.base, near) }
	local tops: { [boolean]: number } = {}
	for turn = 1, t.flights do
		local up = turn % 2 == 1
		local y = t.base + turn * t.rise
		Rails.flight(kit, {
			axis = t.axis,
			side = lanes[if up then 1 else 2],
			wide = t.wide,
			foot = if up then near else far,
			head = if up then far else near,
			base = y - t.rise,
			top = y,
		})
		local edge = if up then far else near
		local back = if up then far + t.deep - EDGE else near - t.deep + EDGE
		local first, second = if up then west else east, if up then east else west
		table.insert(outer, at(first, y, edge))
		table.insert(inner, at(centre, y, edge))
		if turn < t.flights then
			table.insert(outer, at(first, y, back))
			table.insert(outer, at(second, y, back))
			table.insert(outer, at(second, y, edge))
		end
		local low = if up then far else near - t.deep
		slab(west - EDGE, y - SLAB, low, east - west + EDGE * 2, SLAB, t.deep, "trimLight")
		slab(
			west - EDGE - COLUMN * 0.75,
			y - SLAB - 0.8,
			low + (t.deep - 0.8) / 2,
			east - west + EDGE * 2 + COLUMN * 1.5,
			0.8,
			0.8,
			"steel"
		)
		tops[up] = y
	end
	-- Columns stand beside the landings, clear of the way up, and carry the beam under each of them.
	local ground = t.ground or t.base
	for up, y in tops do
		local along = (if up then far else near - t.deep) + t.deep / 2 - COLUMN / 2
		for _, across in { west - EDGE - COLUMN, east + EDGE } do
			slab(across, ground, along, COLUMN, y - 0.2 - ground, COLUMN, "steel")
			slab(across - 0.3, ground, along - 0.3, COLUMN + 0.6, 0.5, COLUMN + 0.6, "wallSlate")
		end
	end
	for _, point in t.exit or {} do
		table.insert(outer, point)
	end
	Rails.run(kit, outer, { gap = 5 })
	Rails.run(kit, inner, { gap = 5 })
	return inner[#inner]
end

return Rails
