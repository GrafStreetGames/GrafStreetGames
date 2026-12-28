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

-- Looks of what the break opens: broken slabs, columns and the colours of the rooms behind the glass.
local SLAB = roblox.Color3.fromRGB(128, 122, 114)
local COLUMN = roblox.Color3.fromRGB(96, 92, 90)
local ROOMS = {
	roblox.Color3.fromRGB(150, 122, 92),
	roblox.Color3.fromRGB(84, 112, 112),
	roblox.Color3.fromRGB(140, 86, 66),
}
-- Thin detail that is too much to carry down: only every nth of it stays on a shard.
local THIN = {
	fin = 3,
	["amber band"] = 3,
	["floor band"] = 2,
	["bridge post"] = 99,
	["weight cable"] = 99,
	["guide rail"] = 99,
	["bridge rail"] = 99,
	["rail tie"] = 99,
	["cabin bar"] = 99,
	["plant slot"] = 99,
}

local function box(name: string, size: any, at: any, color: any, material: any, parent: any): any
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

-- Turns the solid blocks of a blade into what they stand for: a pane on every open side and, behind it, a floor
-- slab, a column and a room wall. From outside it looks the same; broken, it is a building.
local function hollow(parts: { any }): { any }
	local solid, out = {}, {}
	for _, part in parts do
		if (part.Name == "core" or part.Name == "plinth") and square(part) then
			table.insert(solid, { part = part, at = part.CFrame.Position, size = extent(part) })
		else
			table.insert(out, part)
		end
	end
	local function covered(mine: any, point: any): boolean
		for _, other in solid do
			local d = point - other.at
			if
				other ~= mine
				and math.abs(d.X) < other.size.X / 2
				and math.abs(d.Y) < other.size.Y / 2
				and math.abs(d.Z) < other.size.Z / 2
			then
				return true
			end
		end
		return false
	end
	local material = roblox.Enum.Material
	for n, block in solid do
		local part, at, size, parent = block.part, block.at, block.size, block.part.Parent
		local thick = if part.Name == "plinth" then 1.6 else 0.6
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local reach = Vector3.new(side[1] * size.X / 2, 0, side[2] * size.Z / 2)
			if covered(block, at + reach + Vector3.new(side[1], 0, side[2])) then
				continue
			end
			local pane = part:Clone()
			pane.Size = Vector3.new(
				if side[1] ~= 0 then thick else size.X,
				size.Y,
				if side[2] ~= 0 then thick else size.Z
			)
			pane.CFrame = CFrame.new(at + reach - Vector3.new(side[1], 0, side[2]) * (thick / 2))
			pane.Parent = parent
			table.insert(out, pane)
		end
		local foot = at.Y - size.Y / 2
		local plate = Vector3.new(size.X - 2.4, 1.6, size.Z - 2.4)
		table.insert(
			out,
			box("broken slab", plate, Vector3.new(at.X, foot + 0.8, at.Z), SLAB, material.Concrete, parent)
		)
		if n % 2 == 0 then
			local tall = 4 + (n * 3) % 5
			local where = Vector3.new(at.X + 3, foot + 1.6 + tall / 2, at.Z - 3)
			table.insert(
				out,
				box("column", Vector3.new(2.4, tall, 2.4), where, COLUMN, material.Concrete, parent)
			)
		end
		if n % 3 == 0 then
			local where = Vector3.new(at.X - 2, foot + 4.6, at.Z)
			local color = ROOMS[n % #ROOMS + 1]
			table.insert(
				out,
				box(
					"room wall",
					Vector3.new(0.8, 6, size.Z - 6),
					where,
					color,
					material.SmoothPlastic,
					parent
				)
			)
		end
		part:Destroy()
	end
	return out
end

-- Joins boxes of one look that share a whole face, so a shard moves as few parts as it can.
local function merge(list: { any }): { any }
	local found = true
	while found do
		found = false
		for i = #list, 1, -1 do
			local a = list[i]
			for j = i - 1, 1, -1 do
				local b = list[j]
				if
					a.Name ~= b.Name
					or a.Color ~= b.Color
					or a.Material ~= b.Material
					or a.Transparency ~= b.Transparency
					or a.Material == roblox.Enum.Material.Neon
					or not square(a)
					or not square(b)
				then
					continue
				end
				local sa, sb, pa, pb = extent(a), extent(b), a.CFrame.Position, b.CFrame.Position
				local along: string? = nil
				local same = 0
				for _, axis in AXES do
					if math.abs(sa[axis] - sb[axis]) < 0.05 and math.abs(pa[axis] - pb[axis]) < 0.05 then
						same += 1
					else
						along = axis
					end
				end
				if same ~= 2 or not along then
					continue
				end
				if math.abs(math.abs(pa[along] - pb[along]) - (sa[along] + sb[along]) / 2) > 0.1 then
					continue
				end
				local low = math.min(pa[along] - sa[along] / 2, pb[along] - sb[along] / 2)
				local high = math.max(pa[along] + sa[along] / 2, pb[along] + sb[along] / 2)
				local size, mid = { sa.X, sa.Y, sa.Z }, { pa.X, pa.Y, pa.Z }
				local k = table.find(AXES, along) :: number
				size[k], mid[k] = high - low, (high + low) / 2
				b.CFrame = CFrame.new(mid[1], mid[2], mid[3])
				b.Size = Vector3.new(size[1], size[2], size[3])
				a:Destroy()
				table.remove(list, i)
				found = true
				break
			end
		end
	end
	return list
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
		parts = hollow(parts)
		local z0, z1 = Config.middleZ - 42, Config.middleZ + 42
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
		local seen: { [string]: number } = {}
		for index, band in plan do
			local high = math.min(band.high, tops[index])
			local bandModel = Instance.new("Model")
			bandModel.Name = side .. index
			bandModel:SetAttribute(
				"Middle",
				Vector3.new((blade.x0 + blade.x1) / 2, (band.low + high) / 2, Config.middleZ)
			)
			bandModel:SetAttribute("Half", Vector3.new((blade.x1 - blade.x0) / 2, (high - band.low) / 2, 42))
			bandModel.Parent = tower
			-- the four faces become wall slabs, the middle floor slabs
			local faces: { { any } } = { {}, {}, {}, {}, {} }
			local loose: { any } = {}
			for _, part in buckets[index] do
				local at = part.CFrame.Position
				local from = { at.X - blade.x0, blade.x1 - at.X, at.Z - z0, z1 - at.Z }
				-- the bridges and the lift hang between the blades: they go to rubble, not onto a wall slab
				if at.X < blade.x0 - 2 or at.X > blade.x1 + 2 then
					counts.parts += 1
					counts.bits += 1
					part:SetAttribute("Bit", true)
					table.insert(loose, part)
					continue
				end
				local face, least = 5, 6.5
				if part.Name ~= "broken slab" and part.Name ~= "column" and part.Name ~= "room wall" then
					for f, d in from do
						if d < least then
							face, least = f, d
						end
					end
				end
				-- a thick wall is thinned to its outer half, with the room's colour on what was inside it
				if part.Name == "closed wall" and face < 5 and square(part) then
					local size = extent(part)
					local out = ({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } })[face]
					local across = if out[1] ~= 0 then size.X else size.Z
					local normal = Vector3.new(out[1], 0, out[2])
					local function slice(thick: number): any
						return Vector3.new(
							if out[1] ~= 0 then thick else size.X,
							size.Y,
							if out[2] ~= 0 then thick else size.Z
						)
					end
					part.Size = slice(1.8)
					part.CFrame = CFrame.new(at + normal * (across / 2 - 0.9))
					local lining = box(
						"room lining",
						slice(0.4),
						at + normal * (across / 2 - 2),
						ROOMS[(index + face) % #ROOMS + 1],
						roblox.Enum.Material.SmoothPlastic,
						part.Parent
					)
					table.insert(faces[face], lining)
				end
				table.insert(faces[face], part)
			end
			-- they hang on a shard of their own with nothing solid in it, hidden at the strike
			if #loose > 0 then
				group(string.format("%s%d_900", side, index), loose, bandModel)
			end
			for face, list in faces do
				local cells = if face == 5
					then Config.floorCells
					elseif face <= 2 then Config.wallCells
					else Config.endCells
				local spans = {
					{ band.low, high },
					if face <= 2 or face == 5 then { z0, z1 } else { blade.x0, blade.x1 },
				}
				local axes = { "Y", if face <= 2 or face == 5 then "Z" else "X" }
				local planes: { { number } } = { {}, {} }
				local counted = { cells[1], cells[2] }
				for a, span in spans do
					for i = 1, cells[a] - 1 do
						table.insert(planes[a], span[1] + (span[2] - span[1]) * i / cells[a] + jitter())
					end
				end
				if face == 5 then
					-- floors part storey by storey, so each shard is a thin slab and not a crate
					local levels = {}
					for _, part in list do
						if part.Name == "broken slab" then
							table.insert(levels, part.CFrame.Position.Y)
						end
					end
					table.sort(levels)
					planes[1] = {}
					local last: number? = nil
					for _, y in levels do
						if last and y - last > 8 then
							table.insert(planes[1], y - 3)
						end
						last = y
					end
					counted[1] = #planes[1] + 1
				end
				for a = 1, 2 do
					for _, at in planes[a] do
						list = cut(list, axes[a], at, 2)
					end
				end
				local grouped: { [number]: { any } } = {}
				for _, part in list do
					local at = part.CFrame.Position
					local key, step = 0, 1
					for a, axis in axes do
						local n = 0
						for _, plane in planes[a] do
							if at[axis] > plane then
								n += 1
							end
						end
						key += n * step
						step *= counted[a]
					end
					grouped[key] = grouped[key] or {}
					table.insert(grouped[key], part)
				end
				for key = 0, counted[1] * counted[2] - 1 do
					local mine = grouped[key]
					if not mine then
						continue
					end
					mine = merge(mine)
					local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
					local solidParts = 0
					for _, part in mine do
						local at, size = part.CFrame.Position, extent(part)
						counts.parts += 1
						local every = THIN[part.Name]
						local thinned = false
						if every then
							seen[part.Name] = (seen[part.Name] or 0) + 1
							thinned = every == 99 or seen[part.Name] % every ~= 0
						end
						if thinned or size.X * size.Y * size.Z < Config.solidVolume then
							counts.bits += 1
							part:SetAttribute("Bit", true)
							continue
						end
						solidParts += 1
						-- a sign or a thin proud piece must not make the solid box thick
						if
							part.Name == "fin"
							or part.Name == "column"
							or part.Name == "room wall"
							or part.Material == roblox.Enum.Material.Neon
						then
							continue
						end
						for a, axis in AXES do
							lo[a] = math.min(lo[a], at[axis] - size[axis] / 2)
							hi[a] = math.max(hi[a], at[axis] + size[axis] / 2)
						end
					end
					local shard = group(string.format("%s%d_%d%02d", side, index, face, key), mine, bandModel)
					if lo[1] < hi[1] then
						shard:SetAttribute(
							"At",
							Vector3.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2)
						)
						shard:SetAttribute("Size", Vector3.new(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]))
						counts.shards += 1
					else
						-- nothing solid: it all goes into the dust
						for _, part in mine do
							part:SetAttribute("Bit", true)
						end
					end
				end
			end
		end
	end

	-- A torn crown of fins left standing on the stump, unseen until the blades are gone.
	local stump = Instance.new("Model")
	stump.Name = "Stump"
	local heights = { 14, 7, 20, 9, 5, 16, 11, 6, 18, 8 }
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
