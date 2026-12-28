-- Builds this worktree's own place file, named after the worktree so Studio windows are easy to tell apart.
-- Usage: lune run place [project]
-- With another project, such as old-city (or example.project.json), its name is added: build/<worktree>-old-city.rbxl
local fs = require("@lune/fs")
local process = require("@lune/process")

local name = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", ""):match("([^/]+)$") :: string
local project = process.args[1]
if project and fs.isFile(`{project}.project.json`) then
	project ..= ".project.json"
end
if project then
	name ..= "-" .. ((project:match("([^/\\]+)%.project%.json$") or project) :: string)
end
local output = `build/{name}.rbxl`
if not fs.isDir("build") then
	fs.writeDir("build")
end
local arguments = { "build", "--output", output }
if project then
	table.insert(arguments, 2, project)
end
if not process.exec("rojo", arguments, { stdio = "forward" }).ok then
	print("If Studio has this place open, close it first.")
	process.exit(1)
end
local serve = if project then `lune run serve {project}` else "lune run serve"
print(`Open {output} in Studio, then run: {serve}`)
