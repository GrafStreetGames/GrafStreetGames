--!strict
-- Checks the baked city: nothing floats and no rail ends in mid-air. Usage: lune run test-connected [model] [--all]
-- Parts touch when they are within TOUCH studs. Everything must lead to the ground through parts that touch.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local TOUCH = 0.05
local PANEL_GAP = 0.3 -- a lit sheet is painted on whatever lies this close behind it
local CELL = 12
local SHOWN = 40
local END = 0.35 -- how much of a bar counts as its end

-- The only thing that needs no support: the large floor of the lower city.
local GROUND = "Street/LowerCity"
-- On purpose only: things that fly, drive or are not solid at all.
local FREE_GROUPS =
	{ "^Vehicle %d+$", "^Spark ", "^Train$", "^Parked$", "^Clouds$", "^Veil$", "^Backdrop$", "^Mirror$" }
-- Pictures thrown into the air by a projector: light, not things.
local FREE_SHEETS = { ["Signs/Projection"] = true, ["Signs/Machine"] = true, ["Signs/Skyline"] = true }
local FREE_NAMES = { Light = true, Haze = true, Rain = true, Cloud = true, Beam = true, RailBlock = true }

type Vector = { number }
type Item = {
	name: string,
	group: string,
	centre: Vector,
	half: Vector,
	axes: { Vector },
	reach: Vector, -- half size of the upright box around it
	panel: boolean,
	sheet: boolean, -- a panel without a board of its own
	parent: number,
}

local path, showAll = "assets/maps/CityLook.rbxm", false
for _, argument in process.args do
	if argument == "--all" then
		showAll = true
	else
		path = argument
	end
end

local function dot(a: Vector, b: Vector): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function vector(value: any): Vector
	return { value.X, value.Y, value.Z }
end

local items: { Item } = {}
local function isFree(group: string): boolean
	for _, pattern in FREE_GROUPS do
		if group:match(pattern) then
			return true
		end
	end
	return false
end

for _, unit in (roblox.deserializeModel(fs.readFile(path)) :: any)[1]:GetChildren() do
	for _, folder in unit:GetChildren() do
		if isFree(folder.Name) then
			continue
		end
		for _, part in folder:GetDescendants() do
			if not part:IsA("BasePart") or FREE_NAMES[part.Name] then
				continue
			end
			local frame, half = part.CFrame, vector(part.Size / 2)
			local axes = { vector(frame.RightVector), vector(frame.UpVector), vector(-frame.LookVector) }
			local reach = {}
			for axis = 1, 3 do
				reach[axis] = math.abs(axes[1][axis]) * half[1]
					+ math.abs(axes[2][axis]) * half[2]
					+ math.abs(axes[3][axis]) * half[3]
			end
			table.insert(items, {
				name = part.Name,
				group = `{unit.Name}/{folder.Name}`,
				centre = vector(frame.Position),
				half = half,
				axes = axes,
				reach = reach,
				panel = part.Name == "Panel",
				sheet = part.Name == "Panel" and part.Transparency == 1,
				parent = 0,
			})
		end
	end
end

-- Separating axis test for two boxes, each grown by half the gap.
local function touches(a: Item, b: Item, gap: number): boolean
	local between = { b.centre[1] - a.centre[1], b.centre[2] - a.centre[2], b.centre[3] - a.centre[3] }
	for axis = 1, 3 do
		if math.abs(between[axis]) > a.reach[axis] + b.reach[axis] + gap then
			return false
		end
	end
	local function apart(line: Vector): boolean
		local size = math.sqrt(dot(line, line))
		if size < 1e-4 then
			return false
		end
		local reach = gap * size
		for axis = 1, 3 do
			reach += a.half[axis] * math.abs(dot(a.axes[axis], line)) + b.half[axis] * math.abs(
				dot(b.axes[axis], line)
			)
		end
		return math.abs(dot(between, line)) > reach + 1e-4
	end
	for axis = 1, 3 do
		if apart(a.axes[axis]) or apart(b.axes[axis]) then
			return false
		end
	end
	for one = 1, 3 do
		for two = 1, 3 do
			local p, q = a.axes[one], b.axes[two]
			if apart({ p[2] * q[3] - p[3] * q[2], p[3] * q[1] - p[1] * q[3], p[1] * q[2] - p[2] * q[1] }) then
				return false
			end
		end
	end
	return true
end

-- Grid of cells; very large parts are kept apart, or they would fill thousands of cells.
local cells: { [string]: { number } } = {}
local large: { number } = {}
local function range(item: Item, axis: number, gap: number): (number, number)
	return (item.centre[axis] - item.reach[axis] - gap) // CELL,
		(item.centre[axis] + item.reach[axis] + gap) // CELL
end
local function eachCell(item: Item, gap: number, visit: (string) -> ())
	local x1, x2 = range(item, 1, gap)
	local y1, y2 = range(item, 2, gap)
	local z1, z2 = range(item, 3, gap)
	for x = x1, x2 do
		for y = y1, y2 do
			for z = z1, z2 do
				visit(`{x},{y},{z}`)
			end
		end
	end
