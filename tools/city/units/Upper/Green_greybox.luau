--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Trees in planters.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, RING, TERRACE, upperFree, grid, BRIDGES, radius =
		Layout.UP, Layout.RING, Layout.TERRACE, Layout.upperFree, Layout.grid, Layout.BRIDGES, Layout.radius
	local tree = k.tree
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		tree(102 * cos(a), UP, 102 * sin(a), false)
		if i % 2 == 1 then
			tree(55 * cos(a), RING, 55 * sin(a), true)
		end
	end
	for _, a in BRIDGES do
		for _, o in { -19, -10, 10, 19 } do
			tree(122 * cos(rad(a + o)), TERRACE, 122 * sin(rad(a + o)), false)
		end
	end
	for _, g in grid do
		if upperFree(g[1], g[2], 7) and radius(g[1], g[2]) > 168 then
			tree(g[1], UP, g[2], false)
		end
	end
end
