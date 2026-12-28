--!strict
-- A rough sphere: the same seed gives the same ragged edge. Pure.
local Hole = {}

local function hash(seed: number, x: number, y: number, z: number): number
	local n = math.sin(seed * 4.581 + x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453
	return n - math.floor(n) -- 0 to 1
end

-- Returns a VoxelCut classifier and the bounds it needs. Jitter is per 2-stud cell, which keeps the part
-- count of a ragged edge low.
function Hole.make(
	x: number,
	y: number,
	z: number,
	radius: number,
	seed: number,
	roughness: number,
	rim: number,
	foot: number? -- a doorway's floor: from it up to the hit (4 studs at least) the hole has one width, so no jamb hangs
)
	local reach = radius * (1 + roughness) + rim
	local bounds = {
		x0 = x - reach,
		y0 = if foot then math.min(foot, y - reach) else y - reach,
		z0 = z - reach,
		x1 = x + reach,
		y1 = if foot then math.max(foot + 4, y + reach) else y + reach,
		z1 = z + reach,
	}
	local function classify(cx: number, at: number, cz: number): number
		local cy = if foot and at >= foot and at <= math.max(y, foot + 4) then y else at
		local jitter = hash(seed, math.floor(cx / 2), math.floor(cy / 2), math.floor(cz / 2)) * 2 - 1
		local limit = radius * (1 + roughness * jitter)
		local d = math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2 + (cz - z) ^ 2)
		return if d <= limit then 1 elseif d <= limit + rim then 2 else 0
	end
	return classify, bounds
end

Hole.hash = hash

return Hole
