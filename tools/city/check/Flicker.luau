--!strict
-- Two visible faces in one plane flicker. Only parts along the axes; turned ones are not checked.
local Space = require("./Space")

type Box = { a: { number }, b: { number }, part: Space.Part }
export type Result = { name: string, ok: boolean, detail: string }

local CELL = 24
local NEAR = 0.02
local LEAST = 0.05 -- shared width that counts

return function(parts: { Space.Part }, pair: ((Space.Part, Space.Part, number, number) -> ())?): { Result }
	local boxes: { Box } = {}
	local grid: { [string]: { Box } } = {}
	local faces: { [string]: { Box } } = {}
	for _, part in parts do
		local right, up = part.cf.RightVector, part.cf.UpVector
		if part.wedge or part.item.Transparency >= 0.9 or math.abs(up.Y) < 0.9999 then
			continue
		end
		if math.abs(right.X) < 0.9999 and math.abs(right.Z) < 0.9999 then
			continue
		end
		local rx, ry, rz = Space.reach(part)
		local p = part.cf.Position
		local box =
			{ a = { p.X - rx, p.Y - ry, p.Z - rz }, b = { p.X + rx, p.Y + ry, p.Z + rz }, part = part }
		table.insert(boxes, box)
		for i = math.floor(box.a[1] / CELL), math.floor(box.b[1] / CELL) do
			for j = math.floor(box.a[3] / CELL), math.floor(box.b[3] / CELL) do
				local key = `{i} {j}`
				grid[key] = grid[key] or {}
				table.insert(grid[key], box)
				-- Faces are compared within a cell, so a pair can only be found where both reach.
				for axis = 1, 3 do
					for side, value in { box.a[axis], box.b[axis] } do
						local face = `{axis} {side} {math.floor(value / NEAR + 0.5)} {key}`
						faces[face] = faces[face] or {}
						table.insert(faces[face], box)
					end
				end
			end
		end
	end

	local found: { [string]: string } = {}
	local count = 0
	local done: { [Box]: { [Box]: boolean } } = {}
	for name, list in faces do
		if #list < 2 then
			continue
		end
		local words = string.split(name, " ")
		local axis, side = tonumber(words[1]) :: number, tonumber(words[2]) :: number
		local u, w = axis % 3 + 1, (axis + 1) % 3 + 1
		for i, p in list do
			for j = i + 1, #list do
				local q = list[j]
				local one, two = p.part.item, q.part.item
				if one.Color == two.Color and one.Material == two.Material then
					continue
				end
				local u0, u1 = math.max(p.a[u], q.a[u]), math.min(p.b[u], q.b[u])
				local w0, w1 = math.max(p.a[w], q.a[w]), math.min(p.b[w], q.b[w])
				if u1 - u0 <= LEAST or w1 - w0 <= LEAST or (done[p] and done[p][q]) then
					continue
				end
				-- Hidden if another box covers the place from outside.
				local value = if side == 1 then p.a[axis] - 0.03 else p.b[axis] + 0.03
				local open = false
				for _, t in { { 0.5, 0.5 }, { 0.1, 0.1 }, { 0.9, 0.9 }, { 0.1, 0.9 }, { 0.9, 0.1 } } do
					local c = { 0, 0, 0 }
					c[axis], c[u], c[w] = value, u0 + (u1 - u0) * t[1], w0 + (w1 - w0) * t[2]
					local covered = false
					for _, box in grid[`{math.floor(c[1] / CELL)} {math.floor(c[3] / CELL)}`] or {} do
						if
							c[1] > box.a[1]
							and c[1] < box.b[1]
							and c[2] > box.a[2]
							and c[2] < box.b[2]
							and c[3] > box.a[3]
							and c[3] < box.b[3]
						then
							covered = true
							break
						end
					end
					if not covered then
						open = true
						break
					end
				end
				if open then
					done[p] = done[p] or {}
					done[p][q] = true
					count += 1
					if pair then
						pair(p.part, q.part, axis, side)
					end
					local key = `{p.part.name} / {q.part.name}`
					found[key] = found[key]
						or string.format(
							"%s, %s side at %.2f, near %.0f %.0f %.0f",
							key,
							({ "x", "y", "z" })[axis],
							if side == 1 then p.a[axis] else p.b[axis],
							(math.max(p.a[1], q.a[1]) + math.min(p.b[1], q.b[1])) / 2,
							(math.max(p.a[2], q.a[2]) + math.min(p.b[2], q.b[2])) / 2,
							(math.max(p.a[3], q.a[3]) + math.min(p.b[3], q.b[3])) / 2
						)
				end
			end
		end
	end
	local shown = {}
	for _, words in found do
		table.insert(shown, words)
	end
	return {
		{
			name = "faces in one plane",
			ok = count == 0,
			detail = if count == 0 then "none visible" else `{count}: {table.concat(shown, "; ")}`,
		},
	}
end
