--!strict
-- The other player's side of the two-player check. Reports whether the traveller is ever drawn between the portals.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if script:GetAttribute("UserId") ~= Players.LocalPlayer.UserId then
	return
end

local traveller = Players:GetPlayerByUserId(script:GetAttribute("Traveller") :: number) :: Player
local root = (traveller.Character :: Model):WaitForChild("HumanoidRootPart") :: BasePart
local entry, exit = script:GetAttribute("Entry") :: Vector3, script:GetAttribute("Exit") :: Vector3
local last = root.Position
local between, jump = 0, 0
local seen = RunService.PreRender:Connect(function()
	local at = root.Position
	if (at - entry).Magnitude > 15 and (at - exit).Magnitude > 15 then
		between += 1
	end
	jump = math.max(jump, (at - last).Magnitude)
	last = at
end)
while (last - exit).Magnitude > 15 do
	task.wait()
end
task.wait(0.5)
seen:Disconnect();
(ReplicatedStorage:WaitForChild("PortalTwoPlayersReport") :: RemoteEvent):FireServer(
	string.format("seen: %d frames between the portals, moved %.0f studs in one frame", between, jump)
)
