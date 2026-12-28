-- GetService throws inside a simulation callback, so src/simulation takes its
-- services at the top of each module, never inside a function.
-- Usage: lune run test-services
local fs = require("@lune/fs")
local process = require("@lune/process")

local failed, files = 0, 0
local function scan(path: string)
	if fs.isDir(path) then
		for _, name in fs.readDir(path) do
			scan(`{path}/{name}`)
		end
	elseif path:match("%.luau$") then
		files += 1
		for number, line in string.split(fs.readFile(path), "\n") do
			-- StyLua indents everything inside a function, so indented means inside.
			if line:match("^%s+.*GetService%(") then
				failed += 1
				print(`{path}:{number}: GetService inside a block; move it to the top of the module`)
			end
		end
	end
end
scan("src/simulation")

print(`{files} simulation files, {failed} late GetService calls`)
if failed > 0 or files == 0 then
	process.exit(1)
end
