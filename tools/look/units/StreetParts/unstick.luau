--!strict
-- Two faces on one plane flicker. Where two boxes of different colour share one, the smaller face steps out a little.
local Types = require("../../types")

local STEP = 0.15 -- how far the smaller piece comes forward
local NEAR = 0.02 -- closer than this counts as the same plane
local SHARED = 0.05 -- overlaps narrower than this cannot be seen
local PASSES = 4
local BUCKET = 24

type Spot = { box: Types.Box, plane: number, a1: number, a2: number, b1: number, b2: number }

local AXES = {
	{ at = "x", size = "sx", a = "y", sa = "sy", b = "z", sb = "sz" },
	{ at = "y", size = "sy", a = "x", sa = "sx", b = "z", sb = "sz" },
	{ at = "z", size = "sz", a = "x", sa = "sx", b = "y", sb = "sy" },
}

local function sameColour(one: Types.Box, two: Types.Box): boolean
	return one.glow == two.glow
		and one.colour[1] == two.colour[1]
		and one.colour[2] == two.colour[2]
		and one.colour[3] == two.colour[3]
end

local function pass(boxes: { Types.Box }): number
	local moved = 0
	for _, axis in AXES do
		for _, far in { true, false } do
			local buckets: { [string]: { Spot } } = {}
			for _, item in boxes do
				local box = item :: any
				local plane = box[axis.at] + (if far then box[axis.size] else 0)
				-- Undersides, floor slabs and pieces lying flat on the floor stay where they are.
				local floor = item.group == "Paving" or item.group == "Sidewalk"
				-- Tilted bars have no face in any of these planes, and what cannot be seen cannot flicker.
				if item.options.turn or item.options.transparency == 1 then
					continue
				end
				if floor or (axis.at == "y" and (not far or plane < 0.3)) then
					continue
				end
				local spot: Spot = {
					box = item,
					plane = plane,
					a1 = box[axis.a],
					a2 = box[axis.a] + box[axis.sa],
					b1 = box[axis.b],
					b2 = box[axis.b] + box[axis.sb],
				}
				local hit = false
				local key = math.round(plane / 0.05)
				for bucketA = spot.a1 // BUCKET, spot.a2 // BUCKET do
					for bucketB = spot.b1 // BUCKET, spot.b2 // BUCKET do
						for near = key - 1, key + 1 do
							for _, other in buckets[`{near},{bucketA},{bucketB}`] or {} do
								if
									not hit
									and other.box ~= item
									and math.abs(other.plane - plane) < NEAR
									and math.min(other.a2, spot.a2) - math.max(other.a1, spot.a1) > SHARED
									and math.min(other.b2, spot.b2) - math.max(other.b1, spot.b1) > SHARED
									and not sameColour(item, other.box)
								then
									local mine = (spot.a2 - spot.a1) * (spot.b2 - spot.b1)
									local its = (other.a2 - other.a1) * (other.b2 - other.b1)
									local small = (if mine <= its then item else other.box) :: any
									small[axis.size] += STEP
									if not far then
										small[axis.at] -= STEP
									end
									moved += 1
									if small == item then
										hit = true
									else
										other.plane += if far then STEP else -STEP
									end
								end
							end
						end
						if not hit then
							local name = `{key},{bucketA},{bucketB}`
							local list = buckets[name] or {}
							table.insert(list, spot)
							buckets[name] = list
						end
					end
				end
			end
		end
	end
	return moved
end

return function(boxes: { Types.Box })
	for _ = 1, PASSES do
		if pass(boxes) == 0 then
			return
		end
	end
end
