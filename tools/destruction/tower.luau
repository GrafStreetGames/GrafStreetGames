--!strict
-- Cuts the tower's blades of the baked city into bands and shards (boxes only), as Lune instances.
local Config = require("../../src/shared/Config/TowerCollapse")
local TowerSupport = require("../../src/shared/Destruction/TowerSupport")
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
	fin = 2,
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

-- What a lift moves or lights up stays with its lift, which vanishes at the drop; its shaft, gallery and roof
-- are part of the building and come down with it.
local function ofLift(part: any): boolean
	local at = part.Parent
	while at do
		if at:GetAttribute("Lift") then
			return true
		end
		at = at.Parent
	end
	return false
end

-- A chunk longer than `most` is broken in two again and again, along a stepped line, into pieces a person can see
-- over. It all rides its band as one until the strike, so this is the break on impact.
local function breakUp(list: { any }, most: number, out: { { any } })
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, part in list do
		local at = part.CFrame.Position
		for a, axis in AXES do
			lo[a] = math.min(lo[a], at[axis])
			hi[a] = math.max(hi[a], at[axis])
		end
	end
	local long = 1
	for a = 2, 3 do
		if hi[a] - lo[a] > hi[long] - lo[long] then
			long = a
		end
	end
	if #list < 2 or hi[long] - lo[long] <= most then
		table.insert(out, list)
		return
	end
	local axis, other = AXES[long], AXES[long % 3 + 1]
	local mid = (lo[long] + hi[long]) / 2
	local near, far = {}, {}
	for _, part in list do
		local at = part.CFrame.Position
		local tooth = if math.floor(at[other] / Config.tooth) % 2 == 0 then 3 else -3
		table.insert(if at[axis] < mid + tooth then near else far, part)
	end
	if #near == 0 or #far == 0 then
		table.insert(out, list)
		return
	end
	breakUp(near, most, out)
	breakUp(far, most, out)
end

