--!strict
local Motion = require(script.Parent.Motion)
local keys = require(script.Parent.Flair.RPG)
local sample = require(script.Parent.Flair.Sample)

local RPGPose = {}

-- Reconstruct every transform from the predicted deadline, so an interrupted
-- reload or a rejected launch cannot leave a second rocket in the barrel.
function RPGPose.reload(t: number, loaded: boolean, grip: CFrame): (CFrame, CFrame, number, number, boolean)
	if t <= 0 or t >= 1 or loaded then
		return CFrame.identity, CFrame.identity, 0, 0, not loaded
	end
	local reach = Motion.ease(0.08, 0.256, t) - Motion.ease(0.73, 0.9, t)
	local latch = Motion.ease(0.684, 0.723, t) - Motion.ease(0.723, 0.779, t)
	local round = grip * sample(keys.magazine, t) * grip:Inverse()
	return sample(keys.reload, t), round, reach, latch, t < 0.256
end

return RPGPose
