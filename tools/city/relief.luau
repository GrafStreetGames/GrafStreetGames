-- The wall relief layer: what a wall run has to ride clear of. Used by the bake (which tags it) and by
-- map-check (which fails on relief nothing tagged), so both read one rule. See docs/MAP.md.
local Geometry = require("./geometry")
local r = require("@lune/roblox")
local V = r.Vector3

local Relief = {}
Relief.tag = "WallRelief"
-- What sticks out further than relief. A run cannot step round it, so the client hides a piece of it
-- while the camera or the gun would be inside (src/client/WallRunLens.client.luau).
Relief.deepTag = "WallDeep"
Relief.min, Relief.max = 0.2, 3.2
-- On a marked run face, deeper relief than this fails.
Relief.marked = 1
local WALL_WIDE, WALL_TALL = 8, 4
local LOW, HIGH = 1, 16
local CLEAR = 1.4
local CELL = 16
local MOTION_TAG = "CityMotion"

type Box = { min: { number }, max: { number } }

local function boxOf(part: any): Box
	local s = Geometry.solid(part)
	local at, reach = s.at, s.reach
	return {
		min = { at.X - reach.X, at.Y - reach.Y, at.Z - reach.Z },
		max = { at.X + reach.X, at.Y + reach.Y, at.Z + reach.Z },
	}
end

local function index(boxes: { Box })
	local cells: { [string]: { Box } } = {}
	for _, box in boxes do
		for i = math.floor((box.min[1] - 4) / CELL), math.floor((box.max[1] + 4) / CELL) do
			for j = math.floor((box.min[3] - 4) / CELL), math.floor((box.max[3] + 4) / CELL) do
				local key = `{i},{j}`
				cells[key] = cells[key] or {}
				table.insert(cells[key], box)
			end
		end
	end
	return function(x: number, z: number): { Box }
		return cells[`{math.floor(x / CELL)},{math.floor(z / CELL)}`] or {}
	end
end

-- Every solid whose cells the box touches.
local function around(at, box: Box): { [Box]: true }
	local seen: { [Box]: true } = {}
	local x = box.min[1]
	while true do
		local z = box.min[3]
		while true do
			for _, other in at(x, z) do
				seen[other] = true
			end
			if z >= box.max[3] then
				break
			end
			z = math.min(z + CELL, box.max[3])
		end
		if x >= box.max[1] then
			break
		end
		x = math.min(x + CELL, box.max[1])
	end
	return seen
end

local function inside(at, x: number, y: number, z: number): boolean
	for _, b in at(x, z) do
		if
			x > b.min[1]
			and x < b.max[1]
			and y > b.min[2]
			and y < b.max[2]
			and z > b.min[3]
			and z < b.max[3]
		then
			return true
		end
	end
	return false
end

local function floorUnder(at, x: number, z: number, below: number): number?
	local best: number? = nil
	for _, b in at(x, z) do
		local top = b.max[2]
		if x >= b.min[1] and x <= b.max[1] and z >= b.min[3] and z <= b.max[3] and top <= below then
			if not best or top > best then
				best = top
			end
		end
	end
	return best
end

-- Where a run takes the camera and the arms: this high over a floor, out of doors.
local RUN_LOW, RUN_HIGH, ROOF = 3, 12, 16
-- Floors higher than this are out of anyone's reach, and this close to the wall a thing hangs on it.
-- Further out than HANGS_MOST a thing does not hang on that wall at all.
local PLAY_TOP, HUNG, LEVEL, HANGS_MOST = 110, 0.4, 0.5, 20

