--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Pipes along the ceiling.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local abs = math.abs
	local UNDER, blocks = Layout.UNDER, Layout.blocks
	local box = k.box
	for i, b in blocks do
		if b.bottom < UNDER and b.box[4] - b.box[2] > 40 and abs(b.box[1]) < 330 and abs(b.box[3]) < 330 then
			for _, x in { b.box[1] - 1.8, b.box[3] + 0.2 } do
				box(
					"Pipes",
					"pipe",
					x,
					UNDER - 2.4,
					b.box[2] + 1,
					x + 1.6,
					UNDER - 0.8,
					b.box[4] - 1,
					if i % 4 < 2 then { 112, 66, 48 } else { 70, 78, 84 },
					{ material = "Metal", solid = false }
				)
			end
		end
	end
end
