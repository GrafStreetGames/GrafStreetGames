--!strict
-- Box minus hole, as merged boxes. Pure: plain numbers, no engine calls.
-- A box is its LOW corner plus size, in a structure's local studs.

export type Box = { x: number, y: number, z: number, sx: number, sy: number, sz: number }
export type Bounds = { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
-- Judges one cell by its centre: 0 keep, 1 remove, 2 keep as broken rim.
export type Classify = (x: number, y: number, z: number) -> number

local VoxelCut = {}

local function make(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): Box
	return { x = x0, y = y0, z = z0, sx = x1 - x0, sy = y1 - y0, sz = z1 - z0 }
end

function VoxelCut.volume(boxes: { Box }): number
	local total = 0
	for _, b in boxes do
		total += b.sx * b.sy * b.sz
	end
	return total
end

function VoxelCut.intersects(b: Box, r: Bounds): boolean
	return b.x < r.x1
		and b.x + b.sx > r.x0
		and b.y < r.y1
		and b.y + b.sy > r.y0
		and b.z < r.z1
		and b.z + b.sz > r.z0
end

-- Joins boxes that share a whole face.
function VoxelCut.merge(boxes: { Box }): { Box }
	local list = table.clone(boxes)
	local changed = true
	while changed do
		changed = false
		local i = 1
		while i <= #list do
			local j = i + 1
			while j <= #list do
				local a, b = list[i], list[j]
				local sameX, sameY, sameZ =
					a.x == b.x and a.sx == b.sx, a.y == b.y and a.sy == b.sy, a.z == b.z and a.sz == b.sz
				local joined: Box? = nil
				if sameY and sameZ and (a.x + a.sx == b.x or b.x + b.sx == a.x) then
					joined =
						{ x = math.min(a.x, b.x), y = a.y, z = a.z, sx = a.sx + b.sx, sy = a.sy, sz = a.sz }
				elseif sameX and sameZ and (a.y + a.sy == b.y or b.y + b.sy == a.y) then
					joined =
						{ x = a.x, y = math.min(a.y, b.y), z = a.z, sx = a.sx, sy = a.sy + b.sy, sz = a.sz }
				elseif sameX and sameY and (a.z + a.sz == b.z or b.z + b.sz == a.z) then
					joined =
						{ x = a.x, y = a.y, z = math.min(a.z, b.z), sx = a.sx, sy = a.sy, sz = a.sz + b.sz }
				end
				if joined then
					list[i] = joined
					table.remove(list, j)
					changed = true
				else
					j += 1
				end
			end
			i += 1
		end
	end
	return list
end

-- Cell edges from `low` to `high`, stepping by `unit` from `origin`, covering [from, to].
local function edges(origin: number, size: number, from: number, to: number, unit: number): { number }
	local first = math.max(math.floor((from - origin) / unit), 0) * unit
	local last = math.min(math.ceil((to - origin) / unit) * unit, size)
	local list = {}
	local at = first
	while at < last do
		table.insert(list, origin + at)
		at += unit
	end
	table.insert(list, origin + last)
	return list
end

-- Boxes covering the cells of one `kind`. Cells run along x, then z, then y.
function VoxelCut.greedy(
	cells: { number },
	xs: { number },
	ys: { number },
	zs: { number },
	kind: number
): { Box }
	local nx, ny, nz = #xs - 1, #ys - 1, #zs - 1
	local used: { boolean } = {}
	local out: { Box } = {}
	local function free(ix: number, iy: number, iz: number): boolean
		local i = (iy * nz + iz) * nx + ix + 1
		return cells[i] == kind and not used[i]
	end
	for iy = 0, ny - 1 do
		for iz = 0, nz - 1 do
			for ix = 0, nx - 1 do
				if not free(ix, iy, iz) then
					continue
				end
				local x1, z1, y1 = ix, iz, iy
				while x1 + 1 < nx and free(x1 + 1, iy, iz) do
					x1 += 1
				end
				local grow = true
				while grow and z1 + 1 < nz do
					for cx = ix, x1 do
						grow = grow and free(cx, iy, z1 + 1)
					end
					if grow then
						z1 += 1
					end
				end
				grow = true
				while grow and y1 + 1 < ny do
					for cz = iz, z1 do
						for cx = ix, x1 do
							grow = grow and free(cx, y1 + 1, cz)
						end
					end
					if grow then
						y1 += 1
					end
				end
				for cy = iy, y1 do
					for cz = iz, z1 do
						for cx = ix, x1 do
							used[(cy * nz + cz) * nx + cx + 1] = true
						end
					end
				end
				table.insert(
					out,
					make(xs[ix + 1], ys[iy + 1], zs[iz + 1], xs[x1 + 2], ys[y1 + 2], zs[z1 + 2])
				)
			end
		end
	end
	return out
end

-- Returns the untouched remainder, the rim boxes and the removed volume. A box that loses nothing comes back
-- unchanged and whole. Only cells inside `bounds` are judged.
function VoxelCut.cut(box: Box, bounds: Bounds, classify: Classify, unit: number): ({ Box }, { Box }, number)
	if not VoxelCut.intersects(box, bounds) then
		return { box }, {}, 0
	end
	local xs = edges(box.x, box.sx, bounds.x0, bounds.x1, unit)
	local ys = edges(box.y, box.sy, bounds.y0, bounds.y1, unit)
	local zs = edges(box.z, box.sz, bounds.z0, bounds.z1, unit)
	local cells: { number } = {}
	local removed = 0
	for iy = 1, #ys - 1 do
		for iz = 1, #zs - 1 do
			for ix = 1, #xs - 1 do
				local kind =
					classify((xs[ix] + xs[ix + 1]) / 2, (ys[iy] + ys[iy + 1]) / 2, (zs[iz] + zs[iz + 1]) / 2)
				table.insert(cells, kind)
				if kind == 1 then
					removed += (xs[ix + 1] - xs[ix]) * (ys[iy + 1] - ys[iy]) * (zs[iz + 1] - zs[iz])
				end
			end
		end
	end
	if removed == 0 then
		return { box }, {}, 0
	end

	local bx1, by1, bz1 = box.x + box.sx, box.y + box.sy, box.z + box.sz
	local x0, x1, y0, y1, z0, z1 = xs[1], xs[#xs], ys[1], ys[#ys], zs[1], zs[#zs]
	local kept: { Box } = {}
	local function shell(ax: number, ay: number, az: number, cx: number, cy: number, cz: number)
		if cx > ax and cy > ay and cz > az then
			table.insert(kept, make(ax, ay, az, cx, cy, cz))
		end
	end
	shell(box.x, box.y, box.z, bx1, y0, bz1)
	shell(box.x, y1, box.z, bx1, by1, bz1)
	shell(box.x, y0, box.z, bx1, y1, z0)
	shell(box.x, y0, z1, bx1, y1, bz1)
	shell(box.x, y0, z0, x0, y1, z1)
	shell(x1, y0, z0, bx1, y1, z1)
	for _, b in VoxelCut.greedy(cells, xs, ys, zs, 0) do
		table.insert(kept, b)
	end
	return VoxelCut.merge(kept), VoxelCut.greedy(cells, xs, ys, zs, 2), removed
end

-- Do two boxes share some face area (or overlap)? Touching along an edge or a corner does not count.
function VoxelCut.touching(a: Box, b: Box): boolean
	local x = math.min(a.x + a.sx, b.x + b.sx) - math.max(a.x, b.x)
	local y = math.min(a.y + a.sy, b.y + b.sy) - math.max(a.y, b.y)
	local z = math.min(a.z + a.sz, b.z + b.sz) - math.max(a.z, b.z)
	if x < 0 or y < 0 or z < 0 then
		return false
	end
	return (if x == 0 then 1 else 0) + (if y == 0 then 1 else 0) + (if z == 0 then 1 else 0) <= 1
end

-- Voxels cut off from the rest of their piece. Returns groups of indices into `boxes` that should fall.
-- Only groups holding a `candidates` box (one the cut just made) are judged. A group stays when it reaches the
-- piece's intact bottom `baseY`, or touches a box of another piece (`others`).
function VoxelCut.loose(
	boxes: { Box },
	candidates: { [number]: boolean },
	baseY: number,
	others: { Box }
): { { number } }
	local seen: { [number]: boolean } = {}
	local out: { { number } } = {}
	for start = 1, #boxes do
		if seen[start] or not candidates[start] then
			continue
		end
		seen[start] = true
		local group = { start }
		local anchored = false
		local head = 1
		while head <= #group do
			local box = boxes[group[head]]
			head += 1
			if box.y <= baseY then
				anchored = true
			end
			for i, other in boxes do
				if not seen[i] and VoxelCut.touching(box, other) then
					seen[i] = true
					table.insert(group, i)
				end
			end
		end
		if not anchored then
			for _, index in group do
				for _, other in others do
					if VoxelCut.touching(boxes[index], other) then
						anchored = true
						break
					end
				end
				if anchored then
					break
				end
			end
		end
		if not anchored then
			table.insert(out, group)
		end
	end
	return out
end

return VoxelCut
