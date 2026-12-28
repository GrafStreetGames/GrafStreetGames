-- default.project.json (the curved city, the default map), sweep.project.json (the same, under the name three branches
-- still use) and old-city.project.json share everything but the map and its fill light. This fails when they drift.
-- Usage: lune run project-check
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local function read(name: string): any
	return serde.decode("json", fs.readFile(`{name}.project.json`))
end

local differences = {}
local function compare(a: any, b: any, at: string, other: string)
	if type(a) == "table" and type(b) == "table" then
		local keys = {}
		for key in a do
			keys[key] = true
		end
		for key in b do
			keys[key] = true
		end
		for key in keys do
			compare(a[key], b[key], if at == "" then tostring(key) else `{at}.{key}`, other)
		end
	elseif a ~= b then
		table.insert(differences, `default and {other} differ at {at}`)
	end
end

local default, sweep, old = read("default"), read("sweep"), read("old-city")
sweep.name = default.name
compare(default, sweep, "", "sweep")

-- What may differ from the old city.
for _, project in { default, old } do
	local workspace, lighting = project.tree.Workspace, project.tree.Lighting["$properties"]
	workspace.City = nil
	workspace["$attributes"] = nil
	lighting.Ambient = nil
	lighting.OutdoorAmbient = nil
end
compare(default, old, "", "old-city")

if #differences > 0 then
	table.sort(differences)
	print(table.concat(differences, "\n"))
	print("Make the same change in the other project files.")
	process.exit(1)
end
print("The project files agree.")
