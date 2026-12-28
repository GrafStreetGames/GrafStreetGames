--!strict
-- Cuts the tower's blades of the baked city into bands and shards (boxes only), as Lune instances.
local Config = require("../../src/shared/Config/TowerCollapse")
local roblox = require("@lune/roblox") :: any

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local Tower = {}

-- World size of a box, for parts turned only by right angles.
local function extent(part: any): any
	local r, s = part.CFrame, part.Size
	local x, y, z = r.XVector, r.YVector, r.ZVector
	return Vector3.new(
		math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
		math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
		math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z
	)
end

local function square(part: any): boolean
	for _, v in { part.CFrame.XVector, part.CFrame.YVector, part.CFrame.ZVector } do
		if math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 0.999 then
			return false
		end
	end
	return part.ClassName == "Part" and part.Shape == roblox.Enum.PartType.Block
end

local AXES = { "X", "Y", "Z" }

-- Splits a part at the plane `axis = at`, unless it is turned or one side would be thinner than `least`.
local function split(part: any, axis: string, at: number, least: number): { any }
	if not square(part) then
		return { part }
	end
	local size, mid = extent(part), part.CFrame.Position
	local low, high = mid[axis] - size[axis] / 2, mid[axis] + size[axis] / 2
	if at - low < least or high - at < least then
		return { part }
	end
	local out = {}
	for _, span in { { low, at }, { at, high } } do
		local piece = part:Clone()
		local length = span[2] - span[1]
		local along = (span[1] + span[2]) / 2
		-- which of the part's own axes lies along the world axis
		local own = piece.Size
		local sizes = { own.X, own.Y, own.Z }
		for i, v in { part.CFrame.XVector, part.CFrame.YVector, part.CFrame.ZVector } do
			if math.abs(v[axis]) > 0.999 then
				sizes[i] = length
			end
		end
		piece.Size = Vector3.new(sizes[1], sizes[2], sizes[3])
		local moved = { mid.X, mid.Y, mid.Z }
		moved[table.find(AXES, axis) :: number] = along
		piece.CFrame = part.CFrame.Rotation + Vector3.new(moved[1], moved[2], moved[3])
		piece.Parent = part.Parent
		table.insert(out, piece)
	end
	part:Destroy()
	return out
end

local function cut(parts: { any }, axis: string, at: number, least: number): { any }
	local out = {}
	for _, part in parts do
		for _, piece in split(part, axis, at, least) do
			table.insert(out, piece)
		end
	end
	return out
end

local function group(name: string, parts: { any }, parent: any): any
	local model = Instance.new("Model")
	model.Name = name
	for _, part in parts do
		part.Parent = model
	end
	model.Parent = parent
	return model
end

