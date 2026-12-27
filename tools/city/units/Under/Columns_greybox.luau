--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Columns that carry the upper city.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UNDER, GALLERY, PLAZA, RING, grid =
		Layout.UNDER, Layout.GALLERY, Layout.PLAZA, Layout.RING, Layout.grid
	local box = k.box
	local function column(x, y0, z, half, top)
		box("Columns", "column", x - half, y0, z - half, x + half, top, z + half, { 84, 80, 80 })
	end
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
		column(x, GALLERY, z, 3, UNDER)
		x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
		column(x, PLAZA, z, 2, GALLERY - 2)
		column(x, GALLERY, z, 2, RING - 2)
	end
	for _, g in grid do
		box("Columns", "pier", g[1] - g[3], 0, g[2] - g[4], g[1] + g[3], UNDER, g[2] + g[4], { 84, 80, 80 })
	end
end
