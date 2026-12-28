--!strict
-- Finds clipping in the baked map without Studio. Usage: lune run clip-check [file] [--all]
--   flicker   faces of two parts in one plane that look different
--   stuck     props, signs, lamps and people inside walls, floors or each other
--   floating  parts that touch nothing
--   gaps      slots one can see through between two decks
--   holes     open deck edges, more than 3 studs of air beside them, that the design does not list
--   moving    moving groups, people and shuttles whose path goes through something
-- Writes build/clip.json (every finding, with a place to look from). Exits 1 on flicker, gaps or holes.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Clip = require("../tools/city/check/Clip")

local path, all = "assets/maps/City.rbxm", false
for _, word in process.args do
	if word == "--all" then
		all = true
	else
		path = word
	end
end
local started = os.clock()
-- `sweep`: the curved city's three files checked as one map.
local model: any
if path == "sweep" then
	model = roblox.Instance.new("Model")
	for _, name in { "Plaza", "Avenue", "Points" } do
		for _, child in
			(roblox.deserializeModel(fs.readFile(`assets/maps/sweep/{name}.rbxm`)) :: any)[1]:GetChildren()
		do
			child.Parent = model
		end
	end
else
	model = (roblox.deserializeModel(fs.readFile(path)) :: any)[1]
end

local parts: { Clip.P } = {}
local groups: { Clip.Group } = {}
local function walk(item: any, unit: string, group: Clip.Group?)
	if item.ClassName == "Model" or item.ClassName == "Folder" then
		local name = item.Name
		local kind = if item:HasTag("CityWalker")
			then "walker"
			elseif item:HasTag("Shuttle") then "shuttle"
			elseif item:HasTag("CityMotion") then "motion"
			else nil
		if kind then
			local attributes = item:GetAttributes()
			attributes.Kind = kind
			group = {
				root = unit .. "/" .. name,
				attributes = attributes,
				pivot = item:GetAttribute("Pivot"),
				parts = {},
			}
			table.insert(groups, group :: Clip.Group)
		end
	end
	if item:IsA("BasePart") then
		local cf, size, colour = item.CFrame, item.Size, item.Color
		local p, r, u, l = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
		local shape = if item.ClassName == "Part" then item.Shape.Name else "Block"
		local made = Clip.make({
			at = { p.X, p.Y, p.Z },
			size = { size.X, size.Y, size.Z },
			r = { r.X, r.Y, r.Z },
			u = { u.X, u.Y, u.Z },
			b = { -l.X, -l.Y, -l.Z },
			wedge = item.ClassName == "WedgePart",
			round = shape == "Ball" or shape == "Cylinder",
			solid = item.CanCollide,
			clear = item.Transparency,
			look = `{math.floor(colour.R * 255 + 0.5)},{math.floor(colour.G * 255 + 0.5)},{math.floor(
				colour.B * 255 + 0.5
			)} {item.Material.Name}`,
			name = item.Name,
			unit = unit,
			owner = group,
		})
		table.insert(parts, made)
		if group then
			table.insert(group.parts, made)
		end
	end
	for _, child in item:GetChildren() do
		walk(child, unit, group)
	end
end
for _, unit in model:GetChildren() do
	walk(unit, unit.Name, nil)
end

-- Where a name is written in the generators, so that a finding leads to its line.
local sources: { [string]: { string } } = {}
local function read(folder: string)
	for _, entry in fs.readDir(folder) do
		local file = `{folder}/{entry}`
		if fs.isDir(file) then
			if entry ~= "check" then
				read(file)
			end
		elseif entry:match("%.luau$") then
			sources[file] = string.split(fs.readFile(file), "\n")
		end
	end
end
read("tools/city")
if path == "sweep" then
	read("tools/sweep")
end
local function line(unit: string, name: string): string
	local word = `"{name}"`
	local found = {}
	for file, lines in sources do
		for index, text in lines do
			if string.find(text, word, 1, true) then
				table.insert(found, {
					file = file,
					index = index,
					own = string.find(file, "/" .. unit .. "/", 1, true) ~= nil,
				})
			end
		end
	end
	table.sort(found, function(a, b)
		if a.own ~= b.own then
			return a.own
		end
		return if a.file == b.file then a.index < b.index else a.file < b.file
	end)
	local first = found[1]
	return if first
		then `{string.gsub(first.file, "tools/city/", "")}:{first.index}{if #found > 1 then "+" else ""}`
		else "?"
end

local results: { [string]: { Clip.Finding } } = {}
local times = {}
local function run(name: string, make: () -> { Clip.Finding })
	local before = os.clock()
	results[name] = make()
	table.insert(times, string.format("%s %.1f s", name, os.clock() - before))
