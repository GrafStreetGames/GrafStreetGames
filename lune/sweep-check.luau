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
-- A neon sign is one electrical unit: any part of it can be shot, and everything that shines in it goes dark.
local Names = require("../src/shared/Signs/Names")
local circuits, ids = 0, {}
for _, model in models do
	for _, circuit in model:GetDescendants() do
		-- The signs under the streets are the old city's (lune run test-signs).
		if not circuit:HasTag(Names.circuitTag) or circuit:GetAttribute(Names.centre).Y < 27 then
			continue
		end
		circuits += 1
		local id = circuit:GetAttribute(Names.id)
		if ids[id] then
			table.insert(failures, `two signs are {id}`)
		end
		ids[id] = true
		local parts = 0
		for _, item in circuit:GetDescendants() do
			if item:IsA("BasePart") then
				parts += 1
				if not item.CanQuery or item:GetAttribute("Mat") ~= "sign" then
					table.insert(failures, `a shot passes through part of {id} ({item:GetFullName()})`)
				end
			end
			local shines = item:IsA("Light") or item:IsA("BasePart") and item.Material.Name == "Neon"
			if shines and (not item:HasTag(Names.glowTag) or item:GetAttribute(Names.id) ~= id) then
				table.insert(failures, `part of {id} stays lit when it is shot ({item:GetFullName()})`)
			end
		end
		if parts ~= circuit:GetAttribute(Names.parts) then
			table.insert(failures, `{id} has {parts} parts, not the number it says`)
		end
	end
end
table.insert(notes, `{circuits} neon signs above ground, each one electrical unit`)
if circuits == 0 then
	table.insert(failures, "the curved city has no sign circuits")
end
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
