-- Builds this worktree's own place file, named after the worktree so Studio windows are easy to tell apart.
-- Usage: lune run place
local fs = require("@lune/fs")
local process = require("@lune/process")

local name = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", ""):match("([^/]+)$") :: string
local output = `build/{name}.rbxl`
if not fs.isDir("build") then
	fs.writeDir("build")
end
if not process.exec("rojo", { "build", "--output", output }, { stdio = "forward" }).ok then
	print("If Studio has this place open, close it first.")
	process.exit(1)
end
print(`Open {output} in Studio, then run: lune run serve`)
