--!strict
-- What blocks the view at eye height, and the long lines, for plan.py. Usage: lune run tools/sweep/measure/plan
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local Views = require("../views")

local models = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	table.insert(models, r.deserializeModel(fs.readFile(`assets/maps/sweep/{name}.rbxm`))[1] :: any)
end
local field = Views.field(models, 32.5)
local lines = {}
for _, s in field.shapes do
	table.insert(
		lines,
		"s," .. s.x0 .. "," .. s.z0 .. "," .. s.x1 .. "," .. s.z1 .. "," .. table.concat(s.planes, ",")
	)
end
for _, s in Views.sample(field, 104, 163, 16.5, 1) do
	for degrees = 0, 359 do
		local length = Views.reach(field, s.x, s.z, degrees)
		if length > 300 then
			table.insert(lines, `l,{s.x},{s.z},{degrees},{length}`)
		end
	end
end
fs.writeFile("build/plan.csv", table.concat(lines, "\n"))
