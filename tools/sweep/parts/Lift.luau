--!strict
-- A lift that is not there yet: closed doors on every floor and a floor over the 11 x 11 shaft. The frame is the
-- middle of the shaft's front at height 0; z goes into the shaft. Real lifts come after world/elevators merges.
local Frame = require("../frame")

local Lift = {}

function Lift.stub(k: any, frame: any, stops: { number })
	local put = Frame.put(k, frame, "lifts_greybox")
	for _, y in stops do
		put("lift floor_greybox", -5.5, y - 2, 0, 5.5, y, 11, { 120, 120, 122 })
		put("lift door_greybox", -4, y, -0.2, -0.05, y + 9, 0.6, { 176, 184, 188 })
		put("lift door_greybox", 0.05, y, -0.2, 4, y + 9, 0.6, { 176, 184, 188 })
	end
end

return Lift