-- The axis along which a thin box lies flat on solids (a painted panel, a ceiling board), if any.
-- Such dressing sticks out by its thickness only: its long sides are not protrusions.
local THIN_MOST, FLAT_GAP, FLAT_SHARE = 2, 0.2, 0.55
local function laid(box: Box, near: { [Box]: true }): number?
	local axes = { 1, 2, 3 }
	table.sort(axes, function(i, j)
		return box.max[i] - box.min[i] < box.max[j] - box.min[j]
	end)
	for _, axis in axes do
		if box.max[axis] - box.min[axis] > THIN_MOST then
			break
		end
		local a, b = axis % 3 + 1, (axis + 1) % 3 + 1
		local area = (box.max[a] - box.min[a]) * (box.max[b] - box.min[b])
		for _, way in { 1, -1 } do
			local covered = 0
			for solid in near do
				local touches = if way > 0
					then solid.min[axis] <= box.max[axis] + FLAT_GAP and solid.max[axis] > box.max[axis]
					else solid.max[axis] >= box.min[axis] - FLAT_GAP and solid.min[axis] < box.min[axis]
				if touches then
					covered += math.max(
						0,
						math.min(solid.max[a], box.max[a]) - math.max(solid.min[a], box.min[a])
					) * math.max(
						0,
						math.min(solid.max[b], box.max[b]) - math.max(solid.min[b], box.min[b])
					)
				end
			end
			if covered >= area * FLAT_SHARE then
				return axis
			end
		end
	end
	return nil
end

-- How far the box sticks out of the upright wall face behind it, if it is on a wall a runner can use.
local function protrusion(at, box: Box): (number?, boolean)
	local least: number? = nil
	local hung = false -- it starts on the face, and is not a thing standing further out
	local near = around(at, box)
	local flat = laid(box, near)
	for _, axis in { 1, 3 } do
		if flat and axis ~= flat then
			continue
		end
		local across = 4 - axis
		for _, way in { 1, -1 } do
			local tip = if way > 0 then box.max[axis] else -box.min[axis]
			local tail = if way > 0 then box.min[axis] else -box.max[axis]
			local face: number? = nil
			for wall in near do
				local front = if way > 0 then wall.max[axis] else -wall.min[axis]
				local back = if way > 0 then wall.min[axis] else -wall.max[axis]
				if
					wall.max[across] - wall.min[across] >= WALL_WIDE
					and wall.max[2] - wall.min[2] >= WALL_TALL
					and math.min(wall.max[across], box.max[across]) - math.max(
						wall.min[across],
						box.min[across]
					) > 0.05
					and math.min(wall.max[2], box.max[2]) - math.max(wall.min[2], box.min[2]) > 0.05
					and back <= tip
					and front >= tail - Relief.max
					and (not face or front > face)
				then
					face = front
				end
			end
			if not face then
				continue
			end
			local out = tip - face
			if out < Relief.min - 1e-3 or (least and out >= least) then
				continue
			end
			-- Open air in front, at a height a runner reaches.
			for _, share in { 0.5, 0.1, 0.9 } do
				local point = { 0, 0, 0 }
				point[axis] = way * (math.max(face, tip) + 0.1)
				point[across] = box.min[across] + (box.max[across] - box.min[across]) * share
				local y = (box.min[2] + box.max[2]) / 2
				local stand = { point[1], point[3] }
				stand[if axis == 1 then 1 else 2] = way * (face + CLEAR)
				local floor = floorUnder(at, stand[1], stand[2], box.max[2] + 0.01)
				if
					not inside(at, point[1], y, point[3])
					and (not floor or (box.max[2] - floor >= LOW and box.min[2] - floor <= HIGH))
				then
					least, hung = out, tail <= face + HUNG
					break
				end
			end
		end
	end
	return least, hung
end

-- The space a moving group sweeps. Travelling groups (drones, shuttles) fly clear of the walls.
local function swept(group: any): Box?
	local parts = {}
	for _, item in group:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 0.9 then
			table.insert(parts, item)
		end
	end
	local kinds = string.split(group:GetAttribute("Motion") or "", ",")
	if #parts == 0 or table.find(kinds, "travel") then
		return nil
	end
	local all: Box =
		{ min = { math.huge, math.huge, math.huge }, max = { -math.huge, -math.huge, -math.huge } }
	for _, part in parts do
		local b = boxOf(part)
		for i = 1, 3 do
			all.min[i] = math.min(all.min[i], b.min[i])
			all.max[i] = math.max(all.max[i], b.max[i])
		end
	end
	local pivot = group:GetAttribute("Pivot").Position
	local function reach(i: number): number
		local c = ({ pivot.X, pivot.Y, pivot.Z })[i]
		return math.max(all.max[i] - c, c - all.min[i])
	end
	local grow = { 0, 0, 0 }
	for _, kind in kinds do
		if kind == "spin" then
			local radius = math.sqrt(reach(1) ^ 2 + reach(3) ^ 2)
			grow[1] = math.max(grow[1], radius - reach(1))
			grow[3] = math.max(grow[3], radius - reach(3))
		elseif kind == "sway" then
			local turn = math.sin(math.rad(group:GetAttribute("swayDegrees") or 5))
			for i = 1, 3 do
				grow[i] += turn * math.max(reach(1), reach(2), reach(3))
			end
		elseif kind == "bob" or kind == "lift" or kind == "drop" then
			grow[2] += math.abs(group:GetAttribute(kind .. "Studs") or 1)
		elseif kind == "slide" then
			grow[1] += math.abs(group:GetAttribute("slideStuds") or 1)
			grow[3] += math.abs(group:GetAttribute("slideStuds") or 1)
		end
	end
	for i = 1, 3 do
		all.min[i] -= grow[i]
		all.max[i] += grow[i]
	end
	return all
