--!strict
-- Tells the server which moment the screen shows, so it can judge a shot against what the shooter saw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.HitRewind)
local RemoteBody = require(script.Parent.Parent.RemoteBody)

local age: number? = nil -- how old the newest server state is, averaged
local frame: number? = nil -- length of a rendered frame, averaged

local function average(previous: number?, value: number): number
	return if previous then previous + (value - previous) * Config.Smoothing else value
end

return function(context: Instance, dt: number)
	local clock = ReplicatedStorage:FindFirstChild("CombatClock")
	local serverTime = clock and clock:GetAttribute("Time")
	local action = context:FindFirstChild("CombatView")
	local source = action and action:FindFirstChild("Source")
	if type(serverTime) ~= "number" or not source or not source:IsA("InputBinding") then
		return
	end
	local newest = average(age, time() - serverTime)
	local length = average(frame, dt)
	age, frame = newest, length
	-- Smoothed bodies are drawn at a moment of our own choosing: report that one, so hits are judged there.
	source:Fire(RemoteBody.viewTime() or time() - newest - Config.RenderFrames * length)
end
