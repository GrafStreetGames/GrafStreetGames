-- Live-syncs this worktree into Studio on its own port, so several worktrees can run at once.
-- Usage: lune run serve [project] [port]. The project is a file, or its name without ".project.json" (old-city).
local fs = require("@lune/fs")
local process = require("@lune/process")

local name = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", ""):match("([^/]+)$") :: string
local hash = 0
for index = 1, #name do
	hash = (hash * 31 + name:byte(index)) % 1000
end
local port = tostring(35000 + hash)
local arguments = { "serve" }
for _, argument in process.args do
	if argument:match("%.project%.json$") then
		table.insert(arguments, argument)
	elseif fs.isFile(`{argument}.project.json`) then
		table.insert(arguments, `{argument}.project.json`)
	else
		port = argument
	end
end
table.insert(arguments, "--port")
table.insert(arguments, port)

print(`{name}: in Studio's Rojo plugin, connect to localhost, port {port}`)
process.exit(process.exec("rojo", arguments, { stdio = "forward" }).code)
