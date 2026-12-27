--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Underside of the upper city.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local floorKind, GRATE, UP, UNDER, X0, Z0, NX, NZ =
		Layout.floorKind, Layout.GRATE, Layout.UP, Layout.UNDER, Layout.X0, Layout.Z0, Layout.NX, Layout.NZ
	local box, cells = k.box, k.cells
	cells(2, X0, Z0, NX, NZ, floorKind, function(kind, x0, z0, x1, z1)
		if kind ~= GRATE then
			box("UnderCeiling", "ceiling", x0, UNDER, z0, x1, UP - 1, z1, { 74, 72, 76 }, { shadow = false })
		end
	end)
end
