--!strict
-- The trial scene of the cyberpunk fronts, its own place that never touches the live match: the plaza, its six ring
-- buildings below y 70 as they are (a stand-in for the street kit), the tower kit on them, one twin's low tower, the
-- bridges and the far towers. Usage: lune run sweep-trial -> build/<worktree>-sweep-trial.rbxl
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Frame = require("../tools/sweep/frame")
local Ground = require("../tools/sweep/plaza/Ground")
local Kit = require("../tools/city/kit")
local Layout = require("../tools/sweep/layout")
local Reuse = require("../tools/sweep/plaza/Reuse")
local Ring = require("../tools/sweep/plaza/Ring")
local Towers = require("../tools/sweep/parts/towers")

local CF = roblox.CFrame

local root = roblox.Instance.new("Model") :: any
root.Name = "City"

local lots: { [string]: any } = {}
for _, lot in Layout.lots() do
	lots[lot.id] = lot
end

-- Below y 70.
local base = Kit.new("Below_greybox", root)
Reuse(base)
Ground.build(base)
local ringIds = { "R1", "R2", "R3", "R1t", "R2t", "R3t" }
for seed, id in ringIds do
	local lot = table.clone(lots[id])
	lot.up = nil
	Ring.build(base, lot, Layout, seed)
end
for _, part in (root:FindFirstChild("Below_greybox") :: any):GetDescendants() do
	if part:IsA("BasePart") and part.CFrame.Position.Y - part.Size.Y / 2 >= 69.9 then
		part:Destroy()
	end
end

-- The kit.
local kit = Kit.new("Towers", root)
for seed, id in { "R1", "R2", "R3", "R1t", "R2t", "R3t", "Ct" } do
	print(`{id}: {Towers.build(kit, lots[id], seed)} parts`)
end
local function polar(radius: number, degrees: number): any
	return CF.new(radius * math.cos(math.rad(degrees)), 0, radius * math.sin(math.rad(degrees)))
end
for _, b in
	{
		{ at = 204, from = 16.2, to = 31.6, y0 = 92, y1 = 106 }, -- R1 to R2
		{ at = 204, from = 72.5, to = 87.8, y0 = 140, y1 = 154 }, -- R2 to R3
		{ at = 204, from = 309, to = 335, y0 = 104, y1 = 124 }, -- the gate, R3t to R1
	}
do
	local parts = Towers.bridge(kit, {
		from = polar(b.at, b.from),
		to = polar(b.at, b.to),
		y0 = b.y0,
		y1 = b.y1,
		wide = 16,
		kind = "closed",
	})
	print(`bridge at {b.from}: {parts} parts`)
end
print(`far: {Towers.far(kit)} parts`)

-- The street kit, if it is here.
if fs.isFile("tools/sweep/street/init.luau") then
	local ok, message = pcall(function()
		local path = "../tools/sweep/street"
		local Street = (require :: any)(path)
		local street = Kit.new("Street", root)
		for seed, id in ringIds do
			local lot = lots[id]
			for i = 1, lot.n do
				for _, side in { "in", "out" } do
					Street.front(street, Frame.piece(lot, i, side, 0), {
						group = `{id}/{i}`,
						width = Frame.chord(if side == "in" then lot.r0 else lot.r1, lot.step),
						seed = seed * 10 + i,
						use = if side == "in" then "plaza" else "street",
						floors = true,
						shell = false,
						keep = {},
					})
				end
			end
		end
	end)
	print(if ok then "street kit: built" else `street kit failed: {message}`)
else
	print("street kit: not here")
end

-- What the whole map's towers would take, without keeping them.
local scratch = Kit.new("Count", roblox.Instance.new("Model"))
local total = 0
local ids = {}
for id in lots do
	table.insert(ids, id)
end
table.sort(ids)
for seed, id in ids do
	total += Towers.build(scratch, lots[id], seed)
end
print(`all {#ids} lots: {total} tower parts`)

local parts = 0
for _, item in root:GetDescendants() do
	if item:IsA("BasePart") then
		parts += 1
	end
end
print(`trial scene: {parts} parts`)
if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/sweep-trial.rbxm", roblox.serializeModel({ root }))
assert(process.exec("lune", { "run", "place", "sweep-trial.project.json" }, { stdio = "forward" }).ok)
