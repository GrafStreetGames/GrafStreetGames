--!strict

-- Additional half-angle in degrees. Ignore small idle drift and vertical
-- motion. Speed above a normal run (including portal exits) stays capped.
local IDLE_SPEED = 0.5
local RUN_SPEED = 24
local HIP_PENALTY = 0.48
local AIMED_PENALTY = 0.13

local Accuracy = {}

function Accuracy.movement(velocity: Vector3, ads: boolean): number
	local horizontal = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local fraction = math.clamp((horizontal - IDLE_SPEED) / (RUN_SPEED - IDLE_SPEED), 0, 1)
	return fraction * (if ads then AIMED_PENALTY else HIP_PENALTY)
end

return Accuracy
