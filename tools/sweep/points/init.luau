--!strict
-- Team c: the points A, C, D and E, both bases, its closed lots and the skyline. GREYBOX until team c replaces it.
local Frame = require("./frame")
local Greybox = require("./parts/Greybox")
local RunWall = require("./parts/RunWall")

return function(k: any, lots: { any }, layout: any)
	Greybox.lots(k, lots)
	Greybox.rings(k)
	Greybox.bases(k)
	Greybox.skyline(k)
	-- The long side of C and A away from the plaza.
	for _, lot in lots do
		if lot.capture then
			local frame = Frame.front(lot, "out", 0)
			Greybox.solid(k, frame, lot.w)
			RunWall.mark(k, frame, lot.w - 8, 28)
		end
	end
end
