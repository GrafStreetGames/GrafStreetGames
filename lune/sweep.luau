--!strict
-- Builds the curved city into assets/maps/sweep, one model per team. Usage: lune run sweep [plaza|avenue|points]
-- The old map (lune run city) is not touched. See docs/MAP_SWEEP.md.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Breakable = require("../tools/sweep/breakable")
local Budget = require("../tools/sweep/budget")
local Cyber = require("../tools/sweep/cyber")
local Geometry = require("../tools/city/geometry")
local Kit = require("../tools/city/kit")
local Layout = require("../tools/sweep/layout")
local PadField = require("../tools/sweep/parts/PadField")
local SignUnit = require("../tools/city/parts/SignUnit")
local Tidy = require("../tools/sweep/parts/Tidy")

local TEAMS = {
	{ name = "Plaza", own = "a", build = require("../tools/sweep/plaza") },
	{ name = "Avenue", own = "b", build = require("../tools/sweep/avenue") },
	{ name = "Points", own = "c", build = require("../tools/sweep/points") },
}
local FOLDER = "assets/maps/sweep/"

SignUnit.on = true

local wanted = process.args[1]
local models, built = {}, {}
for _, team in TEAMS do
	local path = `{FOLDER}{team.name}.rbxm`
	local model: any
	if wanted and wanted ~= team.name:lower() then
		if fs.isFile(path) then
			model = roblox.deserializeModel(fs.readFile(path))[1]
		end
	else
		model = roblox.Instance.new("Model") :: any
		model.Name = team.name
		local kit = Kit.new(`{team.name}_greybox`, model)
		team.build(kit, Layout.lots(team.own), Layout)
		Cyber.join(Kit.new(`{team.name}_cyber`, model), model, Layout, team.own)
		-- After the whole team and its fronts: the pads' plain fields are cut out of whatever stands there.
		PadField.clear(kit, model, Layout.pads())
		-- After that, so that no field cuts into a breakable piece; sweep-check finds it if the two meet.
		Breakable.join(model, Layout, team.own)
		table.insert(built, { name = team.name, model = model, path = path })
	end
	if model then
		table.insert(models, model)
	end
end
assert(#built > 0, `unknown team {wanted}`)

-- What the front kits put before a pad goes again.
local joined = {}
for _, model in models do
	local kit: any = nil
	for _, team in built do
		if team.model == model then
			kit = Kit.new(`{team.name}_cyber`, model)
		end
	end
	table.insert(joined, { model = model, k = kit })
end
Cyber.clearPads(joined)

-- Last, on the finished map: no two faces in one plane.
local written = {}
for _, team in built do
	table.insert(written, team.model)
end
print(`{Tidy.run(models, written)} faces moved apart`)

-- Free space in front of every portal pad, measured on the whole map.
local solids = {}
for _, model in models do
	for _, solid in
		Geometry.collect(model, function(p)
			return p.CanCollide
		end)
	do
		table.insert(solids, solid)
	end
end
local Check = require("../tools/sweep/check")
local index = Check.index(solids)
if not fs.isDir(FOLDER) then
	fs.writeDir(FOLDER)
end
for _, team in built do
	local count = 0
	for _, item in team.model:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
			if item:HasTag("PortalSurface") and item:GetAttribute("Moving") == false then
				item:SetAttribute("ClearDepth", Check.clearDepth(index, item, 60))
			end
		end
	end
	local signs = SignUnit.finish(team.model)
	fs.writeFile(team.path, roblox.serializeModel({ team.model }))
	local most = (Budget :: any)[team.name]
	print(`{team.path}: {count} parts of {most}, {signs} signs{if count > most then "  OVER BUDGET" else ""}`)
end
