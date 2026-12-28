--!strict
-- Team a: the plaza and its ring, within radius 264, and the whole under layer. The middle and the under layer are
-- today's (Reuse), with block A; the ground, walkway and the six ring buildings are new.
local r = require("@lune/roblox")

local Frame = require("./frame")
local Ground = require("./plaza/Ground")
local Pad = require("./parts/Pad")
local Reuse = require("./plaza/Reuse")
local Ring = require("./plaza/Ring")
local Sign = require("./plaza/Sign")

local CF = r.CFrame

-- Two company names over the plaza.
local SIGNS = {
	{ lot = "R2", word = "TESSUM", rgb = { 255, 156, 40 }, y = 80 },
	{ lot = "R3t", word = "ORVANE", rgb = { 60, 205, 240 }, y = 80 },
}

return function(k: any, lots: { any }, layout: any)
	Reuse(k)
	Ground.build(k)
	for seed, lot in lots do
		Ring.build(k, lot, layout, seed)
		for _, sign in SIGNS do
			if sign.lot == lot.id then
				-- Stands a little off the wall: on a hollow front the neighbouring pieces come forward.
				Sign(k, Frame.piece(lot, 3, "in", 0) * CF.new(0, 0, -0.9), sign.word, sign.y, 1, sign.rgb)
			end
		end
	end
	for _, pad in layout.pads("a") do
		Pad.build(k, pad)
	end
end
