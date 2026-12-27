--!strict
-- Two visible faces in one plane flicker. This pulls the smaller of two such faces back a little.
local Types = require("../../types")

type Box = Types.Box
type Side = { box: Box, axis: number, far: boolean }

local GAP = 0.16
local SAME = 0.02
local TOUCH = 0.05
local THIN = 0.35 -- a box this thin moves its face outwards instead
local PASSES = 8
local AXES = { "x", "y", "z" }

local function low(box: Box, axis: number): number
	return (box :: any)[AXES[axis]]
end

local function long(box: Box, axis: number): number
	return (box :: any)["s" .. AXES[axis]]
end

local function overlap(a: Box, b: Box, axis: number): boolean
	return math.min(low(a, axis) + long(a, axis), low(b, axis) + long(b, axis))
			- math.max(low(a, axis), low(b, axis))
		> TOUCH
end

local function pull(side: Side, gap: number)
	local fields = side.box :: any
	local size, start = "s" .. AXES[side.axis], AXES[side.axis]
	local by = if fields[size] > THIN + gap then -gap else gap
	fields[size] += by
	if not side.far then
		fields[start] -= by
	end
end

local function pass(boxes: { Box }, gap: number): number
	local planes: { [string]: { Side } } = {}
	local moved = 0
	for _, box in boxes do
		if box.options.turn or box.options.transparency == 1 then
			continue -- a tilted bar has no face in any of these planes, an invisible part none that flickers
		end
		for axis = 1, 3 do
			for _, far in { false, true } do
				local at = low(box, axis) + (if far then long(box, axis) else 0)
				local key = `{axis}{far}{math.round(at / SAME)}`
				local sides = planes[key]
				if not sides then
					sides = {}
					planes[key] = sides
				end
				local first, second = axis % 3 + 1, (axis + 1) % 3 + 1
				local side: Side = { box = box, axis = axis, far = far }
				local free = true
				for _, other in sides do
					if
						other.box.colour ~= box.colour
						and overlap(box, other.box, first)
						and overlap(box, other.box, second)
					then
						local mine = long(box, first) * long(box, second)
						local theirs = long(other.box, first) * long(other.box, second)
						pull(if mine <= theirs then side else other, gap)
						moved += 1
						free = false
						break
					end
				end
				if free then
					table.insert(sides, side)
				end
			end
		end
	end
	return moved
end

-- Returns how many faces are still in one plane with another colour (0 when all is well).
local function settle(boxes: { Box }): number
	local left = 0
	for index = 1, PASSES do
		left = pass(boxes, GAP + (index - 1) * 0.05)
		if left == 0 then
			break
		end
	end
	return left
end

return settle
