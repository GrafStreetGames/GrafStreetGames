--!strict
-- Team a: the plaza and its ring, within radius 264, and the whole under layer. GREYBOX until team a replaces it.
local r = require("@lune/roblox")

local Frame = require("./frame")
local Greybox = require("./parts/Greybox")
local Pad = require("./parts/Pad")
local RunWall = require("./parts/RunWall")

return function(k: any, lots: { any }, layout: any)
	Greybox.plaza(k)
	Greybox.lots(k, lots)
	for _, pad in layout.pads("a") do
		Pad.build(k, pad)
	end
	-- The long slanted end of R1 at its gap, as a first run wall: the face of the head on its last piece.
	for _, lot in lots do
		if lot.id:sub(1, 2) == "R1" then
			local frame = Frame.at(lot.c, lot.a0 + (lot.n - 0.5) * lot.step)
			local w1 = Frame.chord(lot.r1, lot.step) / 2
			local outer = r.Vector3.new(-w1, 0, lot.r1)
			local inner = r.Vector3.new(-w1 - lot.head1.w, 0, lot.r0)
			local along = (outer - inner).Unit
			local normal = r.Vector3.new(-along.Z, 0, along.X)
			local middle = (inner + outer) / 2
			local face = r.CFrame.lookAt(middle, middle + normal)
			RunWall.mark(k, frame * face, (outer - inner).Magnitude - 8, 28)
		end
	end
end
