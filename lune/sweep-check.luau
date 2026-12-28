--!strict
-- Checks the baked curved city. Usage: lune run sweep-check. A team's file that does not exist is skipped.
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")

local Check = require("../tools/sweep/check")

local models = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	local path = `assets/maps/sweep/{name}.rbxm`
	if fs.isFile(path) then
		table.insert(models, r.deserializeModel(fs.readFile(path))[1])
	else
		print(`{path} is missing: skipped`)
	end
end
if #models == 0 then
	return
end
local failures, notes = Check.run(models)
for _, note in notes do
	print(note)
end
for i, failure in failures do
	if i > 40 then
		print(`... and {#failures - 40} more`)
		break
	end
	print("FAILED " .. failure)
end
if #failures > 0 then
	process.exit(1)
end
print("The curved city passes.")
