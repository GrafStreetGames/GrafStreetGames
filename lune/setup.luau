-- One-time setup for a clone. Usage: lune run setup
local fs = require("@lune/fs")
local process = require("@lune/process")

local HOOK = [[#!/bin/sh
# Installed by `lune run setup`: main only changes through pull requests.
if [ "$(git symbolic-ref --short -q HEAD)" = "main" ]; then
	echo "Don't commit on main. Start a worktree: lune run worktree <lane> <short-name>" >&2
	exit 1
fi
]]

local gitDirectory = process.exec("git", { "rev-parse", "--path-format=absolute", "--git-common-dir" })
assert(gitDirectory.ok, "run this inside the repo")
local hookPath = gitDirectory.stdout:gsub("%s+$", "") .. "/hooks/pre-commit"

if fs.isFile(hookPath) and fs.readFile(hookPath) ~= HOOK then
	print(`Left your existing hook alone: {hookPath}`)
else
	fs.writeFile(hookPath, HOOK)
	if process.os ~= "windows" then
		process.exec("chmod", { "+x", hookPath })
	end
	print("Installed the hook that blocks commits on main.")
end

local lfs = process.exec("git", { "lfs", "install", "--local" })
print(
	if lfs.ok
		then "Git LFS is on."
		else "Git LFS is missing: install it from https://git-lfs.com and run this again."
)

local plugin = process.exec("rojo", { "plugin", "install" })
print(
	if plugin.ok then "Installed the Rojo Studio plugin. Restart Studio." else `Rojo plugin: {plugin.stderr}`
)
