-- Builds build/tower-city.rbxl: the city with TESSUM taken apart into bands and shards, ready to be brought down.
-- The committed map is not changed. Usage: lune run tower-place
local Tower = require("../tools/destruction/tower")
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local OUTPUT = "build/tower-city.rbxl"
if not fs.isDir("build") then
	fs.writeDir("build")
end
local built = process.exec(
	"rojo",
	{ "build", "tower-test.project.json", "--output", OUTPUT },
	{ stdio = "forward" }
)
assert(built.ok, "rojo build failed")
local game = roblox.deserializePlace(fs.readFile(OUTPUT))
local _, counts = Tower.build(game:GetService("Workspace"):FindFirstChild("City"))
fs.writeFile(OUTPUT, roblox.serializePlace(game))
print(
	`wrote {OUTPUT}: {counts.shards} shards of {counts.parts} parts ({counts.bits} too small to be solid), {counts.crushed} parts crushed`
)