end

-- Something whose front is level with a solid beside it fills a gap in that front (a lintel, a shutter,
-- a fin between two bays): it sticks out of nothing.
local function level(at, box: Box): boolean
	local near = around(at, box)
	for _, axis in { 1, 3 } do
		local across = 4 - axis
		for _, way in { 1, -1 } do
			local tip = if way > 0 then box.max[axis] else -box.min[axis]
			for b in near do
				local front = if way > 0 then b.max[axis] else -b.min[axis]
				if
					math.abs(front - tip) <= LEVEL
					and math.min(b.max[across], box.max[across]) - math.max(b.min[across], box.min[across]) > -1
					and math.min(b.max[2], box.max[2]) - math.max(b.min[2], box.min[2]) > -1
				then
					return true
				end
			end
		end
	end
	return false
end

-- The boxes here are world-aligned, so a turned piece reads far deeper than it is and is not judged.
local function square(part: any): boolean
	if not part:IsA("BasePart") then
		return false
	end
	local right = part.CFrame.RightVector
	return math.max(math.abs(right.X), math.abs(right.Y), math.abs(right.Z)) > 0.999
end

local function exposed(at, box: Box): boolean
	local x, z = (box.min[1] + box.max[1]) / 2, (box.min[3] + box.max[3]) / 2
	local floor = floorUnder(at, x, z, box.min[2] + 1)
	if not floor or floor > PLAY_TOP or box.min[2] - floor > RUN_HIGH or box.max[2] - floor < RUN_LOW then
		return false
	end
	for _, b in at(x, z) do
		local over = b.min[2] - floor
		if
			x >= b.min[1]
			and x <= b.max[1]
			and z >= b.min[3]
			and z <= b.max[3]
			and over > 1
			and over <= ROOF
		then
			return false -- a room
		end
	end
	return true
end

export type Found = { part: any, box: Box, out: number, open: boolean? }
export type Scan = {
	static: { Found }, -- to be tagged
	movers: { Found }, -- each needs a tagged box over what it sweeps
	deep: { Found }, -- deeper than relief: must become solid or move
	marked: { Found }, -- too deep on a marked run face
	open: { Found }, -- deeper than relief where a run passes out of doors: must be pulled in
}