end
run("flicker", function()
	return Clip.flicker(parts)
end)
run("stuck", function()
	return Clip.stuck(parts)
end)
run("floating", function()
	return Clip.floating(parts)
end)
run("gaps", function()
	local found = {}
	for _, level in { -24, -8, 0, 28, 36, 40 } do
		for _, item in Clip.gaps(parts, level) do
			table.insert(found, item)
		end
	end
	return found
end)
run("holes", function()
	local found = {}
	for _, level in { -24, -8, 0, 28, 36, 40 } do
		for _, item in Clip.holes(parts, level) do
			table.insert(found, item)
		end
	end
	return found
end)
local unknown: { string } = {}
run("moving", function()
	local found, missed = Clip.moving(parts, groups)
	unknown = missed
	return found
end)

-- Findings of the curved city that were looked at and are nothing one can see or reach.
local proven: { { kind: string, why: string, is: (Clip.Finding) -> boolean } } = {}
if path == "sweep" then
	local function far(f: Clip.Finding): number
		return math.sqrt(f.at[1] ^ 2 + f.at[3] ^ 2)
	end
	proven = {
		{
			kind = "flicker",
			why = "a part's underside resting on the street's slab",
			is = function(f)
				return f.out[2] < -0.99 and math.abs(f.at[2] - 28) < 0.05
			end,
		},
		{
			kind = "flicker",
			why = "an underside outside the closing wall of the under layer",
			is = function(f)
				return f.out[2] < -0.99 and f.at[2] < 28 and far(f) > 310
			end,
		},
		{
			kind = "floating",
			why = "skyline outside the edge of the map",
			is = function(f)
				return far(f) > 655
			end,
		},
		{
			kind = "holes",
			why = "a sealed room behind a window",
			is = function(f)
				return f.name == "room wall" or f.name == "room ceiling"
			end,
		},
		{
			kind = "holes",
			why = "the open inner edge of the raised walk, as designed",
			is = function(f)
				return f.name == "crescent top"
			end,
		},
		{
			kind = "holes",
			why = "under layer outside the closing wall",
			is = function(f)
				return f.at[2] < 20 and far(f) > 312
			end,
		},
		{
			kind = "gaps",
			why = "between sealed rooms behind windows",
			is = function(f)
				return f.name == "room wall" and string.find(f.other, "room wall", 1, true) ~= nil
			end,
		},
	}
	local dropped: { [string]: number } = {}
	for kind, list in results do
		local kept = {}
		for _, item in list do
			local why: string? = nil
			for _, rule in proven do
				if rule.kind == kind and rule.is(item) then
					why = `{kind}: {rule.why}`
					break
				end
			end
			if why then
				dropped[why] = (dropped[why] or 0) + 1
			else
				table.insert(kept, item)
			end
		end
		results[kind] = kept
	end
	for why, count in dropped do
		print(`not counted, {count} x {why}`)
	end
end

local out = {}
local summary = {}
for _, kind in { "flicker", "stuck", "floating", "gaps", "holes", "moving" } do
	local list = results[kind]
	table.sort(list, function(a, b)
		return a.area > b.area
	end)
	out[kind] = list
	local byKey: { [string]: { count: number, area: number, top: Clip.Finding } } = {}
	local order = {}
	for _, item in list do
		local id = `{item.unit}|{item.name}|{item.other}`
		local entry = byKey[id]
		if not entry then
			entry = { count = 0, area = 0, top = item }
			byKey[id] = entry
			table.insert(order, entry)
		end
		entry.count += 1
		entry.area += item.area
	end
	table.sort(order, function(a, b)
		return a.area > b.area
	end)
	table.insert(summary, `{kind} {#list} ({#order} kinds)`)
	print(`\n== {kind}: {#list} findings, {#order} kinds`)
	for index, entry in order do
		if index > 40 and not all then
			print(`  ... {#order - 40} more kinds (--all, or build/clip.json)`)
			break
		end
		local t = entry.top
		print(
			string.format(
				"  %8.1f %4dx %s/%s | %s | at %.1f %.1f %.1f | %s",
				entry.area,
				entry.count,
				t.unit,
				t.name,
				t.other,
				t.at[1],
				t.at[2],
				t.at[3],
				line(t.unit, t.name)
			)
		)
	end
end
local seen = {}
for _, why in unknown do
	if not seen[why] then
		seen[why] = true
		print("UNCHECKED: " .. why)
	end
end
if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/clip.json", serde.encode("json", out))
print(`\n{path}: {#parts} parts; {table.concat(summary, ", ")}`)
print(string.format("%.1f s (%s)", os.clock() - started, table.concat(times, ", ")))
if #results.flicker + #results.gaps + #results.holes > 0 then
	process.exit(1)
end
