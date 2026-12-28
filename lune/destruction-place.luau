-- Builds build/destruction-city.rbxl: the greybox city with one building swapped for a breakable _greybox shell,
-- a test sign on it, and the glass roof's panes breakable. The committed map is not changed.
-- Usage: lune run destruction-place
local Shell = require("../tools/destruction/shell")
local Strongblock = require("../tools/destruction/strongblock")
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local OUTPUT = "build/destruction-city.rbxl"
if not fs.isDir("build") then
	fs.writeDir("build")
end
assert(
	process.exec("rojo", { "build", "old-city.project.json", "--output", OUTPUT }, { stdio = "forward" }).ok,
	"rojo build failed"
)
local game = roblox.deserializePlace(fs.readFile(OUTPUT))
local city = game:GetService("Workspace"):FindFirstChild("City")

local DECK = 28
-- The Market hall and its twin's footprint: x 200 to 226, z -82 to -40.
local X0, X1, Z0, Z1 = 200, 226, -82, -40
for _, part in city:GetDescendants() do
	if not part:IsA("BasePart") then
		continue
	end
	local at, size = part.CFrame.Position, part.Size
	local inside = at.X > X0 - 1.5 and at.X < X1 + 1.5 and at.Z > Z0 - 1.5 and at.Z < Z1 + 1.5
	if inside and at.Y - size.Y / 2 >= DECK - 0.1 then
		part:Destroy()
	elseif part.Name == "Market hall" and inside then
		local bottom = at.Y - size.Y / 2
		part.Size = roblox.Vector3.new(size.X, DECK - bottom, size.Z)
		part.CFrame = roblox.CFrame.new(at.X, (DECK + bottom) / 2, at.Z)
	end
	if part.Parent and part:GetAttribute("Breakable") then
		part:AddTag("BreakablePane")
	end
end

local shell = Shell.build({
	id = "market_greybox",
	origin = roblox.CFrame.new(X0, DECK, Z0),
	width = X1 - X0,
	depth = Z1 - Z0,
	storeys = 2,
})
shell.Parent = city

-- A test sign of three letters on the west face.
local sign = roblox.Instance.new("Model")
sign.Name = "sign"
sign:SetAttribute("PieceId", "sign")
sign:SetAttribute("Role", "facade")
sign:SetAttribute("Storey", 2)
sign:SetAttribute("RestsOn", "s1_1")
for i = 0, 2 do
	local part = roblox.Instance.new("Part")
	part.Name = "letter"
	part.Anchored = true
	part.TopSurface = roblox.Enum.SurfaceType.Smooth
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part.Material = roblox.Enum.Material.Neon
	part.Color = roblox.Color3.fromRGB(255, 60, 170)
	part.Size = roblox.Vector3.new(1, 4, 3)
	part.CFrame = roblox.CFrame.new(X0 - 0.5, DECK + 16, Z0 + 16 + i * 4 + 1.5)
	part:SetAttribute("Mat", "sign")
	part.Parent = sign
end
sign.Parent = shell

-- Strength classes: the reinforced block and, behind it, one target of each class per gun, on a deck of their
-- own above and east of the city.
local Workspace = game:GetService("Workspace")
local yard = roblox.Instance.new("Part")
yard.Name = "strength_yard"
yard.Anchored = true
yard.Size = roblox.Vector3.new(420, 2, 200)
yard.CFrame = roblox.CFrame.new(810, 199, 60)
yard.Color = roblox.Color3.fromRGB(90, 92, 98)
yard.Parent = Workspace
local block, room = Strongblock.build({ id = "strong_greybox", origin = roblox.CFrame.new(620, 200, 0) })
block.Parent = Workspace
room.Parent = Workspace
for i, gun in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "Burst" } do
	local row = roblox.CFrame.new(700 + (i - 1) * 50, 200, 60)
	for _, target in Strongblock.range(`range{gun}`, row, true) do
		target.Parent = Workspace
	end
end
local measure = roblox.Instance.new("Script")
measure.Name = "StrengthMeasure"
measure.RunContext = roblox.Enum.RunContext.Server
measure.Source = fs.readFile("tests/strength/Measure.server.luau")
measure.Parent = game:GetService("ServerScriptService")

fs.writeFile(OUTPUT, roblox.serializePlace(game))
print(`wrote {OUTPUT}`)
