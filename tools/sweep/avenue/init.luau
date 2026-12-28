--!strict
-- Team b: all ground from 264 to the edge, the avenue and streets, and its lots. The fronts along the avenue from the
-- plaza to the bend (N4, V1, V2) are first art; everything in a group ending in `_greybox` is not finished.
local Frame = require("./frame")
local Lots = require("./avenue/lots")
local Pad = require("./parts/Pad")
local RunWall = require("./parts/RunWall")
local Shape = require("./avenue/shape")
local Signs = require("./avenue/signs")
local Streets = require("./avenue/streets")
local Tower = require("./avenue/tower")

-- Signs over the closed lots: side of the lot, piece, name, colour.
local SIGNS: { [string]: { any } } = {
	N4 = { "out", 2, "HALDEN", "cyan" },
	N2 = { "out", 2, "SOLACE", "amber" },
	N1 = { "out", 3, "NOCTA", "mint" },
	N4t = { "out", 2, "ESTUA", "amber" },
	N2t = { "out", 2, "LUCET", "cyan" },
	N1t = { "out", 3, "CALDUS", "red" },
	M2 = { "in", 2, "HELIODE", "red" },
	S1 = { "in", 2, "PALUDE", "mint" },
}

-- The side of each lot that faces the avenue.
local AVENUE: { [string]: string } = { N4 = "out", V1 = "out", V2 = "in" }

local function lamp(k: any, f: any, group: string)
	local warm = { 255, 208, 150 }
	Shape.box(k, f, group, "lamp hood", -2.2, 49, -1.4, 2.2, 49.6, 0, { 40, 40, 46 }, { material = "Metal" })
	local face = Shape.box(k, f, group, "lamp", -1.8, 48.8, -1.2, 1.8, 49, -0.2, warm, {
		material = "Neon",
		solid = false,
		shadow = false,
	})
	k.light(face, warm, 34, 1.6)
end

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
		-- Lamps over the avenue's walls, above run height: warm pools along the way.
		local lit = AVENUE[base]
		if lit then
			for _, face in Shape.faces(lot) do
				if face.side == lit then
					lamp(k, face.f, `{lot.id}/lamps`)
				end
			end
		end
		local sign = SIGNS[lot.id]
		if sign and lot.up then
			for _, face in Shape.faces(lot) do
				if face.side == sign[1] and face.i == sign[2] then
					Signs.name(k, face.f, `{lot.id}/sign`, sign[3], 0, 47, 1, Signs.colours[sign[4]])
				end
			end
		end
	end
end
