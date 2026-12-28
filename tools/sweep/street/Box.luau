--!strict
-- A box room hung on the wall above the canopies: a thick shell, clear glass, a lit room behind it.
local Wall = require("./Wall")

local Box = {}

Box.HIGH, Box.DEEP = 11, 5

function Box.build(c: Wall.Ctx, x: number, wide: number, y: number, turn: number)
	local colours = Wall.colours
	local x0, x1, y1, d = x - wide / 2, x + wide / 2, y + Box.HIGH, Box.DEEP
	local shell = if turn % 2 == 0 then colours.stone else colours.steel
	local tone = if turn % 3 == 0 then colours.cool else colours.warm
	local quiet = { shadow = false }
	Wall.box(c, "box floor", x0, x1, y, y + 1.6, 0, d, shell)
	Wall.box(c, "box roof", x0, x1, y1 - 1.4, y1, 0, d, shell)
	Wall.box(c, "box side", x0, x0 + 1.4, y + 1.6, y1 - 1.4, 0, d, shell)
	Wall.box(c, "box side", x1 - 1.4, x1, y + 1.6, y1 - 1.4, 0, d, shell)
	Wall.box(c, "box room", x0 + 1.4, x1 - 1.4, y + 1.6, y1 - 1.4, 0, 0.3, tone, quiet)
	Wall.box(c, "box glass", x0 + 1.4, x1 - 1.4, y + 1.6, y1 - 1.4, d - 0.6, d - 0.35, colours.clear, quiet)
	Wall.box(c, "box mullion", x - 0.2, x + 0.2, y + 1.6, y1 - 1.4, d - 0.35, d - 0.1, colours.deep, quiet)
	local lamp =
		Wall.box(c, "box lamp", x - wide * 0.2, x + wide * 0.2, y1 - 1.65, y1 - 1.4, 1.8, 2.8, colours.lamp)
	c.k.light(lamp, colours.lamp.rgb, 14, 1.2)
	local at = x0 + 2.2 + (turn % 3) * (wide - 9) / 3
	Wall.box(c, "box thing", at, at + 3.4, y + 1.6, y + 4.4, 0.3, 2.2, colours.deep, quiet)
	Wall.take(c, x0, x1, y, y1)
end

return Box
