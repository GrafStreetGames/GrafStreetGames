--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Feet of the buildings: the walls of the old street.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local UNDER, blocks = Layout.UNDER, Layout.blocks
	local box = k.box
	local LOW = { { 92, 84, 84 }, { 80, 82, 92 }, { 100, 84, 74 } }
	for i, b in blocks do
		local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
		if b.bottom < UNDER then
			box("UnderBlocks", b.name, x0, -9, z0, x1, UNDER, z1, LOW[math.floor((i - 1) / 2) % 3 + 1])
		end
	end
end
