-- Live-syncs this worktree into Studio on its own port, so several worktrees can run at once.
-- Usage: lune run serve [port]
local process = require("@lune/process")

local name = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", ""):match("([^/]+)$") :: string
local hash = 0
for index = 1, #name do
	hash = (hash * 31 + name:byte(index)) % 1000
end
local port = process.args[1] or tostring(35000 + hash)

print(`{name}: in Studio's Rojo plugin, connect to localhost, port {port}`)
process.exit(process.exec("rojo", { "serve", "--port", port }, { stdio = "forward" }).code)
