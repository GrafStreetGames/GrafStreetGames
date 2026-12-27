--!strict
-- Turns the camera when the simulation sends the player through a portal.
-- It applies the change in the root's PortalYaw, so a rolled-back trip turns the camera back by itself.

local Players = game:GetService("Players")

local CameraTurn = {}

local turnedRoot: BasePart? = nil
local turnedYaw = 0

-- Call every frame just before the camera script. Roblox's camera scripts work out each frame's direction from the
-- current Camera.CFrame, so turning it here lasts, keeps the pitch and doesn't fight the mouse.
function CameraTurn.update()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end
	local yaw = (root:GetAttribute("PortalYaw") :: number?) or 0
	if root == turnedRoot and yaw ~= turnedYaw then
		local camera = workspace.CurrentCamera
		local position = camera.CFrame.Position
		camera.CFrame = CFrame.new(position)
			* CFrame.Angles(0, yaw - turnedYaw, 0)
			* CFrame.new(-position)
			* camera.CFrame
	end
	turnedRoot, turnedYaw = root, yaw -- a new root starts from its own value, so respawning doesn't turn
end

return CameraTurn
