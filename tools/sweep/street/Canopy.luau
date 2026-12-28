--!strict
-- A canopy: 2.5 thick, above run height, solid and a place to stand. Two pale lines and real lamps underneath.
local Wall = require("./Wall")

local THICK = 2.5

local Canopy = {}

Canopy.THICK = THICK

-- From x0 to x1, its underside at y, standing `deep` out of the face. `drop` sinks the top a hair, where two
-- canopies of turned faces cross.
function Canopy.build(
	c: Wall.Ctx,
	x0: number,
	x1: number,
	y: number,
	deep: number,
	drop: number?,
	rgb: { number }?
)
	local colours = Wall.colours
	local top = y + THICK - (drop or 0)
	Wall.box(c, "canopy", x0, x1, y + 0.3, top, -0.5, deep, colours.steel)
	-- A dark underside and a dark lip, so that the slab reads as a thick thing from below.
	Wall.box(c, "canopy soffit", x0 + 0.02, x1 - 0.02, y, y + 0.3, -0.5, deep - 0.02, colours.deep)
	for _, d in { deep - 1.4, deep - 2.8 } do
		Wall.box(c, "canopy line", x0 + 1, x1 - 1, y - 0.2, y + 0.3, d, d + 0.2, colours.line, nil, rgb)
	end
	local n = math.max(1, math.floor((x1 - x0) / 24 + 0.5))
	for i = 1, n do
		local x = x0 + (i - 0.5) * (x1 - x0) / n
		local lamp = Wall.box(
			c,
			"canopy lamp",
			x - 1,
			x + 1,
			y - 0.2,
			y + 0.3,
			deep * 0.3,
			deep * 0.3 + 0.8,
			colours.lamp
		)
		c.k.light(lamp, colours.lamp.rgb, 22, 1.1)
	end
	Wall.take(c, x0, x1, y - 0.5, y + THICK + 0.5)
end

return Canopy
