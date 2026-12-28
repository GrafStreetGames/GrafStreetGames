--!strict
-- Team b: all ground from 264 to the edge, the avenue and streets, and its lots. The fronts along the avenue from the
-- plaza to the bend (N4, V1, V2) are first art; everything in a group ending in `_greybox` is not finished.
local Frame = require("./frame")
local Infill = require("./avenue/infill")
local Lamps = require("./avenue/lamps")
local Lots = require("./avenue/lots")
local Pad = require("./parts/Pad")
local RunWall = require("./parts/RunWall")
local Shape = require("./avenue/shape")
local Signs = require("./avenue/signs")
local Streets = require("./avenue/streets")
local Tower = require("./avenue/tower")

-- Company names over the closed lots: side of the lot and piece.
local SIGNS: { [string]: { any } } = {
	N4 = { "out", 2 },
	N2 = { "out", 2 },
	N1 = { "out", 3 },
	N4t = { "out", 2 },
	N2t = { "out", 2 },
	N1t = { "out", 3 },
	M2 = { "in", 2 },
	S1 = { "in", 2 },
}

return function(k: any, lots: { any }, layout: any)
	Streets(k)
	for seed, lot in lots do
		if lot.kind == "round" then
			Tower(k, lot, Lots.toned(lot.tone))
		elseif lot.floors then
			Lots.crossing(k, lot, seed)
		else
			Lots.closed(k, lot, seed)
		end
	end
	Lamps(k, layout)
	Infill(k, layout)
	for _, pad in layout.pads("b") do
		Pad.build(k, pad)
	end
	for _, lot in lots do
		local base = lot.id:gsub("t$", "")
		local wall = Lots.run[base]
		if wall then
			local side = wall[1]
			local radius = if side == "in" then lot.r0 else lot.r1
			for i = wall[2], wall[3] do
				-- Not where a pad is.
				local taken = (base == "V1" and side == "out" and (i == 2 or i == 3))
					or (base == "N4" and side == "out" and i == 4)
				if not taken then
					RunWall.mark(k, Frame.piece(lot, i, side, 0), Frame.chord(radius, lot.step) - 0.4, 28)
				end
			end
		end
		local sign = SIGNS[lot.id]
		if sign and lot.up then
			for _, face in Shape.faces(lot) do
				if face.side == sign[1] and face.i == sign[2] then
					local name, rgb = Signs.company(lot.id)
					Signs.name(k, face.f, `{lot.id}/sign`, name, 0, 47, 1, rgb)
				end
			end
		end
	end
end
