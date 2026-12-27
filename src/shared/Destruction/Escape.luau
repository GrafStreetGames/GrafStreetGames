--!strict
-- Whether somebody can get away on foot, over a grid of cells around them. Pure.
local Escape = {}

-- From the cell (fromX, fromZ) standing at height fromY to a neighbouring cell: the height stood at there, or nil
-- if it cannot be walked or jumped to.
export type Step = (fromX: number, fromZ: number, fromY: number, toX: number, toZ: number) -> number?

local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- True if some cell `range` cells away from the start can be reached. Gives up, as free, past `limit` cells.
function Escape.wayOut(startY: number, range: number, limit: number, step: Step): boolean
	local queue: { { number } } = { { 0, 0, startY } }
	local seen: { [string]: boolean } = { [`0,0,{math.floor(startY / 3)}`] = true }
	local head = 1
	while head <= #queue do
		if head > limit then
			return true
		end
		-- The farthest cell first: in the open the way out is then found in a few steps.
		local far = head
		for i = head + 1, #queue do
			if queue[i][1] ^ 2 + queue[i][2] ^ 2 > queue[far][1] ^ 2 + queue[far][2] ^ 2 then
				far = i
			end
		end
		queue[head], queue[far] = queue[far], queue[head]
		local at = queue[head]
		head += 1
		for _, side in SIDES do
			local x, z = at[1] + side[1], at[2] + side[2]
			local y = step(at[1], at[2], at[3], x, z)
			if not y then
				continue
			end
			if x * x + z * z >= range * range then
				return true
			end
			local key = `{x},{z},{math.floor(y / 3)}`
			if not seen[key] then
				seen[key] = true
				table.insert(queue, { x, z, y })
			end
		end
	end
	return false
end

return Escape
