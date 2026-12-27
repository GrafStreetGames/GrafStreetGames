--!strict
-- Shape of the plaza puddles: stepped blobs inside the rectangles of Plan.puddles.
local Plan = require("./plan")

local Ground = {}

-- True where the 1-stud cell with its lowest corner at (x, z) is water. Leave a hole there in the floor.
function Ground.isWater(x: number, z: number): boolean
	for _, puddle in Plan.puddles do
		local u = (x + 0.5 - puddle.x) / puddle.w * 2 - 1
		local v = (z + 0.5 - puddle.z) / puddle.d * 2 - 1
		if math.abs(u) < 1 and math.abs(v) < 1 then
			local wobble = 0.16 * math.sin(x * 0.9 + puddle.z) + 0.14 * math.sin(z * 1.3 + puddle.x)
			if u * u + v * v < 0.8 + wobble then
				return true
			end
		end
	end
	return false
end

return Ground
