--!strict
-- Finishes the portal spots on the built city: the wall field takes the colour of the building behind it, the code
-- moves to the side that has wall, and whatever another generator put in the field and 12 studs in front is cut away.
local process = require("@lune/process")
local r = require("@lune/roblox")

local Flicker = require("./check/Flicker")
local Geometry = require("./geometry")
local Layout = require("./layout")
local Space = require("./check/Space")

local V, CF = r.Vector3, r.CFrame
local abs, max, min = math.abs, math.max, math.min

local DEEP = 12
local FIELD_FRONT = 0.05

local Spots = {}

type Zone = {
	lo: { number },
	hi: { number },
	code: string,
	axis: number, -- the axis out of the wall: 1 for x, 3 for z
	way: number,
	back: number, -- where cut parts end on the wall side
}

local function moves(item: any, root: any): boolean
	local at = item.Parent
	while at and at ~= root do
		if at.Name == "Moving" then
			return true
		end
		at = at.Parent
	end
	return false
end

local function bounds(part: any): ({ number }, { number })
	local cf, s = part.CFrame, part.Size
	local a, b, c = cf.RightVector, cf.UpVector, cf.LookVector
	local p = cf.Position
	local half = {
		(abs(a.X) * s.X + abs(b.X) * s.Y + abs(c.X) * s.Z) / 2,
		(abs(a.Y) * s.X + abs(b.Y) * s.Y + abs(c.Y) * s.Z) / 2,
		(abs(a.Z) * s.X + abs(b.Z) * s.Y + abs(c.Z) * s.Z) / 2,
	}
	return { p.X - half[1], p.Y - half[2], p.Z - half[3] }, { p.X + half[1], p.Y + half[2], p.Z + half[3] }
end

local function square(part: any): boolean
	for _, axis in { part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector } do
		if max(abs(axis.X), abs(axis.Y), abs(axis.Z)) < 0.9999 then
			return false
		end
	end
	return true
end

