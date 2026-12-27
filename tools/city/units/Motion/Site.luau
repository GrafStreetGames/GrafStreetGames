--!strict
-- What the rest of the city has already built, for the pieces of this unit that must fit into it: what stands where,
-- what one walks on, and where a wall is. Read once from the model; boxes are sorted into squares of 16 studs.
local Geometry = require("../../geometry")
local Kit = require("../../kit")

local CELL = 16

local Site = {}

function Site.new(k: Kit.Kit)
	local V = k.V
	-- Everything one can see or touch that does not move.
	local grid: { [number]: { [number]: { Geometry.Solid } } } = {}
	local all = {}
	for _, item in k.unit.Parent:GetDescendants() do
		if not item:IsA("BasePart") or (item.Transparency > 0.9 and not item.CanCollide) then
			continue
		end
		local above, moving = item.Parent, false
		while above and above ~= k.unit.Parent do
			moving = moving
				or above:HasTag("CityMotion")
				or above:HasTag("CityWalker")
				or above:HasTag("Shuttle")
			above = above.Parent
		end
		if moving then
			continue
		end
		local solid = Geometry.solid(item)
		table.insert(all, solid)
		for i = math.floor((solid.at.X - solid.reach.X) / CELL), math.floor((solid.at.X + solid.reach.X) / CELL) do
			local column = grid[i] or {}
			grid[i] = column
			for j = math.floor((solid.at.Z - solid.reach.Z) / CELL), math.floor((solid.at.Z + solid.reach.Z) / CELL) do
				column[j] = column[j] or {}
				table.insert(column[j], solid)
			end
		end
	end

	local site = {}

	-- The first box that overlaps an upright box from y0 to y1, `half` studs to each side.
	function site.hits(x: number, z: number, y0: number, y1: number, half: number): Geometry.Solid?
		local probe = Geometry.box(V.new(x, (y0 + y1) / 2, z), V.new(half * 2, y1 - y0, half * 2))
		for i = math.floor((x - half) / CELL), math.floor((x + half) / CELL) do
			local column = grid[i]
			for j = math.floor((z - half) / CELL), math.floor((z + half) / CELL) do
				local found = column and column[j] and Geometry.hits(column[j], probe)
				if found then
					return found
				end
			end
		end
		return nil
	end

	-- A person can stand here: something to stand on at y, and nothing from just above it to over the head.
	function site.standable(x: number, y: number, z: number): boolean
		return site.hits(x, z, y - 0.5, y - 0.05, 0.3) ~= nil
			and site.hits(x, z, y + 0.45, y + 5.6, 0.8) == nil
	end

	-- Distance along a level or upright direction to the first box, or nil.
	function site.ray(from: any, way: any, most: number): number?
		local best: number? = nil
		local seen = {}
		for step = 0, math.ceil(most / CELL * 2) do
			local at = from + way * math.min(most, step * CELL / 2)
			local column = grid[math.floor(at.X / CELL)]
			local list = column and column[math.floor(at.Z / CELL)]
			if not list or seen[list] then
				continue
			end
			seen[list] = true
			for _, solid in list do
				local d = solid.at - from
				local near, far = 0, most
				for i = 1, 3 do
					local along = d:Dot(solid.axes[i])
					local speed = way:Dot(solid.axes[i])
					if math.abs(speed) < 1e-6 then
						if math.abs(along) > solid.half[i] then
							far = -1
							break
						end
					else
						local a, b = (along - solid.half[i]) / speed, (along + solid.half[i]) / speed
						near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
					end
				end
				if near <= far and (not best or near < best) then
					best = near
				end
			end
		end
		return best
	end

	return site
end

export type Site = typeof(Site.new(nil :: any))

return Site