end
for index, item in items do
	if
		item.reach[1] * item.reach[2] * item.reach[3] > 40000
		or math.max(item.reach[1], item.reach[3]) > 150
	then
		table.insert(large, index)
	else
		eachCell(item, 0, function(key)
			local list = cells[key] or {}
			table.insert(list, index)
			cells[key] = list
		end)
	end
end

local function near(item: Item, gap: number, visit: (number) -> boolean?)
	local seen: { [number]: boolean } = {}
	for _, index in large do
		if visit(index) then
			return
		end
	end
	local done = false
	eachCell(item, gap, function(key)
		if done then
			return
		end
		for _, index in cells[key] or {} do
			if not seen[index] then
				seen[index] = true
				if visit(index) then
					done = true
					return
				end
			end
		end
	end)
end

local function root(index: number): number
	while items[index].parent ~= 0 do
		index = items[index].parent
	end
	return index
end

local ground = 0
for index, item in items do
	if item.group == GROUND and item.half[1] * item.half[3] > 1000 then
		if ground == 0 then
			ground = index
		else
			items[root(index)].parent = root(ground)
		end
	end
end
assert(ground > 0, `{path}: no ground found`)

for index, item in items do
	if item.panel then
		continue -- a sheet holds nothing up
	end
	near(item, TOUCH, function(other)
		if other ~= index and not items[other].panel then
			local a, b = root(index), root(other)
			if a ~= b and touches(item, items[other], TOUCH) then
				items[b].parent = a
			end
		end
		return nil
	end)
end

local function describe(item: Item): string
	local c, h = item.centre, item.half
	return string.format(
		"%s %s at %.1f, %.1f, %.1f size %.2f x %.2f x %.2f",
		item.group,
		item.name,
		c[1],
		c[2],
		c[3],
		h[1] * 2,
		h[2] * 2,
		h[3] * 2
	)
end

local base = root(ground)
local loose: { [number]: { number } } = {}
local clusters: { number } = {}
local looseParts, loosePanels = 0, 0
for index, item in items do
	if item.panel then
		local held = false
		near(item, PANEL_GAP, function(other)
			held = not items[other].panel and root(other) == base and touches(item, items[other], PANEL_GAP)
			return held
		end)
		if held or FREE_SHEETS[item.group] and item.sheet then
			continue
		end
		loosePanels += 1
	elseif root(index) == base then
		continue
	end
	looseParts += 1
	local top = root(index)
	if not loose[top] then
		loose[top] = {}
		table.insert(clusters, top)
	end
	table.insert(loose[top], index)
end

-- Ends of long thin bars. Parts named "Rail" or "Cable" must be held at both ends; the others are only counted.
local openRails: { string } = {}
local openOthers: { string } = {}
local openBars: { [string]: number } = {}
local openCount, railCount = 0, 0
for index, item in items do
	local long = 1
	for axis = 2, 3 do
		if item.half[axis] > item.half[long] then
			long = axis
		end
	end
	local thick = math.max(item.half[long % 3 + 1], item.half[(long + 1) % 3 + 1])
	local isRail = item.name == "Rail" or item.name == "Cable"
	railCount += if isRail then 1 else 0
	if item.panel or item.name == "Glow" or not isRail and (thick > 0.6 or item.half[long] < thick * 4) then
		continue
	end
	for _, side in { -1, 1 } do
		local tip = table.clone(item)
		tip.centre, tip.half, tip.reach = {}, table.clone(item.half), {}
		tip.half[long] = END / 2
		for axis = 1, 3 do
			tip.centre[axis] = item.centre[axis] + side * (item.half[long] - END / 2) * item.axes[long][axis]
			tip.reach[axis] = 0
			for own = 1, 3 do
				tip.reach[axis] += math.abs(item.axes[own][axis]) * tip.half[own]
			end
		end
		local held = false
		near(tip, TOUCH, function(other)
			held = other ~= index and not items[other].panel and touches(tip, items[other], TOUCH)
			return held
		end)
		if not held then
			if isRail then
				table.insert(openRails, describe(item))
			else
				openCount += 1
				table.insert(openOthers, describe(item))
				openBars[item.group] = (openBars[item.group] or 0) + 1
			end
		end
	end
end

table.sort(clusters, function(a, b)
	return #loose[a] > #loose[b]
end)
print(`{path}: {#items} parts checked`)
print(`Loose: {looseParts} parts in {#clusters} groups, {loosePanels} of them lit sheets`)
local perGroup: { [string]: number } = {}
for index, top in clusters do
	if showAll or index <= SHOWN then
		print(`  {#loose[top]} x {describe(items[loose[top][1]])}`)
	end
	for _, member in loose[top] do
		perGroup[items[member].group] = (perGroup[items[member].group] or 0) + 1
	end
end
for group, count in perGroup do
	print(`  = {group}: {count}`)
end
print(`Rails: {railCount} pieces, {#openRails} ends touch nothing`)
for index, text in openRails do
	if showAll or index <= SHOWN then
		print(`  {text}`)
	end
end
print(`Other thin bars with a free end (for information): {openCount}`)
if showAll then
	for group, count in openBars do
		print(`  = {group}: {count}`)
	end
	for _, text in openOthers do
		print(`  {text}`)
	end
end
if looseParts > 0 or #openRails > 0 then
	print("FAILED")
	process.exit(1)
end
print("Everything is connected.")
