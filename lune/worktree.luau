-- Starts a task in its own worktree and branch, from the latest origin/main.
-- Usage: lune run worktree <lane> <short-name>     e.g. lune run worktree portals placement
--        lune run worktree done <lane> <short-name>   (after the PR is merged)
local process = require("@lune/process")

local LANES = { "movement", "portals", "combat", "world", "infra" }

local function git(...: string): string
	local result = process.exec("git", { ... })
	if not result.ok then
		print(result.stderr)
		process.exit(1)
	end
	return (result.stdout:gsub("%s+$", ""))
end

local arguments = table.clone(process.args)
local finishing = arguments[1] == "done"
if finishing then
	table.remove(arguments, 1)
end

local lane, name = arguments[1], arguments[2]
if not table.find(LANES, lane) or not name or not name:match("^[a-z0-9][a-z0-9%-]*$") then
	print(`Usage: lune run worktree [done] <{table.concat(LANES, "|")}> <short-name>`)
	print("Names use lowercase letters, numbers and dashes.")
	process.exit(1)
end

-- Always relative to the main clone, even when run from inside another worktree.
local root = git("rev-parse", "--path-format=absolute", "--git-common-dir"):gsub("/%.git$", "")
local path = `{root}/.worktrees/{lane}-{name}`
local branch = `{lane}/{name}`

if finishing then
	local here = tostring(process.cwd):gsub("\\", "/"):gsub("/+$", "") .. "/"
	if here:lower():sub(1, #path + 1) == path:lower() .. "/" then
		print(`Run this from the main clone, not from inside the worktree:\n\n  cd "{root}"`)
		process.exit(1)
	end
	-- No --force: git refuses if there is uncommitted work, which is what we want.
	git("worktree", "remove", path)
	print(
		`Removed {path}. The branch {branch} still exists: delete it with "git branch -D {branch}" once merged.`
	)
else
	git("fetch", "origin", "main")
	git("worktree", "add", "--no-track", "-b", branch, path, "origin/main")
	print(`Ready on branch {branch}:\n\n  cd "{path}"\n  claude\n\nThen: lune run place, and lune run serve.`)
end
