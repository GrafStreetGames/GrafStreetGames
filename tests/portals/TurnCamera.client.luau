--!strict
-- Turns the camera after a trip, so the travel tests can hold W. Steps aside once src/client has real scripts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if ReplicatedStorage:WaitForChild("Client"):FindFirstChildWhichIsA("LuaSourceContainer", true) then
	return
end

local lastRoot: Instance? = nil
local lastYaw = 0
RunService:BindToRenderStep("TestTurnCamera", Enum.RenderPriority.Camera.Value - 1, function()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local yaw = (root and root:GetAttribute("PortalYaw") or 0) :: number
	local camera = workspace.CurrentCamera
	if root == lastRoot and yaw ~= lastYaw and camera then
		camera.CFrame = CFrame.new(camera.CFrame.Position)
			* CFrame.Angles(0, yaw - lastYaw, 0)
			* camera.CFrame.Rotation
	end
	lastRoot, lastYaw = root, yaw
end)
