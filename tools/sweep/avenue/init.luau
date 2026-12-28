--!strict
-- Team b: all ground from 264 to the edge, the avenue and streets, and its lots. GREYBOX until team b replaces it.
local Frame = require("./frame")
local Greybox = require("./parts/Greybox")
local Pad = require("./parts/Pad")
local RunWall = require("./parts/RunWall")

return function(k: any, lots: { any }, layout: any)
	Greybox.avenue(k)
	Greybox.lots(k, lots)
	for _, pad in layout.pads("b") do
		Pad.build(k, pad)
	end
	-- Run walls along curved fronts: N4's and V1's on the avenue, V2's back.
	local walls = { N4 = { "in", 1, 3 }, V1 = { "in", 1, 4 }, V2 = { "out", 1, 3 } }
	for _, lot in lots do
		local wall = walls[lot.id:sub(1, 2)]
		if not wall then
			continue
		end
		local side = wall[1]
		local r = if side == "in" then lot.r0 else lot.r1
		for i = wall[2], wall[3] do
			-- Not where a pad is.
			local taken = (lot.id:sub(1, 2) == "V1" and (i == 2 or i == 3))
				or (lot.id:sub(1, 2) == "N4" and i == 4)
			if not taken then
				local frame = Frame.piece(lot, i, side, 0)
				if lot.floors then
					Greybox.solid(k, frame, Frame.chord(r, lot.step))
				end
				RunWall.mark(k, frame, Frame.chord(r, lot.step) - 0.4, 28)
			end
		end
	end
end
