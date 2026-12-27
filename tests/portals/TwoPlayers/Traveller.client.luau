--!strict
-- The travelling player's side of the two-player check. Reports whether the trip was predicted correctly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

if script:GetAttribute("UserId") ~= Players.LocalPlayer.UserId then
	return
end

local root = (Players.LocalPlayer.Character :: Model):WaitForChild("HumanoidRootPart") :: BasePart
local kick = ReplicatedStorage:WaitForChild("PortalTestKick") :: RemoteFunction
local report = ReplicatedStorage:WaitForChild("PortalTwoPlayersReport") :: RemoteEvent

-- Right after joining, a test client skips steps and runs seconds ahead of the server. Let that settle.
task.wait(10)

local velocity = Vector3.new(0, 0, -100) -- a Humanoid brakes hard, so this only just gets there
local kickStep = kick:InvokeServer(velocity)
local predicted: { [number]: Vector3 } = {}
local worst, firstTrip = 0, "never"
RunService:BindToSimulation(function()
	if math.round(time() * 60) == kickStep then
		root.AssemblyLinearVelocity = velocity
	end
end, Enum.StepFrequency.Hz60, 1999)
RunService:BindToSimulation(function()
	local step = math.round(time() * 60)
	if RunService:IsResimulating() and predicted[step] then
		worst = math.max(worst, (predicted[step] - root.Position).Magnitude)
	end
	predicted[step] = root.Position
	if firstTrip == "never" and portalState(root):GetAttribute("PortalTrips") == 1 then
		firstTrip = if RunService:IsResimulating() then "in a correction" else "predicted"
	end
end, Enum.StepFrequency.Hz60, 2001)
task.wait(3)

local ok = firstTrip == "predicted" and worst < 0.1
local ping = Players.LocalPlayer:GetNetworkPing() * 1000
report:FireServer(
	`{if ok then "ok" else "bad"}, trip {firstTrip}, worst correction {string.format("%.2f", worst)} studs, ping {math.round(
		ping
	)} ms`
)