-- Cuts `part` down to what lies outside the zone: up to six boxes.
local function cut(part: any, lo: { number }, hi: { number }, zone: Zone, j: number): { any }
	-- `j` pulls every cut face a little back, so that two cut parts never end in one plane.
	local zlo = { zone.lo[1] - j, zone.lo[2] - j, zone.lo[3] - j }
	local zhi = { zone.hi[1] + j, zone.hi[2] + j, zone.hi[3] + j }
	-- On the wall side the cut is behind the front of the field, where nothing shows.
	if zone.way > 0 then
		zlo[zone.axis] = zone.back - j
	else
		zhi[zone.axis] = zone.back + j
	end
	local left = {}
	local rest_lo, rest_hi = table.clone(lo), table.clone(hi)
	local boxes: { { { number } } } = {}
	for axis = 1, 3 do
		if rest_lo[axis] < zlo[axis] then
			local top = table.clone(rest_hi)
			top[axis] = zlo[axis]
			table.insert(boxes, { table.clone(rest_lo), top })
			rest_lo[axis] = zlo[axis]
		end
		if rest_hi[axis] > zhi[axis] then
			local bottom = table.clone(rest_lo)
			bottom[axis] = zhi[axis]
			table.insert(boxes, { bottom, table.clone(rest_hi) })
			rest_hi[axis] = zhi[axis]
		end
	end
	local rotation = part.CFrame - part.CFrame.Position
	for _, box in boxes do
		local a, b = box[1], box[2]
		local world = V.new(b[1] - a[1], b[2] - a[2], b[3] - a[3])
		if min(world.X, world.Y, world.Z) < 0.05 then
			continue
		end
		local own = rotation:Inverse() * world
		local piece = part:Clone()
		piece.Size = V.new(abs(own.X), abs(own.Y), abs(own.Z))
		piece.CFrame = CF.new((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2) * rotation
		piece.Parent = part.Parent
		table.insert(left, piece)
	end
	part:Destroy()
	return left
end

function Spots.finish(root: any)
	local fields, plates, parts = {}, {}, {}
	for _, item in root:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local code = item:GetAttribute("Spot")
		if code then
			if item.Name == "Field" then
				fields[code] = item
			elseif item.Name == "Code" then
				plates[code] = item
			end
		elseif not moves(item, root) then
			table.insert(parts, item)
		end
	end
	local solids = Geometry.collect(root, function(p)
		return p.CanCollide and not p:GetAttribute("Spot")
	end)
	local zones: { Zone } = {}
	for _, p in Layout.spots do
		local n = Layout.WAY[p.face]
		local rx, rz = n[2], -n[1]
		local function point(across: number, height: number, out: number): any
			return V.new(p.x + n[1] * out + rx * across, p.y + height, p.z + n[2] * out + rz * across)
		end
		local function solid(across: number, height: number, out: number): boolean
			return Geometry.hits(solids, Geometry.box(point(across, height, out), V.new(0.2, 0.2, 0.2)))
				~= nil
		end
		-- Wall behind, and no building standing in front of it.
		local function backed(across: number): boolean
			for _, height in { 2, Layout.SHEET - 1 } do
				if not solid(across, height, -0.4) or solid(across, height, 1.5) then
					return false
				end
			end
			return true
		end
		-- The code goes to the viewer's left, or right where less than 3.5 of wall is free.
		local side = if backed(-(p.width / 2 + 3.5)) or not backed(p.width / 2 + 3.5) then -1 else 1
		local field, plate = fields[p.code], plates[p.code]
		field.CFrame = field.CFrame + V.new(rx, 0, rz) * (side * 1.5 + 1.5)
		plate.CFrame = plate.CFrame + V.new(rx, 0, rz) * ((side + 1) * (p.width / 2 + 2))
		-- The building's own wall: the biggest part right behind the middle of the sheet.
		local best, size = nil :: any, 0
		local probe = Geometry.box(point(0, Layout.SHEET / 2, -0.6), V.new(0.2, 0.2, 0.2))
		for _, s in solids do
			local volume = s.part.Size.X * s.part.Size.Y * s.part.Size.Z
			if volume > size and Geometry.overlaps(probe, s) and s.part.Transparency < 0.5 then
				best, size = s.part, volume
			end
		end
		if best then
			field.Color = best.Color
			field.Material = if best.Material == r.Enum.Material.Glass
					or best.Material == r.Enum.Material.Neon
				then r.Enum.Material.SmoothPlastic
				else best.Material
		end
		local half = p.width / 2 + 1
		local from, to =
			-(if side < 0 then p.width / 2 + 4 else half), if side > 0 then p.width / 2 + 4 else half
		local foot = if p.level == "high" then -1.1 else 0.3
		local a, b = point(from, foot, FIELD_FRONT + 0.005), point(to, Layout.SHEET + 2, DEEP)
		local axis = if n[1] ~= 0 then 1 else 3
		local way = n[1] + n[2]
		table.insert(zones, {
			code = p.code,
			axis = axis,
			way = way,
			back = (if axis == 1 then p.x else p.z) + way * (FIELD_FRONT - 0.09),
			lo = { min(a.X, b.X), a.Y, min(a.Z, b.Z) },
			hi = { max(a.X, b.X), b.Y, max(a.Z, b.Z) },
		})
	end
	-- Bounds are read once: there are far more parts than spots.
	local boxed = table.create(#parts)
	for _, part in parts do
		local lo, hi = bounds(part)
		table.insert(boxed, { part = part, lo = lo, hi = hi })
	end
	local seen: { [string]: number } = {}
	local queue = boxed
	local cuts = 0
	local i = 0
	while i < #queue do
		i += 1
		local entry = queue[i]
		local part, lo, hi = entry.part, entry.lo, entry.hi
		for _, zone in zones do
			if
				lo[1] >= zone.hi[1] - 0.01
				or hi[1] <= zone.lo[1] + 0.01
				or lo[3] >= zone.hi[3] - 0.01
				or hi[3] <= zone.lo[3] + 0.01
				or lo[2] >= zone.hi[2] - 0.01
				or hi[2] <= zone.lo[2] + 0.01
			then
				continue
			end
			local name = part.Name
			if part:HasTag("WallRun") or part:IsA("SpawnLocation") then
				break
			end
			local at = part.CFrame.Position
			local centred = at.X > zone.lo[1]
				and at.X < zone.hi[1]
				and at.Y > zone.lo[2]
				and at.Y < zone.hi[2]
			centred = centred and at.Z > zone.lo[3] and at.Z < zone.hi[3]
			local action, gone = "LEFT", false
			if
				part.ClassName == "Part"
				and part.Shape == r.Enum.PartType.Block
				and #part:GetChildren() == 0
				and square(part)
			then
				action, gone = "cut", true
				-- The pieces are looked at again, against every zone.
				cuts += 1
				for _, piece in cut(part, lo, hi, zone, cuts % 5 * 0.027) do
					local plo, phi = bounds(piece)
					table.insert(queue, { part = piece, lo = plo, hi = phi })
				end
			elseif centred then
				action, gone = "removed", true
				part:Destroy()
			end
			local key = `{zone.code} {action} {name}`
			seen[key] = (seen[key] or 0) + 1
			if gone then
				break
			end
		end
	end
	if process.env.SPOT_LOG then
		for key, count in seen do
			print(`  spot {key} x{count}`)
		end
	end
end

-- Cutting, and the room the spots take from other generators, can leave two faces in one plane: one of the two is
-- pulled back a little until none is left.
function Spots.settle(root: any)
	for _ = 1, 4 do
		local moved = 0
		Flicker(Space.read(root), function(p, q, axis, side)
			local part = if q.item:GetAttribute("Spot") then p.item else q.item
			local name = if axis == 1 then "X" elseif axis == 2 then "Y" else "Z"
			local out =
				V.new(if axis == 1 then 1 else 0, if axis == 2 then 1 else 0, if axis == 3 then 1 else 0)
			local way = if side == 1 then -1 else 1
			local own = (part.CFrame - part.CFrame.Position):Inverse() * out
			local size = part.Size - V.new(abs(own.X), abs(own.Y), abs(own.Z)) * 0.03
			if min(size.X, size.Y, size.Z) < 0.05 then
				return
			end
			part.Size = size
			part.CFrame = part.CFrame - out * (way * 0.015)
			moved += 1
			if process.env.SPOT_LOG then
				print(`  settle {part.Name} {name}`)
			end
		end)
		if moved == 0 then
			break
		end
	end
end

return Spots
