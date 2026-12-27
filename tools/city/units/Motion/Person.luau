--!strict
-- A civilian of the baked map: the figure of src/client/CityMotion/Figure in the kit's parts. No collision, no query.
local Config = require("../../../../src/shared/Config/CityWalkers")
local Figure = require("../../../../src/client/CityMotion/Figure")
local Kit = require("../../kit")

export type Pose = Figure.Pose

local Person = {}

Person.carries = Figure.carries

-- `where` is a walker of the kit, `at` the pose at the feet (looking forward). Returns the scale used.
function Person.build(k: Kit.Kit, where: string, at: any, number: number, pose: Pose?): number
	local look = { material = "SmoothPlastic", solid = false, shadow = false }
	return Figure.build(k.CF, Config, number, pose, function(name, w, h, d, cf, rgb)
		k.part(where, name, { w, h, d }, at * cf, rgb, look)
	end)
end

return Person
