--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. The column in the middle with its four gates and the projector.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local PLAZA = Layout.PLAZA
	local DARK2, GLOW = Palette.DARK2, Palette.GLOW
	local box = k.box
	box("Column", "column", -12, PLAZA, -12, 12, 58, 12, { 92, 94, 104 }, { material = "Metal" })
	box("Column", "projector", -7, 58, -7, 7, 61, 7, DARK2, { material = "Metal" })
	box("Column", "projector glow", -5, 61, -5, 5, 61.6, 5, { 60, 170, 190 }, GLOW)
end
