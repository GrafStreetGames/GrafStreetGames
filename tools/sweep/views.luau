--!strict
-- Long sight lines on the curved city, exact: what blocks a level line at eye height, cut out of every part as a
-- convex shape on the plan (turned boxes and wedges included). Glass and see-through parts block nothing.
-- Used by lune run sweep-check and lune run tools/sweep/measure/long.

local Views = {}

local CELL = 16
local MOST = 700

-- One blocker: half planes nx*x + nz*z <= d, and its box on the plan.
export type Shape = { planes: { number }, x0: number, z0: number, x1: number, z1: number, name: string }
export type Field = { cells: { [number]: { Shape } }, shapes: { Shape }, y: number }

local function shapeOf(part: any, y: number): Shape?
	if part.Transparency >= 0.5 or not part.CanCollide then
		return nil
	end
	local cf, size = part.CFrame, part.Size
	local p = cf.Position
	local axes = { cf.XVector, cf.YVector, cf.ZVector }
	local half = { size.X / 2, size.Y / 2, size.Z / 2 }
	local reachY = math.abs(axes[1].Y) * half[1]
		+ math.abs(axes[2].Y) * half[2]
		+ math.abs(axes[3].Y) * half[3]
	if y <= p.Y - reachY or y >= p.Y + reachY then
		return nil
	end
	local planes = {}
	-- n . (q - p) <= h, with q.y fixed. False when nothing at this height is inside.
	local function add(nx: number, ny: number, nz: number, h: number): boolean
		local d = h + nx * p.X + nz * p.Z - ny * (y - p.Y)
		if math.abs(nx) < 1e-6 and math.abs(nz) < 1e-6 then
			return d >= 0
		end
		table.insert(planes, nx)
		table.insert(planes, nz)
		table.insert(planes, d)
		return true
	end
	for i = 1, 3 do
		local a = axes[i]
		if not add(a.X, a.Y, a.Z, half[i]) or not add(-a.X, -a.Y, -a.Z, half[i]) then
			return nil
		end
	end
	if part.ClassName == "WedgePart" then
		-- The slope runs from the low front to the high back edge.
		local long = math.sqrt(size.Y * size.Y + size.Z * size.Z)
		local n = axes[2] * (size.Z / long) - axes[3] * (size.Y / long)
		if not add(n.X, n.Y, n.Z, 0) then
			return nil
		end
	end
	local rx = math.abs(axes[1].X) * half[1] + math.abs(axes[2].X) * half[2] + math.abs(axes[3].X) * half[3]
	local rz = math.abs(axes[1].Z) * half[1] + math.abs(axes[2].Z) * half[2] + math.abs(axes[3].Z) * half[3]
	return { planes = planes, x0 = p.X - rx, z0 = p.Z - rz, x1 = p.X + rx, z1 = p.Z + rz, name = part.Name }
end

-- How far the level line from (x, z) along (dx, dz) goes before it enters the shape; MOST when it misses.
local function enter(s: Shape, x: number, z: number, dx: number, dz: number): number
	local from, to = 0, MOST
	local planes = s.planes
	for i = 1, #planes, 3 do
		local nx, nz = planes[i], planes[i + 1]
		local way = nx * dx + nz * dz
		local room = planes[i + 2] - nx * x - nz * z
		if way > 1e-9 then
			to = math.min(to, room / way)
		elseif way < -1e-9 then
			from = math.max(from, room / way)
		elseif room < 0 then
			return MOST
		end
		if from > to then
			return MOST
		end
	end
	return from
end

function Views.field(models: { any }, y: number): Field
	local cells: { [number]: { Shape } } = {}
	local shapes = {}
	for _, model in models do
		for _, part in model:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local s = shapeOf(part, y)
			if not s then
				continue
			end
			table.insert(shapes, s)
			for i = math.floor(s.x0 / CELL), math.floor(s.x1 / CELL) do
				for j = math.floor(s.z0 / CELL), math.floor(s.z1 / CELL) do
					local key = i * 4096 + j
					local list = cells[key]
					if not list then
						list = {}
						cells[key] = list
					end
					table.insert(list, s)
				end
			end
		end
	end
	return { cells = cells, shapes = shapes, y = y }
end

-- The free length from (x, z) at `degrees` (0 east, 90 south).
function Views.reach(field: Field, x: number, z: number, degrees: number): number
	local dx, dz = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
	local i, j = math.floor(x / CELL), math.floor(z / CELL)
	local si, sj = if dx > 0 then 1 else -1, if dz > 0 then 1 else -1
	local tx = if math.abs(dx) < 1e-9 then math.huge else ((i + (if dx > 0 then 1 else 0)) * CELL - x) / dx
	local tz = if math.abs(dz) < 1e-9 then math.huge else ((j + (if dz > 0 then 1 else 0)) * CELL - z) / dz
	local ex = if math.abs(dx) < 1e-9 then math.huge else CELL / math.abs(dx)
	local ez = if math.abs(dz) < 1e-9 then math.huge else CELL / math.abs(dz)
	local best = MOST
	while true do
		for _, s in field.cells[i * 4096 + j] or {} do
			best = math.min(best, enter(s, x, z, dx, dz))
		end
		local out = math.min(tx, tz)
		if best <= out or out >= MOST then
			return best
		end
		if tx < tz then
			tx += ex
			i += si
		else
			tz += ez
			j += sj
		end
	end
end

local function inside(field: Field, x: number, z: number): boolean
	for _, s in field.cells[math.floor(x / CELL) * 4096 + math.floor(z / CELL)] or {} do
		local planes, all = s.planes, true
		for i = 1, #planes, 3 do
			if planes[i] * x + planes[i + 1] * z > planes[i + 2] then
				all = false
				break
			end
		end
		if all then
			return true
		end
	end
	return false
end

export type Sight = { length: number, x: number, z: number, degrees: number }

-- The longest view from each open spot of an even grid between radii r0 and r1, spots `grid` apart, a line every
-- `step` degrees.
function Views.sample(field: Field, r0: number, r1: number, grid: number, step: number): { Sight }
	local list = {}
	local n = math.floor(r1 / grid)
	for a = -n, n do
		for b = -n, n do
			local x, z = (a + 0.5) * grid, (b + 0.5) * grid
			local far = math.sqrt(x * x + z * z)
			if far < r0 or far > r1 or inside(field, x, z) then
				continue
			end
			local best = { length = 0, x = x, z = z, degrees = 0 }
			for degrees = 0, 360 - step, step do
				local length = Views.reach(field, x, z, degrees)
				if length > best.length then
					best.length, best.degrees = length, degrees
				end
			end
			table.insert(list, best)
		end
	end
	return list
end

return Views
