--!strict
-- The wall-run practice lane: this worktree's scripts without the city, so the test range is built.
-- Usage: lune run wallrun_greybox
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")

if not fs.isDir("build") then
	fs.writeDir("build")
end
local output = "build/wallrun-feel.rbxl"
assert(process.exec("rojo", { "build", "--output", output }, { stdio = "forward" }).ok, "Rojo build failed")
local dm = r.deserializePlace(fs.readFile(output))
local city = dm.Workspace:FindFirstChild("CityLook")
if city then
	city:Destroy()
end
fs.writeFile(output, r.serializePlace(dm))
print(`Open {output} and play. The lane is to the right of the firing range.`)
