-- Checks a baked map against the destruction tagging contract. Usage: lune run destruction-check [file.rbxm|rbxl]
local Check = require("../tools/destruction/check")
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local path = process.args[1] or "assets/maps/City.rbxm"
local bytes = fs.readFile(path)
local roots = if path:match("%.rbxlx?$")
	then roblox.deserializePlace(bytes):GetChildren()
	else roblox.deserializeModel(bytes)
local problems, structures, panes = Check.run(roots)
for i, problem in problems do
	if i <= 40 then
		print(problem)
	end
end
print(`{path}: {structures} structures, {panes} panes, {#problems} problems`)
if #problems > 0 then
	process.exit(1)
end
