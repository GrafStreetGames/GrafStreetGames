--!strict
-- Writes the baked curved city as one line per part for sight.py and sun.py: centre and rotation (12), size (3),
-- colour (3), transparency, glow, solid, wedge. Usage: lune run tools/sweep/measure/export
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local lines = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	local model = r.deserializeModel(fs.readFile(`assets/maps/sweep/{name}.rbxm`))[1] :: any
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") or (p.Transparency > 0.96 and not p.CanCollide) then
			continue
		end
		local v = { p.CFrame:GetComponents() }
		local s, c = p.Size, p.Color
		for _, n in { s.X, s.Y, s.Z, c.R, c.G, c.B, p.Transparency } do
			table.insert(v, n)
		end
		table.insert(v, if tostring(p.Material):find("Neon") then 1 else 0)
		table.insert(v, if p.CanCollide then 1 else 0)
		table.insert(v, if p.ClassName == "WedgePart" then 1 else 0)
		for i, n in v do
			v[i] = math.round(n * 10000) / 10000
		end
		table.insert(lines, table.concat(v, ","))
	end
end
if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/sweep.csv", table.concat(lines, "\n"))
print(`build/sweep.csv: {#lines} parts`)
