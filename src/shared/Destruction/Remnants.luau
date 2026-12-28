--!strict
-- What a blast leaves that is too thin or too low to read as a block: found on the face of a wall, as if seen from
-- the front. Pure: plain numbers in a structure's local studs, `u` along the wall and `y` up, on half studs.
local Remnants = {}

export type Rect = { u0: number, u1: number, y0: number, y1: number }

local CELL = 0.5
local FAR = 5 -- studs past the blast a sliver is followed

-- The parts of `walls` near `region` (where the blast struck) that hold no `least` by `least` square and belong
-- to a sliver reaching into it. `over` is what holds a wall from above, the floor edges: it counts as wall when
-- judging, and is never given back. At the sides there is nothing: a sliver left beside a post goes too.
function Remnants.find(walls: { Rect }, over: { Rect }, region: Rect, least: number): { Rect }
	local k = math.ceil(least / CELL)
	-- Far enough past the region that the squares and slivers at its rim are judged whole.
	local margin = least * 4
	local u0 = math.floor((region.u0 - margin) / CELL) * CELL
	local y0 = math.floor((region.y0 - margin) / CELL) * CELL
	local nu = math.ceil((region.u1 + margin - u0) / CELL)
	local ny = math.ceil((region.y1 + margin - y0) / CELL)

	local function paint(grid: { boolean }, rects: { Rect })
		for _, r in rects do
			local i0 = math.max(math.round((r.u0 - u0) / CELL), 0)
			local i1 = math.min(math.round((r.u1 - u0) / CELL), nu) - 1
			local j0 = math.max(math.round((r.y0 - y0) / CELL), 0)
			local j1 = math.min(math.round((r.y1 - y0) / CELL), ny) - 1
			for j = j0, j1 do
				for i = i0, i1 do
					grid[j * nu + i + 1] = true
				end
			end
		end
	end
	local wall: { boolean }, solid: { boolean } = {}, {}
	paint(wall, walls)
	paint(solid, walls)
	paint(solid, over)

	-- Cells inside some solid square of k by k. `run[i]`: how many cells upwards of this one are solid.
	local open: { boolean } = {}
	local run: { number } = {}
	for j = 0, ny - 1 do
		local across = 0
		for i = 0, nu - 1 do
			run[i] = if solid[j * nu + i + 1] then (run[i] or 0) + 1 else 0
			across = if run[i] >= k then across + 1 else 0
			if across >= k then
				for y = j - k + 1, j do
					for x = i - k + 1, i do
						open[y * nu + x + 1] = true
					end
				end
			end
		end
	end

	-- Connected slivers; those that reach into the region go.
	local gone: { boolean } = {}
	local seen: { boolean } = {}
	for start = 1, nu * ny do
		if seen[start] or not wall[start] or open[start] then
			continue
		end
		seen[start] = true
		local group, head, reached = { start }, 1, false
		while head <= #group do
			local index = group[head]
			head += 1
			local i, j = (index - 1) % nu, (index - 1) // nu
			local u, y = u0 + i * CELL, y0 + j * CELL
			-- A stud past the region: a sliver that begins where the hole ends is its too.
			if
				u < region.u1 + 1
				and u + CELL > region.u0 - 1
				and y < region.y1 + 1
				and y + CELL > region.y0 - 1
			then
				reached = true
			end
			for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local x, z = i + step[1], j + step[2]
				local to = z * nu + x + 1
				if x >= 0 and x < nu and z >= 0 and z < ny and not seen[to] and wall[to] and not open[to] then
					seen[to] = true
					table.insert(group, to)
				end
			end
		end
		if reached then
			for _, index in group do
				-- Not all the way along a window's frame: what runs on past `FAR` studs stands.
				local i, j = (index - 1) % nu, (index - 1) // nu
				local u, y = u0 + i * CELL, y0 + j * CELL
				if
					u >= region.u0 - FAR
					and u < region.u1 + FAR
					and y >= region.y0 - FAR
					and y < region.y1 + FAR
				then
					gone[index] = true
				end
			end
		end
	end

	-- As few rectangles as a simple sweep gives.
	local out: { Rect } = {}
	for j = 0, ny - 1 do
		for i = 0, nu - 1 do
			if not gone[j * nu + i + 1] then
				continue
			end
			local i1 = i
			while i1 + 1 < nu and gone[j * nu + i1 + 2] do
				i1 += 1
			end
			local j1 = j
			local more = true
			while more and j1 + 1 < ny do
				for x = i, i1 do
					more = more and gone[(j1 + 1) * nu + x + 1] == true
				end
				if more then
					j1 += 1
				end
			end
			for y = j, j1 do
				for x = i, i1 do
					gone[y * nu + x + 1] = nil :: any
				end
			end
			table.insert(out, {
				u0 = u0 + i * CELL,
				u1 = u0 + (i1 + 1) * CELL,
				y0 = y0 + j * CELL,
				y1 = y0 + (j1 + 1) * CELL,
			})
		end
	end
	return out
end

return Remnants
