--!strict
-- A sign that has fewer parts than its circuit says stays dark for good after a round (server/Signs/SignPower), so
-- every sign of every baked map must have exactly that many. Usage: lune run sign-check
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Names = require("../src/shared/Signs/Names")

local signs, failures = 0, {}
local function check(folder: string)
	for _, name in fs.readDir(folder) do
		local path = `{folder}/{name}`
		if fs.isDir(path) then
			check(path)
		elseif name:match("%.rbxm$") then
			for _, root in roblox.deserializeModel(fs.readFile(path)) do
				for _, circuit in (root :: any):GetDescendants() do
					if not circuit:HasTag(Names.circuitTag) then
						continue
					end
					signs += 1
					local parts = 0
					for _, item in circuit:GetDescendants() do
						if item:IsA("BasePart") then
							parts += 1
						end
					end
					local says = circuit:GetAttribute(Names.parts)
					if parts ~= says then
						table.insert(failures, `{path}: {circuit.Name} has {parts} parts, says {says}`)
					end
				end
			end
		end
	end
end
check("assets/maps")

for i, failure in failures do
	if i > 20 then
		print(`... and {#failures - 20} more`)
		break
	end
	print("FAILED " .. failure)
end
if signs == 0 or #failures > 0 then
	process.exit(1)
end
print(`{signs} signs, each with all its parts`)
