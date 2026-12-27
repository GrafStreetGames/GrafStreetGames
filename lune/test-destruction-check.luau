-- The shell builder meets the contract, and the checker catches each kind of mistake. Usage: lune run test-destruction-check
local Check = require("../tools/destruction/check")
local Shell = require("../tools/destruction/shell")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local failures = 0
local function sample(): any
	local origin = roblox.CFrame.new(10, 28, -7) * roblox.CFrame.Angles(0, math.pi / 2, 0)
	return Shell.build({ id = "sample", origin = origin, width = 26, depth = 42, storeys = 2 })
end

local function expect(what: string, wanted: string?, break_: (any) -> ())
	local model = sample()
	break_(model)
	local problems = Check.run({ model })
	local text = table.concat(problems, "\n")
	if (wanted == nil and #problems > 0) or (wanted ~= nil and not text:find(wanted, 1, true)) then
		failures += 1
		print(`FAILED {what}: {text}`)
	end
end

local function firstPart(model: any): any
	return model:FindFirstChild("p11"):GetChildren()[1]
end

expect("a shell is clean", nil, function() end)
expect("StructureId", "no StructureId", function(m)
	m:SetAttribute("StructureId", nil)
end)
expect("Origin", "no Origin", function(m)
	m:SetAttribute("Origin", nil)
end)
expect("Role", "bad Role", function(m)
	m:FindFirstChild("p11"):SetAttribute("Role", "column")
end)
expect("RestsOn", "does not exist", function(m)
	m:FindFirstChild("p11"):SetAttribute("RestsOn", "nothing")
end)
expect("long RestsOn", "longer than 50", function(m)
	m:FindFirstChild("p11"):SetAttribute("RestsOn", string.rep("f,", 30))
end)
expect("Mat", "bad Mat", function(m)
	firstPart(m):SetAttribute("Mat", "marble")
end)
expect("anchored", "not anchored", function(m)
	firstPart(m).Anchored = false
end)
expect("grid", "half stud grid", function(m)
	local p = firstPart(m)
	p.CFrame = p.CFrame + roblox.Vector3.new(0, 0.2, 0)
end)
expect("overlap", "overlap", function(m)
	firstPart(m):Clone().Parent = m:FindFirstChild("p11")
end)
expect("pane", "inside a structure", function(m)
	firstPart(m):AddTag("BreakablePane")
end)

print(if failures == 0 then "destruction check tests passed" else `{failures} failed`)
if failures > 0 then
	process.exit(1)
end
