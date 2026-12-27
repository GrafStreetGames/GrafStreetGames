--!strict
-- Builds the city look scene into assets/maps/CityLook.rbxm. Usage: lune run look
local Air = require("../tools/look/units/Air")
local Blockout = require("../tools/look/blockout")
local Kit = require("../tools/look/kit")
local Signs = require("../tools/look/units/Signs")
local Street = require("../tools/look/units/Street")
local Towers = require("../tools/look/units/Towers")
local bake = require("../tools/look/bake")

local OUTPUT = "assets/maps/CityLook.rbxm"
local MAX_PARTS = 20000
local MAX_LIGHTS = 60
local MAX_SHADOWS = 8

local units = {
	{ name = "Towers", build = Towers, blockout = Blockout.Towers },
	{ name = "Street", build = Street, blockout = Blockout.Street },
	{ name = "Signs", build = Signs, blockout = Blockout.Signs },
	{ name = "Air", build = Air, blockout = Blockout.Air },
}

local kits: { Kit.Kit } = {}
for _, unit in units do
	local kit = Kit.new(unit.name)
	if not unit.build(kit) then
		kit = Kit.new(`{unit.name}_greybox`)
		unit.blockout(kit)
	end
	table.insert(kits, kit)
end

local total = { parts = 0, lights = 0, shadows = 0 }
local counts = bake(kits, OUTPUT)
for _, kit in kits do
	local count = counts[kit.name]
	print(
		`{kit.name}: {count.parts} parts, {count.panes} panes, {count.lights} lights ({count.shadows} with shadows), {count.emitters} emitters`
	)
	total.parts += count.parts
	total.lights += count.lights
	total.shadows += count.shadows
end
print(`{OUTPUT}: {total.parts} parts, {total.lights} lights, {total.shadows} with shadows`)
assert(total.parts <= MAX_PARTS, `over the budget of {MAX_PARTS} parts`)
assert(total.lights <= MAX_LIGHTS, `over the budget of {MAX_LIGHTS} lights`)
assert(total.shadows <= MAX_SHADOWS, `over the budget of {MAX_SHADOWS} lights with shadows`)
