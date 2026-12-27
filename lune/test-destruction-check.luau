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
expect("surface", "not Smooth", function(m)
	firstPart(m).TopSurface = roblox.Enum.SurfaceType.Studs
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

-- A corner comes down on its own; losing most of a storey's piers brings all of it down.
local Config = require("../src/shared/Config/Destruction")
local Support = require("../src/shared/Destruction/Support")
local function fallen(model: any, lost: { string }): { [string]: boolean }
	local pieces = {}
	for _, child in model:GetChildren() do
		local restsOn = {}
		for id in string.gmatch(child:GetAttribute("RestsOn"), "[^,]+") do
			table.insert(restsOn, id)
		end
		local id = child:GetAttribute("PieceId")
		table.insert(pieces, {
			id = id,
			role = child:GetAttribute("Role"),
			storey = child:GetAttribute("Storey"),
			intact = 1,
			remaining = if table.find(lost, id) then 0 else 1,
			restsOn = restsOn,
			unbreakable = child:GetAttribute("Unbreakable") == true,
		})
	end
	local out = {}
	for _, id in Support.evaluate(pieces, Config) do
		out[id] = true
	end
	return out
end
local function must(what: string, ok: boolean)
	if not ok then
		failures += 1
		print(`FAILED {what}`)
	end
end
local one = fallen(sample(), { "p11" })
must("one pier leaves the floor up", not one.s1_1)
local corner = fallen(sample(), { "p11", "p12" })
must("two piers drop the corner floor and the pier on it", corner.s1_1 and corner.p21 and not corner.r1)
local both = fallen(sample(), { "p11", "p12", "p21", "p22" })
must("two piers on both storeys bring the whole corner down", both.s1_1 and both.r1 and not both.r4)
must("the far corner stays", not corner.s1_4 and not corner.r4 and not corner.p28)
local most = fallen(sample(), { "p11", "p12", "p13", "p14", "p15" })
must("most piers drop the whole building", most.s1_4 and most.r4 and most.p28)

print(if failures == 0 then "destruction check tests passed" else `{failures} failed`)
if failures > 0 then
	process.exit(1)
end