function Relief.scan(model: any): Scan
	local solids, still, groups, markers = {}, {}, {}, {}
	local moving: { [any]: true } = {}
	for _, item in model:GetDescendants() do
		if item:HasTag(MOTION_TAG) then
			table.insert(groups, item)
			for _, part in item:GetDescendants() do
				moving[part] = true
			end
			moving[item] = true
		end
	end
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		if item:HasTag("WallRun") then
			table.insert(markers, item)
		elseif item.CanCollide then
			table.insert(solids, boxOf(item))
		elseif not moving[item] and item.Transparency < 0.9 and not item:HasTag("PortalSurface") then
			table.insert(still, item)
		end
	end
	local at = index(solids)
	local scan: Scan = { static = {}, movers = {}, deep = {}, marked = {}, open = {} }
	local function sort(list: { Found }, part: any, box: Box)
		local out, hung = protrusion(at, box)
		if out then
			local open = hung and out > Relief.max + 1e-3 and out <= HANGS_MOST and not level(at, box)
			local found = { part = part, box = box, out = out, open = open }
			table.insert(if out > Relief.max + 1e-3 then scan.deep else list, found)
		end
		for _, marker in markers do
			local front = marker:GetAttribute("Front")
			local axis, way =
				if math.abs(front.X) > 0.5 then 1 else 3, if front.X + front.Z > 0 then 1 else -1
			local across = 4 - axis
			local m = boxOf(marker)
			local face = way * (if axis == 1 then marker.CFrame.Position.X else marker.CFrame.Position.Z)
			local tip = if way > 0 then box.max[axis] else -box.min[axis]
			local tail = if way > 0 then box.min[axis] else -box.max[axis]
			local floor = m.min[2] - 1
			if
				tip > face + Relief.marked + 1e-3
				and tail <= face + Relief.max
				and math.min(m.max[across], box.max[across]) - math.max(m.min[across], box.min[across]) > 0.05
				and box.max[2] > floor + 1
				and box.min[2] < m.max[2] + 0.5
			then
				table.insert(scan.marked, { part = part, box = box, out = tip - face })
				break
			end
		end
	end
	for _, part in still do
		sort(scan.static, part, boxOf(part))
	end
	-- A sign is one thing: an end of it hanging over a recess is relief with the rest of it.
	local signs: { [any]: boolean } = {}
	for _, found in scan.static do
		if found.part.Parent:HasTag("SignCircuit") then
			signs[found.part.Parent] = true
		end
	end
	for i = #scan.deep, 1, -1 do
		local found = scan.deep[i]
		if signs[found.part.Parent] then
			table.insert(scan.static, table.remove(scan.deep, i))
		end
	end
	for _, found in scan.deep do
		if found.open and square(found.part) and exposed(at, found.box) then
			table.insert(scan.open, found)
		end
	end
	for _, group in groups do
		local box = swept(group)
		if box then
			sort(scan.movers, group, box)
		end
	end
	return scan
end

local function centre(box: Box)
	return V.new((box.min[1] + box.max[1]) / 2, (box.min[2] + box.max[2]) / 2, (box.min[3] + box.max[3]) / 2),
		V.new(box.max[1] - box.min[1], box.max[2] - box.min[2], box.max[3] - box.min[3])
end

-- The moving groups that have no tagged box over what they sweep.
function Relief.uncovered(model: any, scan: Scan): { Found }
	local boxes = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Name == "swept relief" and item:HasTag(Relief.tag) then
			table.insert(boxes, item)
		end
	end
	local missing = {}
	for _, found in scan.movers do
		local at, size = centre(found.box)
		local covered = false
		for _, item in boxes do
			if (item.CFrame.Position - at).Magnitude < 0.05 and (item.Size - size).Magnitude < 0.05 then
				covered = true
				break
			end
		end
		if not covered then
			table.insert(missing, found)
		end
	end
	return missing
end

-- The parts of a found thing: itself, or those of a moving group.
local function pieces(item: any): { any }
	if item:IsA("BasePart") then
		return { item }
	end
	local parts = {}
	for _, part in item:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			table.insert(parts, part)
		end
	end
	return parts
end

-- Deep pieces the bake did not mark for the client to hide.
function Relief.unmarked(scan: Scan): { any }
	local missing = {}
	for _, found in scan.deep do
		for _, part in pieces(found.part) do
			if not part:HasTag(Relief.deepTag) then
				table.insert(missing, part)
			end
		end
	end
	return missing
end

-- Tags the relief of a built model and boxes what the moving pieces sweep.
function Relief.apply(model: any): Scan
	local scan = Relief.scan(model)
	for _, found in scan.static do
		found.part:AddTag(Relief.tag)
	end
	for _, found in scan.deep do
		for _, part in pieces(found.part) do
			part:AddTag(Relief.deepTag)
		end
	end
	if #scan.movers > 0 then
		local folder = r.Instance.new("Folder") :: any
		folder.Name = "Relief"
		for _, found in scan.movers do
			local part = r.Instance.new("Part") :: any
			part.Name = "swept relief"
			part.CFrame = r.CFrame.new((centre(found.box)))
			part.Size = select(2, centre(found.box))
			part.Transparency = 1
			part.Anchored, part.Locked = true, true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part:AddTag(Relief.tag)
			part.Parent = folder
		end
		folder.Parent = model
	end
	return scan
end

return Relief
