-- Box overlap tests on a baked map, for the generator and the map checks. No physics engine needed.
local r = require("@lune/roblox")
local V = r.Vector3

local Geometry = {}

export type Solid = { part: any, at: any, half: { number }, axes: { any }, reach: any }

function Geometry.solid(part): Solid
	local cf, size = part.CFrame, part.Size
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local half = { size.X / 2, size.Y / 2, size.Z / 2 }
	local x, y, z = 0, 0, 0
	for i, a in axes do
		x += math.abs(a.X) * half[i]
		y += math.abs(a.Y) * half[i]
		z += math.abs(a.Z) * half[i]
	end
	return { part = part, at = cf.Position, half = half, axes = axes, reach = V.new(x, y, z) }
end

-- Every part of the model that passes the filter.
function Geometry.collect(model, keep: (any) -> boolean): { Solid }
	local list = {}
	for _, item in model:GetDescendants() do
		if (item:IsA("BasePart")) and keep(item) then
			table.insert(list, Geometry.solid(item))
		end
	end
	return list
end

-- Separating axis test of two boxes. Touching faces do not count as overlap.
function Geometry.overlaps(a: Solid, b: Solid): boolean
	local d = b.at - a.at
	if
		math.abs(d.X) >= a.reach.X + b.reach.X - 0.01
		or math.abs(d.Y) >= a.reach.Y + b.reach.Y - 0.01
		or math.abs(d.Z) >= a.reach.Z + b.reach.Z - 0.01
	then
		return false
	end
	local function apart(axis): boolean
		if axis.Magnitude < 1e-4 then
			return false
		end
		local n = axis.Unit
		local span = 0
		for i = 1, 3 do
			span += math.abs(a.axes[i]:Dot(n)) * a.half[i] + math.abs(b.axes[i]:Dot(n)) * b.half[i]
		end
		return math.abs(d:Dot(n)) >= span - 0.01
	end
	for i = 1, 3 do
		if apart(a.axes[i]) or apart(b.axes[i]) then
			return false
		end
		for j = 1, 3 do
			if apart(a.axes[i]:Cross(b.axes[j])) then
				return false
			end
		end
	end
	return true
end

-- An axis aligned probe box.
function Geometry.box(at, size): Solid
	return {
		part = nil,
		at = at,
		half = { size.X / 2, size.Y / 2, size.Z / 2 },
		axes = { V.new(1, 0, 0), V.new(0, 1, 0), V.new(0, 0, 1) },
		reach = size / 2,
	}
end

function Geometry.hits(list: { Solid }, probe: Solid, skip: any?): Solid?
	for _, s in list do
		if s.part ~= skip and Geometry.overlaps(probe, s) then
			return s
		end
	end
	return nil
end

-- The box in front of a flat face: width and height of the face, from `near` to `far` studs out.
function Geometry.front(part, near: number, far: number, shrink: number?): Solid
	local front = part:GetAttribute("Front")
	local size = part.Size
	local s = shrink or 0.2
	-- A pad may be turned or lean over, so its box is laid along its own face.
	if part:GetAttribute("Pad") ~= nil then
		local up = part.CFrame.UpVector
		local across = up:Cross(front)
		local thin = math.abs(front:Dot(part.CFrame.LookVector)) * size.Z
		local axes = { across, up, front }
		local half = {
			part:GetAttribute("Width") / 2 - s,
			part:GetAttribute("Height") / 2 - s,
			(far - near) / 2,
		}
		local x, y, z = 0, 0, 0
		for i, axis in axes do
			x += math.abs(axis.X) * half[i]
			y += math.abs(axis.Y) * half[i]
			z += math.abs(axis.Z) * half[i]
		end
		local at = part.CFrame.Position + front * (thin / 2 + (near + far) / 2)
		return { part = nil, at = at, half = half, axes = axes, reach = V.new(x, y, z) }
	end
	local thin = math.abs(front.X) * size.X + math.abs(front.Y) * size.Y + math.abs(front.Z) * size.Z
	local function side(axis: string): number
		if math.abs((front :: any)[axis]) > 0.5 then
			return far - near
		end
		return math.max(0.1, (size :: any)[axis] - 2 * s)
	end
	return Geometry.box(
		part.CFrame.Position + front * (thin / 2 + (near + far) / 2),
		V.new(side("X"), side("Y"), side("Z"))
	)
end

-- Free studs in front of a face, up to `most`.
function Geometry.clearDepth(list: { Solid }, part, most: number): number
	local free = 0
	while free < most do
		if Geometry.hits(list, Geometry.front(part, free + 0.05, free + 1), part) then
			return free
		end
		free += 1
	end
	return most
end

return Geometry
