--!strict
-- Team c: the points A, C, D and E, both bases, the closed lots round them, the round edge and the skyline.
local Base = require("@self/Base")
local Edge = require("@self/Edge")
local Halls = require("@self/Halls")
local Masses = require("@self/Masses")

local Greybox = require("./parts/Greybox")

return function(k: any, lots: { any }, _layout: any)
	for seed, lot in lots do
		-- C and D carry a point, and so do their twins A and E.
		if lot.capture or lot.floors then
			Halls.build(k, lot, seed)
		else
			Masses.build(k, lot, seed)
		end
	end
	Base(k)
	Edge(k)
	Greybox.rings(k)
	Greybox.skyline(k)
end
