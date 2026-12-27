--!strict
-- Moves new parts a hair where one of their faces lies in the plane of another part's face and the two overlap, which
-- would flicker (tools/city/check/Flicker). Only parts along the axes. Not a piece itself.
local roblox = require("@lune/roblox")

local CELL = 24
local NEAR = 0.025
local STEP = 0.031
local TRIES = 12

type Box = { a: { number }, b: { number }, item: any }

local function boxOf(item: any): Box?
	local cf, size = item.CFrame, item.Size
	local right, up = cf.RightVector, cf.UpVector
	if item.Transparency >= 0.9 or math.abs(up.Y) < 0.9999 then
		return nil
	end
	local turned = math.abs(right.Z) > 0.9999
	if not turned and math.abs(right.X) < 0.9999 then
		return nil
	end
	local half =
		{ (if turned then size.Z else size.X) / 2, size.Y / 2, (if turned then size.X else size.Z) / 2 }
	local p = cf.Position
	local at = { p.X, p.Y, p.Z }
	return {
		a = { at[1] - half[1], at[2] - half[2], at[3] - half[3] },
		b = { at[1] + half[1], at[2] + half[2], at[3] + half[3] },
		item = item,
	}
end

local Settle = {}

function Settle.apart(root: any, before: { [any]: boolean })
	local grid: { [string]: { Box } } = {}
	local function cells(box: Box, each: (string) -> ())
		for i = math.floor(box.a[1] / CELL), math.floor(box.b[1] / CELL) do
			for j = math.floor(box.a[3] / CELL), math.floor(box.b[3] / CELL) do
				each(`{i} {j}`)
			end
		end
	end
	local function keep(box: Box)
		cells(box, function(key)
			grid[key] = grid[key] or {}
			table.insert(grid[key], box)
		end)
	end
	-- The axis on which this box shares a face plane with a kept one.
	local function clash(box: Box): number?
		local found: number? = nil
		cells(box, function(key)
			for _, q in grid[key] or {} do
				if found then
					return
				end
				if q.item.Color == box.item.Color and q.item.Material == box.item.Material then
					continue
				end
				for axis = 1, 3 do
					local u, w = axis % 3 + 1, (axis + 1) % 3 + 1
					if
						math.min(box.b[u], q.b[u]) - math.max(box.a[u], q.a[u]) > 0.05
						and math.min(box.b[w], q.b[w]) - math.max(box.a[w], q.a[w]) > 0.05
						and (
							math.abs(box.a[axis] - q.a[axis]) < NEAR
							or math.abs(box.b[axis] - q.b[axis]) < NEAR
						)
					then
						found = axis
						break
					end
				end
			end
		end)
		return found
	end

	local new: { any } = {}
	for _, item in root:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		if before[item] then
			local box = boxOf(item)
			if box then
				keep(box)
			end
		else
			table.insert(new, item)
		end
	end
	for _, item in new do
		for _ = 1, TRIES do
			local box = boxOf(item)
			if not box then
				break
			end
			local axis = clash(box)
			if not axis then
				break
			end
			local by = { 0, 0, 0 }
			by[axis] = STEP
			item.CFrame = item.CFrame + (roblox :: any).Vector3.new(by[1], by[2], by[3])
		end
		local box = boxOf(item)
		if box then
			keep(box)
		end
	end
end

return Settle
