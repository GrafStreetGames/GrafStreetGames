-- Everything CI checks. Run it before every push. Usage: lune run check
local fs = require("@lune/fs")
local process = require("@lune/process")

local TYPES_URL = "https://luau-lsp.pages.dev/type-definitions/globalTypes.RobloxScriptSecurity.d.luau"
local TYPES_PATH = "build/globalTypes.d.luau"

if not fs.isDir("build") then
	fs.writeDir("build")
end
if not fs.isFile(TYPES_PATH) then
	local download = process.exec("curl", { "-sfL", "-o", TYPES_PATH, TYPES_URL })
	assert(download.ok, `could not download Roblox types from {TYPES_URL}`)
end

local STEPS = {
	{
		"format",
		"stylua",
		{ "--check", "src", "lune", "tests", "tools/destruction", "tools/city", "tools/sweep" },
	},
	{ "lint", "selene", { "src" } },
	{ "unit tests", "lune", { "run", "test" } },
	{ "weapon art", "lune", { "run", "tests/WeaponArt.luau" } },
	{ "portal placement", "lune", { "run", "tests/PortalPlacement.luau" } },
	{ "portal pads", "lune", { "run", "tests/PadPlacement.luau" } },
	{ "flat portals", "lune", { "run", "tests/FlatPortals.luau" } },
	{ "portal shots", "lune", { "run", "tests/PortalShots.luau" } },
	{ "rewind shots", "lune", { "run", "tests/RewindShots.luau" } },
	{ "remote motion", "lune", { "run", "tests/RemoteMotion.luau" } },
	{ "turned lifts", "lune", { "run", "tests/LiftTurned.luau" } },
	{ "three points", "lune", { "run", "tests/ThreePoints.luau" } },
	{ "destruction tests", "lune", { "run", "test-destruction" } },
	{ "breakable tests", "lune", { "run", "test-breakable" } },
	{ "strength tests", "lune", { "run", "test-strength" } },
	{ "rubble damage tests", "lune", { "run", "test-rubble-damage" } },
	{ "city", "lune", { "run", "test-city" } },
	{ "clip rules", "lune", { "run", "test-clip" } },
	{ "sky traffic", "lune", { "run", "test-sky" } },
	{ "map", "lune", { "run", "map-check" } },
	{ "wall relief rules", "lune", { "run", "test-relief" } },
	{ "curved city", "lune", { "run", "sweep-check" } },
	{ "sign parts", "lune", { "run", "sign-check" } },
	{ "fallen signs", "lune", { "run", "test-sign-fall" } },
	{ "curved city fish", "lune", { "run", "sweep-fish" } },
	{ "project files", "lune", { "run", "project-check" } },
	{ "destruction map contract", "lune", { "run", "destruction-check" } },
	{ "destruction contract tests", "lune", { "run", "test-destruction-check" } },
	{ "simulation services", "lune", { "run", "test-services" } },
	{ "signs and rails", "lune", { "run", "test-signs" } },
	{ "falling tower", "lune", { "run", "test-tower" } },
	{ "build", "rojo", { "build", "--output", "build/check.rbxl" } },
	{
		"build old city",
		"rojo",
		{ "build", "old-city.project.json", "--output", "build/check-old-city.rbxl" },
	},
	{ "sourcemap", "rojo", { "sourcemap", "--include-non-scripts", "--output", "sourcemap.json" } },
	{
		"types",
		"luau-lsp",
		{
			"analyze",
			"--platform=roblox",
			"--sourcemap=sourcemap.json",
			`--definitions=@roblox={TYPES_PATH}`,
			"src",
		},
	},
}

local function hasLuau(folder: string): boolean
	for _, entry in fs.readDir(folder) do
		local path = `{folder}/{entry}`
		if entry:match("%.luau$") or (fs.isDir(path) and hasLuau(path)) then
			return true
		end
	end
	return false
end

local failures = {}
for _, step in STEPS do
	local name, program, arguments = step[1] :: string, step[2] :: string, step[3] :: { string }
	if name == "types" and not hasLuau("src") then
		print("\n== types: skipped, src has no code yet") -- luau-lsp errors when given no files
		continue
	end
	print(`\n== {name}`)
	if not process.exec(program, arguments, { stdio = "forward" }).ok then
		table.insert(failures, name)
	end
end

if #failures > 0 then
	print(`\nFAILED: {table.concat(failures, ", ")}`)
	process.exit(1)
end
print("\nAll checks passed.")
