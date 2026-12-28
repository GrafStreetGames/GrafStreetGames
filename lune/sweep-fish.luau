-- The holographic fish against the curved city: the same checks test-city runs on the old one, on the three baked
-- files as one map, without the dive (Rime keeps to its ring there). Usage: lune run sweep-fish [folder of Plaza.rbxm, Avenue.rbxm and Points.rbxm]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Fish = require("../tools/city/check/Fish")
local Space = require("../tools/city/check/Space")

local folder = process.args[1] or "assets/maps/sweep"
local parts: { Space.Part } = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	local model = (roblox.deserializeModel(fs.readFile(`{folder}/{name}.rbxm`)) :: any)[1]
	for _, part in Space.read(model) do
		table.insert(parts, part)
	end
end

local failures = 0
for _, result in Fish(parts, true) do
	print(`{if result.ok then "ok  " else "FAIL"} {result.name}: {result.detail}`)
	if not result.ok then
		failures += 1
	end
end
if failures > 0 then
	process.exit(1)
end