-- Takes the tower out of `city` into a new model and returns it. `frame` is the building's own frame: the numbers
-- of the config are in it, so a turned building is cut along its own walls.
function Tower.build(city: any, frame: any?): (any, { [string]: number })
	local f = Config.footprint
	local own = frame or CFrame.new()
	local taken, sources = {}, {}
	for _, name in { "Towers", "Lifts" } do
		local folder = city:FindFirstChild(name)
		if folder then
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") and not ofLift(part) then
					table.insert(sources, part)
				end
			end
		end
	end
	for _, part in sources do
		local at = own:PointToObjectSpace(part.CFrame.Position)
		if at.X < f.x0 or at.X > f.x1 or at.Z < f.z0 or at.Z > f.z1 then
			continue
		end
		part.CFrame = own:ToObjectSpace(part.CFrame)
		if at.Y + extent(part).Y / 2 <= Config.stumpTop + 0.3 then
			part.CFrame = own * part.CFrame
		elseif part:GetAttribute("Front") then
			-- The tower's name, blade and lit floors: not part of the recorded fall, gone with the standing tower.
			part.Parent = nil
		else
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
		local blade = if side == "W" then Config.blades.west else Config.blades.east
		parts = hollow(parts)
		local z0, z1 = Config.middleZ - 42, Config.middleZ + 42
		-- the tears are jagged: each strip of the blade is cut at its own height
		local strip = Config.tearStrip
		local third = (blade.x1 - blade.x0) / 3
		for k = 1, math.floor((z1 - z0) / strip) do
			parts = cut(parts, "Z", z0 + k * strip, 0.5)
		end
		for k = 1, 2 do
			parts = cut(parts, "X", blade.x0 + k * third, 0.5)
		end
		local function lift(at: any, i: number): number
			local k = math.clamp(math.floor((at.Z - z0) / strip), 0, #Config.tearAlong - 1)
			local j = math.clamp(math.floor((at.X - blade.x0) / third), 0, #Config.tearAcross - 1)
			return Config.tearAlong[(k + i * 3) % #Config.tearAlong + 1]
				+ Config.tearAcross[(j + i) % #Config.tearAcross + 1]
		end
		local cutParts = {}
		for _, part in parts do
			local pieces = { part }
			for i = 1, #plan - 1 do
				local next = {}
				for _, piece in pieces do
					local edge = plan[i].high + lift(piece.CFrame.Position, i)
					for _, out in split(piece, "Y", edge, 0.5) do
						table.insert(next, out)
					end
				end
				pieces = next
			end
			for _, piece in pieces do
				table.insert(cutParts, piece)
			end
		end
		parts = cutParts
		local buckets, tops = {}, {}
		for index, band in plan do
			buckets[index], tops[index] = {}, band.low
			for _, part in parts do
				local at = part.CFrame.Position
				local low = if index == 1 then -math.huge else plan[index - 1].high + lift(at, index - 1)
				local top = if index == #plan then math.huge else band.high + lift(at, index)
				local y = at.Y
				if y >= low and y < top then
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
					then Config.floorChunks
					elseif face > 2 then Config.endChunks
					elseif index <= Config.brokenBands then Config.wallChunks
					else Config.wallChunksHigh
				local along = if face <= 2 or face == 5 then "Z" else "X"
				-- a floor lies flat, a wall stands: chunks are clusters in the plane the face has
				local axes = if face == 5 then { "Z", "Y" } else { "Y", along }
				local spans = {}
				for a, axis in axes do
					spans[a] = if axis == "Y"
						then { band.low - 8, high + 8 }
						elseif axis == "Z" then { z0, z1 }
						else { blade.x0, blade.x1 }
					local at = spans[a][1] + Config.voxel
					while at < spans[a][2] - 2 do
						list = cut(list, axis, at, 1.5)
						at += Config.voxel
					end
				end
				local seeds: { { number } } = {}
				for i = 0, cells[1] - 1 do
					for j = 0, cells[2] - 1 do
						table.insert(seeds, {
							spans[1][1] + (spans[1][2] - spans[1][1]) * (i + 0.5) / cells[1] + jitter() * 2,
							spans[2][1]
								+ (spans[2][2] - spans[2][1]) * (j + 0.5 + (i % 2) * 0.3) / cells[2]
								+ jitter() * 2,
						})
					end
				end
				local grouped: { [number]: { any } } = {}
				for _, part in list do
					local at = part.CFrame.Position
					local best, near = 0, math.huge
					for n, seed in seeds do
						local u, v = at[axes[1]] - seed[1], at[axes[2]] - seed[2]
						if u * u + v * v < near then
							best, near = n - 1, u * u + v * v
						end
					end
					-- floors part storey by storey, so each chunk is a thin slab and not a crate
					if face == 5 then
						best = best + #seeds * math.floor((at.Y - band.low + 20) / 28)
					end
					grouped[best] = grouped[best] or {}
					table.insert(grouped[best], part)
				end
				local keys = {}
				for key in grouped do
					table.insert(keys, key)
				end
				table.sort(keys)
				local broken: { { any } } = {}
				for _, key in keys do
					breakUp(grouped[key], Config.maxPiece, broken)
				end
				for key, chunk in broken do
					local mine = merge(chunk)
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
						if
							thinned
							or (size.X * size.Y * size.Z < Config.solidVolume and part.Name ~= "amber band")
						then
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
					-- what does not touch the rest of its chunk would hang beside it in the heap: it goes into the dust
					local boxes, seenParts = {}, {}
					local biggest, most = nil, 0
					for _, part in mine do
						if part:GetAttribute("Bit") ~= true then
							local own = TowerSupport.box(part.CFrame, part.Size)
							table.insert(boxes, own)
							table.insert(seenParts, part)
							local volume = part.Size.X * part.Size.Y * part.Size.Z
							if volume > most then
								biggest, most = own, volume
							end
						end
					end
					if biggest then
						for _, i in TowerSupport.loose(boxes, { biggest }, 0.3) do
							seenParts[i]:SetAttribute("Bit", true)
							counts.bits += 1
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

	-- The way over the heap: a floor slab fallen against a block of the core, on both sides of it. Unseen until
	-- the first strike.
	local r, ground = Config.ramp, Config.ground
	local ramp = Instance.new("Model")
	ramp.Name = "Ramp"
	local function slab(name: string, size: any, cframe: any, color: any)
		local part = box(name, size, Vector3.zero, color, roblox.Enum.Material.Concrete, ramp)
		part.CFrame = cframe
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
	end
	local run = r.reach - r.top
	local tilt = math.atan(r.height / run)
	local length = math.sqrt(run * run + r.height * r.height)
	slab(
		"ramp core",
		Vector3.new(r.half * 2 - 1, r.height, r.top * 2),
		CFrame.new(r.x, ground + r.height / 2, Config.middleZ),
		COLUMN
	)
	for _, way in { -1, 1 } do
		for i = 1, 3 do
			local along = (i - 0.5) / 3
			local z = Config.middleZ + way * (r.reach - run * along)
			local top = ground + r.height * along
			slab(
				"ramp slab",
				Vector3.new(r.half * 2 - (i % 2) * 1.5, 1.6, length / 3 + 0.6),
				CFrame.new(r.x + (i % 3 - 1) * 0.6, top - 0.75, z) * CFrame.Angles(way * tilt, 0, 0),
				if i == 2 then SLAB else roblox.Color3.fromRGB(112, 108, 104)
			)
			local under = math.max(r.height * along - 3, 1)
			slab(
				"ramp rubble",
				Vector3.new(5 + i, under, 6),
				CFrame.new(r.x + way * (i % 2 * 5 - 3), ground + under / 2, z),
				COLUMN
			)
		end
		-- broken edges, so it does not read as a built stair
		for i = 1, 4 do
			local z = Config.middleZ + way * (r.top + i * 7 - 6)
			local y = ground + r.height * math.clamp((r.reach - math.abs(z - Config.middleZ)) / run, 0, 1)
			local side = if i % 2 == 0 then 1 else -1
			slab(
				"ramp edge",
				Vector3.new(3, 2 + i % 3, 4),
				CFrame.new(r.x + side * (r.half + 0.5), y - 0.6, z) * CFrame.Angles(0, i * 0.6, side * 0.25),
				SLAB
			)
		end
	end
	ramp.Parent = tower

	-- The lobby uprights that decide it.
	local uprights = 0
	for _, part in city:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "lobby pier" or part.Name == "column") then
			local at = own:PointToObjectSpace(part.CFrame.Position)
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
	-- back out of the building's frame: pieces cut off a part copy its place, so every one is moved once here
	for _, part in tower:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = own * part.CFrame
		end
	end
	tower:SetAttribute("Frame", own)
	tower.Parent = city
	return tower, counts
end

return Tower
