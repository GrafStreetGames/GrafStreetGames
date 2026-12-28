--!strict
-- One flat pane of breakable glass, at most 14 wide, in the plane of a front.
local Frame = require("../frame")

local GLASS = { 150, 180, 190 }

local Glass = {}

Glass.MaxWidth = 14

function Glass.pane(k: any, frame: any, x0: number, y0: number, x1: number, y1: number): any
	assert(math.abs(x1 - x0) <= Glass.MaxWidth + 1e-3, "a pane is at most 14 wide")
	local part = Frame.put(k, frame, "glass")(
		"breakable glass",
		x0,
		y0,
		0,
		x1,
		y1,
		0.4,
		GLASS,
		{ material = "Glass", clear = 0.7 }
	)
	part:AddTag("BreakablePane")
	part:SetAttribute("Strength", "weak")
	return part
end

return Glass
