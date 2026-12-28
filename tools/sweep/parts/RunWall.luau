--!strict
-- The WallRun marker of today's map on a front: invisible, not solid, `long` wide and 12 high, its foot at `y` above
-- the frame.
local Frame = require("../frame")

local RunWall = {}

function RunWall.mark(k: any, frame: any, long: number, y: number): any
	local part = Frame.put(k, frame, "WallRuns")(
		"Run",
		-long / 2,
		y,
		-0.2,
		long / 2,
		y + 12,
		0,
		{ 150, 100, 30 },
		{ clear = 1, solid = false, shadow = false }
	)
	part:AddTag("WallRun")
	part:SetAttribute("Front", frame:VectorToWorldSpace(k.V.new(0, 0, -1)))
	part:SetAttribute("Level", if part.CFrame.Position.Y >= 28 then "upper" else "under")
	return part
end

return RunWall
