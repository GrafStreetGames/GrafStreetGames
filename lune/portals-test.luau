-- Builds this worktree's place with the portal test map added. Usage: lune run portals-test
local fs = require("@lune/fs")
local process = require("@lune/process")

local name = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", ""):match("([^/]+)$") :: string
local output = `build/{name}.rbxl`
if not fs.isDir("build") then
	fs.writeDir("build")
end
if
	not process.exec(
		"rojo",
		{ "build", "portals-test.project.json", "--output", output },
		{ stdio = "forward" }
	).ok
then
	process.exit(1)
end
