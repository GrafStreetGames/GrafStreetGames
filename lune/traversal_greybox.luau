--!strict
-- Local M4 course only. Build the current scripts before adding the practice geometry.
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")
if not fs.isDir("build") then
	fs.writeDir("build")
end
assert(
	process.exec(
		"rojo",
		{ "build", "old-city.project.json", "--output", "build/traversal-base.rbxl" },
		{ stdio = "forward" }
	).ok,
	"Rojo build failed"
)
local dm = r.deserializePlace(fs.readFile("build/traversal-base.rbxl"))
local folder = r.Instance.new("Folder")
folder.Name = "Movement_greybox"
folder.Parent = dm.Workspace
local function block(kind, name, pos, size)
	local p = r.Instance.new(kind)
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = r.CFrame.new(pos)
	p.Parent = folder
	return p
end
local v = r.Vector3.new
block("Part", "Flat", v(0, -1, 0), v(500, 2, 500))
local spawn = block("SpawnLocation", "SpawnLocation", v(0, -0.5, 0), v(6, 1, 6))
spawn.Neutral = true
spawn.Duration = 0
local rgb = r.Color3.fromRGB
local c1, c2, c3 = rgb(156, 163, 172), rgb(112, 120, 130), rgb(78, 86, 96)
local cM, cU, cW, cS, cB =
	rgb(0, 200, 210), rgb(255, 190, 40), rgb(60, 165, 255), rgb(245, 235, 80), rgb(235, 70, 70)
local function p(n, x, y, z, w, h, d, c, s)
	if n:match("^Mantle") or n:match("^M%d") then
		x -= 48
	end
	local o = block("Part", n, v(x, y, z), v(w, h, d))
	o.Color = c
	if s then
		o.CanCollide, o.CanQuery = false, false
	end
	return o
end
p("Mantle1", 0, 5, -24, 18, 10, 16, c1)
p("M1Lip", 0, 10.04, -16.3, 18.06, 0.08, 0.6, cM, true)
p("M1Face", 0, 9.5, -15.96, 18.06, 0.9, 0.08, cM, true)
p("M1SideL", -8.75, 10.04, -24.3, 0.5, 0.08, 15.4, cM, true)
p("M1SideR", 8.75, 10.04, -24.3, 0.5, 0.08, 15.4, cM, true)
p("Mantle2", 0, 10, -40, 18, 20, 16, c2)
p("M2Lip", 0, 20.04, -32.3, 18.06, 0.08, 0.6, cU, true)
p("M2Face", 0, 19.5, -31.96, 18.06, 0.9, 0.08, cU, true)
p("M2SideL", -8.75, 20.04, -40.05, 0.5, 0.08, 14.9, cU, true)
p("M2SideR", 8.75, 20.04, -40.05, 0.5, 0.08, 14.9, cU, true)
p("M2Back", 0, 20.04, -47.75, 18, 0.08, 0.5, cU, true)
p("WallL", 20, 14, -28, 2, 28, 28, c2)
p("WallR1", 32, 14, -21, 2, 28, 14, c1)
p("WallR2", 32, 14, -35, 2, 28, 14, c2)
p("WallBack", 26, 14, -43, 14, 28, 2, c3)
p("WBandL1", 21.04, 8, -28, 0.08, 1.2, 28, cW, true)
p("WBandL2", 21.04, 18, -28, 0.08, 1.2, 28, cW, true)
p("WBandR1", 30.96, 8, -28, 0.08, 1.2, 28, cW, true)
p("WBandR2", 30.96, 18, -28, 0.08, 1.2, 28, cW, true)
p("WSeam", 30.94, 14, -28, 0.12, 28, 0.4, cS, true)
p("WSeamTop", 32, 28.06, -28, 2.08, 0.12, 0.4, cS, true)
p("WTopL", 20, 28.04, -28, 2.06, 0.08, 28, cW, true)
p("WTopR", 32, 28.04, -28, 2.06, 0.08, 28, cW, true)
p("WCorner", 26, 14, -41.96, 10, 0.9, 0.08, cW, true)
p("BlockLedge", -24, 5, -24, 14, 10, 14, c1)
p("BlockPillarL", -31.5, 6.5, -20, 1, 13, 4, c3)
p("BlockPillarR", -16.5, 6.5, -20, 1, 13, 4, c3)
p("BlockOver", -24, 15, -20, 16, 4, 10, c2)
p("BLip", -24, 10.04, -17.3, 14.06, 0.08, 0.6, cB, true)
p("BOverFront", -24, 13.45, -14.96, 16.06, 0.9, 0.08, cB, true)
p("StartLine", 0, 0.03, -1, 10, 0.06, 0.5, cM, true)

local dark = rgb(24, 28, 36)
local trim = rgb(46, 52, 64)
local orange = rgb(255, 110, 0)
local tip = rgb(255, 175, 40)
local cyan = rgb(0, 220, 245)
local zMid, len = -50, 84
for side = -1, 1, 2 do
	local tag = side < 0 and "L" or "R"
	local wx, ix = side * 7, side * 5.9
	p("RunWall" .. tag, wx, 12, zMid, 2, 24, len, dark, false)
	p("WallBase" .. tag, ix, 0.5, zMid, 0.2, 1, len, trim, true)
	p("BandLow" .. tag, ix, 4, zMid, 0.2, 0.8, len, orange, true)
	p("BandHigh" .. tag, ix, 16, zMid, 0.2, 0.8, len, orange, true)
	p("FloorBand" .. tag, side * 5.3, 0.05, zMid, 0.5, 0.1, len, orange, true)
	for z = -18, -88, -14 do
		for s = -3, 3 do
			local c = s == 0 and tip or orange
			p(
				"Chev" .. tag .. z .. "_" .. s,
				ix,
				10 + s * 1.25,
				z + math.abs(s) * 1.2,
				0.2,
				0.9,
				1.6,
				c,
				true
			)
		end
	end
end
for z = -12, -88, -8 do
	p("Dash" .. z, 0, 0.05, z, 0.45, 0.1, 3.6, orange, true)
end
p("DeckBase", 0, 2.2, -104, 16, 4.4, 20, dark, false)
p("DeckTop", 0, 4.7, -104, 16, 0.6, 20, cyan, false)
p("DeckRim", 0, 4.92, -94.1, 16.2, 0.24, 0.5, orange, true)
fs.writeFile("build/movement-wallrun.rbxl", r.serializePlace(dm))
