--!strict
-- Where a sign that has lost its wall ends up: flat on its back on the ground in front of the wall, its top
-- towards the wall, beside the opening where there is room. Plain numbers in the structure's space, so it is
-- tested outside Roblox. `u` runs along the wall and `d` away from it, `d` being 0 on the wall's outer face.
local Config = require("../Config/Destruction")

export type Sign = {
	u: number, -- its middle along the wall
	y: number, -- its middle
	wide: number, -- along the wall
	high: number,
	thick: number,
}
export type World = {
	-- The height of the ground under a point, looking down from `from`.
	ground: (u: number, d: number, from: number) -> number?,
	-- Nothing solid stands in this box.
	clear: (u0: number, u1: number, y0: number, y1: number, d0: number, d1: number) -> boolean,
	-- The share of this stretch of the wall that still stands.
	wall: (u0: number, u1: number, y0: number, y1: number) -> number,
}
-- The middle of the lying sign.
export type Spot = { u: number, d: number, y: number }

local SignFall = {}

-- Part of a wall behind a sign: its face, and the depth of its middle.
export type Behind = { u0: number, u1: number, y0: number, y1: number, at: number }

-- Which way is out of the wall (1 or -1 in depth) and where the sign's back is. `d0` to `d1` is the sign's depth,
-- `fallback` the wall's depth where none of it is left behind the sign.
function SignFall.back(
	d0: number,
	d1: number,
	u0: number,
	u1: number,
	walls: { Behind },
	fallback: number
): (number, number)
	local middle = (d0 + d1) / 2
	local nearest, depth = 3, fallback
	for _, wall in walls do
		local apart = math.abs(wall.at - middle)
		if wall.u0 < u1 and wall.u1 > u0 and apart < nearest then
			nearest, depth = apart, wall.at
		end
	end
	local out = if middle >= depth then 1 else -1
	return out, if out > 0 then d0 else d1
end

-- The ground under all of a footprint: its middle and corners, on one level.
local function level(world: World, u: number, d: number, halfU: number, halfD: number, from: number): number?
	local heights: { number } = {}
	for _, at in { { 0, 0 }, { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local found = world.ground(u + at[1] * halfU, d + at[2] * halfD, from)
		if not found then
			return nil
		end
		table.insert(heights, found)
	end
	table.sort(heights)
	return if heights[5] - heights[1] <= Config.sign.uneven then heights[5] else nil
end

-- `base` is the foot of the building. Always a place to lie flat: where no level ground is found, in front of
-- where it hung, on whatever is under its middle.
function SignFall.spot(sign: Sign, base: number, world: World): Spot
	local rules = Config.sign
	local wide, high = sign.wide, sign.high
	local best: Spot?, most = nil, -1
	for _, gap in rules.gaps do
		for _, shift in rules.shifts do
			for _, side in if shift == 0 then { 1 } else { -1, 1 } do
				local u = sign.u + side * (if shift == 0 then 0 else shift + wide / 2)
				local d = gap + high / 2
				local ground = level(world, u, d, wide / 2 - 0.2, high / 2 - 0.2, sign.y)
				if not ground then
					continue
				end
				-- Best: down at the foot of the building, then not in anything, then with wall behind it.
				local score = if ground <= base + rules.upStep then 4 else 0
				if
					world.clear(
						u - wide / 2,
						u + wide / 2,
						ground + 0.2,
						ground + sign.thick + 0.2,
						d - high / 2,
						d + high / 2
					)
				then
					score += 2
				end
				score += world.wall(u - wide / 2, u + wide / 2, ground + 1, ground + rules.doorHeight)
				if score > most then
					best, most = { u = u, d = d, y = ground + sign.thick / 2 }, score
					if score >= 4 + 2 + rules.walled then
						return best
					end
				end
			end
		end
	end
	if best then
		return best
	end
	local d = rules.gaps[1] + high / 2
	local ground = world.ground(sign.u, d, sign.y) or base
	return { u = sign.u, d = d, y = ground + sign.thick / 2 }
end

return SignFall
