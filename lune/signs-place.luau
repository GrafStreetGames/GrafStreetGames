-- Builds the test place for living signs and rails: build/<worktree>-signs-test.rbxl. Usage: lune run signs-place
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Stage = require("../tests/signs/Stage")

if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/signs-stage.rbxm", roblox.serializeModel({ (Stage()) }))
assert(process.exec("lune", { "run", "place", "signs-test.project.json" }, { stdio = "forward" }).ok)
