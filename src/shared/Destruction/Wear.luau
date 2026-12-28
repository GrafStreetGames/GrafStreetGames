--!strict
-- The damage bullets have done to each spot that has not broken yet. Pure, for the Lune tests.
export type Spot = { x: number, y: number, z: number, points: number, at: number, forget: number }
export type Wear = { spots: { Spot } }

local Wear = {}

function Wear.new(): Wear
	return { spots = {} }
end

-- Adds `points` at a place. Returns true when the spot is full, which also empties it.
function Wear.add(
	wear: Wear,
	x: number,
	y: number,
	z: number,
	points: number,
	needed: number,
	now: number,
	reach: number,
	forget: number
): boolean
	local found: number? = nil
	for i = #wear.spots, 1, -1 do
		local s = wear.spots[i]
		if now - s.at > s.forget then
			table.remove(wear.spots, i)
			if found then
				found -= 1
			end
		elseif (s.x - x) ^ 2 + (s.y - y) ^ 2 + (s.z - z) ^ 2 <= reach * reach then
			found = i
		end
	end
	if not found then
		table.insert(wear.spots, { x = x, y = y, z = z, points = 0, at = now, forget = forget })
		found = #wear.spots
	end
	local spot = wear.spots[found :: number]
	spot.points += points
	spot.at = now
	if spot.points >= needed then
		table.remove(wear.spots, found)
		return true
	end
	return false
end

return Wear
