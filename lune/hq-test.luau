-- Builds the test place of the headquarters kit (build/<worktree>-hq-test.rbxl), prints what each room costs and
-- checks it: no eye in the hall sees every way in, and no two faces lie in one plane. Usage: lune run hq-test
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Flicker = require("../tools/city/check/Flicker")
local Sight = require("../tests/hq/Sight")
local Space = require("../tools/city/check/Space")
local Stage = require("../tests/hq/Stage")

local stage, builds = Stage()
local failed = false
for _, b in builds do
	print(
		`{b.name}: lobby {b.lobby.parts} parts {b.lobby.lights} lights, floor {b.floor.parts} parts {b.floor.lights} lights`
	)
	local seen = Sight(b)
	print(`  lobby: {#b.lobby.ways} ways in; the best single eye sees {seen.most} of them ({seen.where})`)
	if seen.most >= #b.lobby.ways then
		failed = true
	end
	-- Turned buildings are not along the world's axes, which is all the flicker check reads.
	if b.frame.RightVector.X > 0.999 then
		for _, result in Flicker(Space.read(b.unit)) do
			print(`  {if result.ok then "ok" else "FAIL"} {result.name}: {result.detail}`)
			failed = failed or not result.ok
		end
	end
end

if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/hq-stage.rbxm", roblox.serializeModel({ stage }))
assert(process.exec("lune", { "run", "place", "hq-test.project.json" }, { stdio = "forward" }).ok)
if failed then
	process.exit(1)
end
