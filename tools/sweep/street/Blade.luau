--!strict
-- A blade sign: 5 out, up to 20 high, square to the wall, above the canopies.
local Picture = require("./Picture")
local Wall = require("./Wall")

local Blade = {}

Blade.HIGH, Blade.OUT = 20, 5

-- Finds a place for a blade with its foot at y; `side` -1 or 1 says which end of the face to try first.
function Blade.place(c: Wall.Ctx, y: number, side: number, rgb: { number }?): boolean
	-- As tall as fits under the towers' part.
	local high = math.min(Blade.HIGH, Wall.TOP - y)
	if high < 12 then
		return false
	end
	local half = c.width / 2
	for _, x in { side * (half - 2.5), -side * (half - 2.5), 0 } do
		local free = true
		for _, t in c.taken do
			if t.y0 < y + high and t.y1 > y and t.x0 < x + 1.2 and t.x1 > x - 1.2 then
				free = false
				break
			end
		end
		if free then
			Picture.blade(c, x, y, high, Blade.OUT, rgb)
			Wall.take(c, x - 1.2, x + 1.2, y, y + high)
			return true
		end
	end
	return false
end

return Blade
