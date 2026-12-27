--!strict
-- Joins equal voxels into as few boxes as a simple greedy pass finds: first along x, then z, then y.

export type Merged = { x: number, y: number, z: number, sx: number, sy: number, sz: number, key: string }

-- `at` returns the colour key of a cell, or nil for air. Results are in cells, from 0.
local function merge(sx: number, sy: number, sz: number, at: (number, number, number) -> string?): { Merged }
	local cells: { [number]: string } = {}
	for y = 0, sy - 1 do
		for z = 0, sz - 1 do
			for x = 0, sx - 1 do
				local key = at(x, y, z)
				if key then
					cells[x + sx * (z + sz * y)] = key
				end
			end
		end
	end

	local function same(x: number, y: number, z: number, w: number, d: number, key: string): boolean
		for dz = 0, d - 1 do
			for dx = 0, w - 1 do
				if cells[x + dx + sx * (z + dz + sz * y)] ~= key then
					return false
				end
			end
		end
		return true
	end

	local boxes: { Merged } = {}
	for y = 0, sy - 1 do
		for z = 0, sz - 1 do
			for x = 0, sx - 1 do
				local key = cells[x + sx * (z + sz * y)]
				if not key then
					continue
				end
				local w, d, h = 1, 1, 1
				while x + w < sx and same(x + w, y, z, 1, 1, key) do
					w += 1
				end
				while z + d < sz and same(x, y, z + d, w, 1, key) do
					d += 1
				end
				while y + h < sy and same(x, y + h, z, w, d, key) do
					h += 1
				end
				for dy = 0, h - 1 do
					for dz = 0, d - 1 do
						for dx = 0, w - 1 do
							cells[x + dx + sx * (z + dz + sz * (y + dy))] = nil :: any
						end
					end
				end
				table.insert(boxes, { x = x, y = y, z = z, sx = w, sy = h, sz = d, key = key })
			end
		end
	end
	return boxes
end

return merge
