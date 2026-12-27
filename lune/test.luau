-- Runs tests/unit/<Name>.spec.luau against src/shared/<Name>.luau. Usage: lune run test
-- For pure modules only: anything that needs the engine is tested in Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ENVIRONMENT = { CFrame = roblox.CFrame, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3 }

local function load(path: string): any
	return luau.load(fs.readFile(path), { debugName = path, environment = ENVIRONMENT, injectGlobals = true })()
end

local failed, passed = 0, 0
for _, file in fs.readDir("tests/unit") do
	local name = file:match("^(.+)%.spec%.luau$")
	if not name then
		continue
	end
	for case, run in load(`tests/unit/{file}`)(load(`src/shared/{name}.luau`)) do
		local ok, problem = pcall(run)
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAILED {name}: {case}\n  {problem}`)
		end
	end
end

print(`{passed} passed, {failed} failed`)
if failed > 0 or passed == 0 then
	process.exit(1)
end
