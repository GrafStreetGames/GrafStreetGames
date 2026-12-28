--!strict
-- Finds what hangs in the air: boxes with no chain of touching boxes down to something that stands. Pure, on
-- upright boxes round each part, so the Lune test and a check in Studio use the same rule.
local TowerSupport = {}

export type Box = { lo: { number }, hi: { number } }

local CELL = 8

-- The upright box round a part, given its pose and size.
function TowerSupport.box(cframe: any, size: any): Box
	local r, u, l, p = cframe.RightVector, cframe.UpVector, cframe.LookVector, cframe.Position
	local lo, hi = {}, {}
	for i, axis in { "X", "Y", "Z" } do
		local half = (
			math.abs((r :: any)[axis]) * size.X
			+ math.abs((u :: any)[axis]) * size.Y
			+ math.abs((l :: any)[axis]) * size.Z
		) / 2
		lo[i], hi[i] = (p :: any)[axis] - half, (p :: any)[axis] + half
	end
	return { lo = lo, hi = hi }
end

local function cells(box: Box, slack: number, visit: (string) -> ())
	for x = math.floor((box.lo[1] - slack) / CELL), math.floor((box.hi[1] + slack) / CELL) do
		for y = math.floor((box.lo[2] - slack) / CELL), math.floor((box.hi[2] + slack) / CELL) do
			for z = math.floor((box.lo[3] - slack) / CELL), math.floor((box.hi[3] + slack) / CELL) do
				visit(`{x},{y},{z}`)
			end
		end
	end
end

local function touch(a: Box, b: Box, slack: number): boolean
	for i = 1, 3 do
		if a.lo[i] > b.hi[i] + slack or b.lo[i] > a.hi[i] + slack then
			return false
		end
	end
	return true
end

-- Indices of the `pieces` that nothing holds: `standing` is what stays put by itself, and a piece is held when it
-- touches that, or a held piece, within `slack` studs.
function TowerSupport.loose(pieces: { Box }, standing: { Box }, slack: number): { number }
	local grid: { [string]: { number } } = {}
	for i, box in pieces do
		cells(box, 0, function(key)
			grid[key] = grid[key] or {}
			table.insert(grid[key], i)
		end)
	end
	local held: { [number]: boolean } = {}
	local queue: { Box } = table.clone(standing)
	local head = 1
	while head <= #queue do
		local from = queue[head]
		head += 1
		cells(from, slack, function(key)
			for _, i in grid[key] or {} do
				if not held[i] and touch(from, pieces[i], slack) then
					held[i] = true
					table.insert(queue, pieces[i])
				end
			end
		end)
	end
	local out = {}
	for i = 1, #pieces do
		if not held[i] then
			table.insert(out, i)
		end
	end
	return out
end

return TowerSupport
