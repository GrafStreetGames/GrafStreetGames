--!strict
-- All buildings: the eight in Plan.near with full relief, Plan.far and Plan.low with outline and ledges, and their windows.
-- The pieces live in towerparts/. Signs hang in front of these walls; walls keep to the rectangles of the plan,
-- ledges stand out by up to 1.3 and balconies by up to 2.6.
local Far = require("./towerparts/far")
local Kit = require("../kit")
local Near = require("./towerparts/near")
local Plan = require("../plan")
local settle = require("./towerparts/settle")

local NEAR_SEED = 11
local FAR_SEED = 300
local LOW_SEED = 500
-- The other units build on whole studs. This small shift keeps their faces and ours out of one plane.
local SHIFT = 0.15

local function build(kit: Kit.Kit): boolean
	for index, block in Plan.near do
		kit:group(block.name)
		local draw: ((Kit.Kit, Plan.Block, number) -> ())? = (Near :: any)[block.name]
		assert(draw, `no building called {block.name}`)
		draw(kit, block, NEAR_SEED + index)
	end
	for index, block in Plan.far do
		kit:group(block.name)
		Far.tower(kit, block, FAR_SEED + index)
	end
	for index, block in Plan.low do
		kit:group(block.name)
		Far.roof(kit, block, LOW_SEED + index)
	end
	settle(kit.boxes)
	for _, box in kit.boxes do
		box.x += SHIFT
		box.z += SHIFT
	end
	for _, panel in kit.panels do
		panel.x += SHIFT
		panel.z += SHIFT
	end
	return true
end

return build
