--!strict
-- Checks the baked curved city. Usage: lune run sweep-check. A team's file that does not exist is skipped.
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")

local BreakCheck = require("../tools/sweep/breakable/check")
local Check = require("../tools/sweep/check")
local Layout = require("../tools/sweep/layout")
local checkPads = require("../tools/city/check/Pads")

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
-- The form of the bent pads, the same rules as on the live map (see map-check).
for _, model in models do
	checkPads(model, function(part, message)
		table.insert(failures, `{message} ({part:GetFullName()})`)
	end)
end
local breaking, told = BreakCheck.run(models, Layout)
table.move(breaking, 1, #breaking, #failures + 1, failures)
table.move(told, 1, #told, #notes + 1, notes)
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