-- Takes the tower out of `city` into a new model and returns it.
function Tower.build(city: any): (any, { [string]: number })
	local f = Config.footprint
	local taken = {}
	for _, part in city:FindFirstChild("Towers"):GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local at = part.CFrame.Position
		if at.X < f.x0 or at.X > f.x1 or at.Z < f.z0 or at.Z > f.z1 then
			continue
		end
		if at.Y + extent(part).Y / 2 > Config.stumpTop + 0.3 then
			table.insert(taken, part)
		end
	end
	assert(#taken > 1000, `only {#taken} parts found for the tower: has the bake changed?`)

	local tower = Instance.new("Model")
	tower.Name = "TowerTessum"
	local all = cut(cut(taken, "Y", Config.stumpTop, 0.2), "Y", Config.bandFoot, 0.2)
	local crushed, west, east = {}, {}, {}
	for _, part in all do
		local at = part.CFrame.Position
		if at.Y < Config.stumpTop then
			continue
		elseif at.Y < Config.bandFoot then
			table.insert(crushed, part)
		elseif at.X < Config.westEdge then
			table.insert(west, part)
		else
			table.insert(east, part)
		end
	end
	group("Crush", crushed, tower)

	local state = Config.seed
	local function jitter(): number
		state = (state * 48271) % 2147483647
		return (state / 2147483647 - 0.5) * 2 * Config.cellJitter
	end

	local counts = { shards = 0, parts = 0, crushed = #crushed, bits = 0 }
	for _, side in { "W", "E" } do
		local plan = if side == "W" then Config.west else Config.east
		local parts = if side == "W" then west else east
		for i = 1, #plan - 1 do
			parts = cut(parts, "Y", plan[i].high, 0.2)
		end
		local blade = if side == "W" then Config.blades.west else Config.blades.east
		local buckets, tops = {}, {}
		for index, band in plan do
			buckets[index], tops[index] = {}, band.low
			for _, part in parts do
				local y = part.CFrame.Position.Y
				if y >= band.low and y < band.high then
					table.insert(buckets[index], part)
					tops[index] = math.max(tops[index], y + extent(part).Y / 2)
				end
			end
		end
		for index, band in plan do
			local mine, top = buckets[index], tops[index]
			local high = math.min(band.high, top)
			local spans =
				{ { blade.x0, blade.x1 }, { band.low, high }, { Config.middleZ - 42, Config.middleZ + 42 } }
			local planes: { { number } } = {}
			for a, span in spans do
				planes[a] = {}
				for i = 1, Config.cells[a] - 1 do
					local at = span[1] + (span[2] - span[1]) * i / Config.cells[a] + jitter()
					table.insert(planes[a], at)
					mine = cut(mine, AXES[a], at, 3)
				end
			end
			local cells: { [number]: { any } } = {}
			for _, part in mine do
				local at = part.CFrame.Position
				local key, step = 0, 1
				for a, axis in AXES do
					local n = 0
					for _, plane in planes[a] do
						if at[axis] > plane then
							n += 1
						end
					end
					key += n * step
					step *= Config.cells[a]
				end
				cells[key] = cells[key] or {}
				table.insert(cells[key], part)
			end
			local bandModel = Instance.new("Model")
			bandModel.Name = side .. index
			bandModel:SetAttribute(
				"Middle",
				Vector3.new((blade.x0 + blade.x1) / 2, (band.low + high) / 2, Config.middleZ)
			)
			bandModel:SetAttribute("Half", Vector3.new((blade.x1 - blade.x0) / 2, (high - band.low) / 2, 42))
			bandModel.Parent = tower
			for key = 0, Config.cells[1] * Config.cells[2] * Config.cells[3] - 1 do
				local list = cells[key]
				if not list then
					continue
				end
				local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
				for _, part in list do
					local at, size = part.CFrame.Position, extent(part)
					counts.parts += 1
					if size.X * size.Y * size.Z < Config.solidVolume then
						counts.bits += 1
						part:SetAttribute("Bit", true)
						continue
					end
					for a, axis in AXES do
						lo[a] = math.min(lo[a], at[axis] - size[axis] / 2)
						hi[a] = math.max(hi[a], at[axis] + size[axis] / 2)
					end
				end
				local shard = group(string.format("%s%d_%02d", side, index, key), list, bandModel)
				if lo[1] < hi[1] then
					shard:SetAttribute(
						"At",
						Vector3.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2)
					)
					shard:SetAttribute("Size", Vector3.new(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]))
					counts.shards += 1
				end
			end
		end
	end

	-- A torn crown of fins left standing on the stump, unseen until the blades are gone.
	local stump = Instance.new("Model")
	stump.Name = "Stump"
	local heights = { 34, 17, 48, 22, 11, 40, 28, 15, 44, 20 }
	for i = 1, #heights do
		for _, x in { 128, 208 } do
			local fin = Instance.new("Part")
			fin.Name = "torn fin"
			fin.Anchored = true
			fin.Material = roblox.Enum.Material.Slate
			fin.Color = roblox.Color3.fromRGB(40, 42, 50)
			local tall = heights[(i + (if x > 160 then 3 else 0)) % #heights + 1]
			fin.Size = Vector3.new(4, tall, 3 + (i % 3) * 2)
			fin.CFrame = CFrame.new(x, Config.stumpTop + tall / 2, -214 + i * 8.6)
				* CFrame.Angles(math.rad((i % 3 - 1) * 4), 0, math.rad((i % 4 - 1.5) * 3))
			fin.Transparency = 1
			fin.CanCollide = false
			fin.CanQuery = false
			fin.Parent = stump
		end
	end
	stump.Parent = tower

	-- The lobby uprights that decide it.
	local uprights = 0
	for _, part in city:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "lobby pier" or part.Name == "column") then
			local at = part.CFrame.Position
			local side = if math.abs(at.X - 145.5) < 1.5
				then "W"
				elseif math.abs(at.X - 190.5) < 1.5 then "E"
				else nil
			if side and at.Y < 40 and at.Z < -130 and at.Z > -205 then
				part:SetAttribute("TowerUpright", side)
				uprights += 1
			end
		end
	end
	assert(uprights == 8, `expected 8 uprights, found {uprights}`)
	tower.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
	tower.Parent = city
	return tower, counts
end

return Tower
