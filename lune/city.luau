--!strict
-- Builds the game map from tools/city into assets/maps/City.rbxm, which the live window shows at once.
-- Usage: lune run city [--draft <path>]. A draft goes only to that file.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Budget = require("../tools/city/budget")
local Geometry = require("../tools/city/geometry")
local Glow = require("../tools/city/glow")
local Kit = require("../tools/city/kit")
local Layout = require("../tools/city/layout")
local Relief = require("../tools/city/relief")
local Units = require("../tools/city/units")

local FOLDER = "tools/city/units/"

local output = "assets/maps/City.rbxm"
if process.args[1] == "--draft" then
	output = assert(process.args[2], "--draft needs a path")
elseif process.args[1] then
	error(`unknown option {process.args[1]}`)
end

local root = roblox.Instance.new("Model") :: any
root.Name = "City"

local towers: { [string]: Layout.Tower } = {}
for _, tower in Layout.towers do
	towers[tower.name] = tower
end

local function load(path: string): any
	return if fs.isFile(FOLDER .. path .. ".luau") then require("../" .. FOLDER .. path) :: any else nil
end

local total = { parts = 0, lights = 0, shadows = 0, moving = 0, emitters = 0 }
for _, unit in Units do
	local kit = Kit.new(unit.name, root)
	local rough = {}
	for _, piece in unit.pieces do
		local tower = towers[piece]
		if tower then
			load("Towers/lobby")(kit, tower)
		end
		local build = load(`{unit.name}/{piece}`)
		if not (build and build(kit, tower) ~= false) then
			table.insert(rough, piece)
			load(if tower then "Towers/greybox" else `{unit.name}/{piece}_greybox`)(kit, tower)
		end
		-- The neon of what this piece has just built: every part without a class yet.
		for _, item in kit.unit:GetDescendants() do
			if
				item:IsA("BasePart")
				and item.Material == roblox.Enum.Material.Neon
				and item:GetAttribute("GlowClass") == nil
			then
				Glow.apply(item, unit.name, piece)
			end
		end
	end
	local limit, count = Budget[unit.name], kit.count :: any
	local line =
		`{unit.name}: {count.parts} parts, {count.lights} lights, {count.moving} moving, {count.emitters} emitters`
	print(if #rough > 0 then `{line}. Greybox: {table.concat(rough, ", ")}` else line)
	for key, most in limit :: any do
		total[key] += count[key]
		if count[key] > most then
			local message = `{unit.name} has {count[key]} {key}, its budget is {most}`
			assert(#rough > 0, message)
			print("  OVER BUDGET: " .. message)
		end
	end
	kit.unit:SetAttribute("Greybox", #rough > 0)
end
-- Free space in front of every portal surface, measured on the finished map.
local solids = Geometry.collect(root, function(p)
	return p.CanCollide
end)
for _, item in root:GetDescendants() do
	if item:IsA("BasePart") and item:HasTag("PortalSurface") then
		item:SetAttribute("ClearDepth", Geometry.clearDepth(solids, item, 60))
	end
end
Glow.finish(root)
local relief = Relief.apply(root)
print(
	`wall relief: {#relief.static} parts tagged, {#relief.movers} swept boxes, {#relief.deep} deeper than {Relief.max}`
)
fs.writeFile(output, roblox.serializeModel({ root }))
print(
	`{output}: {total.parts} parts, {total.lights} lights, {total.shadows} with shadows, {total.moving} moving parts`
)
