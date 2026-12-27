--!strict
-- Keeps the camera with the player through a portal.
--
-- `update` turns it when the simulation sends the player through. It applies the change in the root's PortalYaw, so
-- a rolled-back trip turns the camera back by itself.
--
-- `carryEye` covers the moment around that. In first person the eye is ahead of the body's middle, so it passes the
-- portal's plane before the body does, or after it when walking backwards. While the two are on different sides the
-- frame is drawn from where the eye comes out. Only the drawing: the camera is put back right after, before the
-- simulation samples it for GetCameraState, so aiming still starts from the body's side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)

local PAST_PLANE = 0.2

local CameraTurn = {}

local turnedRoot: BasePart? = nil
local turnedYaw = 0
local own: CFrame? = nil -- the camera's real CFrame while another is being drawn

local function getRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function restore()
	if own then
		workspace.CurrentCamera.CFrame = own
		own = nil
	end
end

-- Call every frame just before the camera script. Roblox's camera scripts work out each frame's direction from the
-- current Camera.CFrame, so turning it here lasts, keeps the pitch and doesn't fight the mouse.
function CameraTurn.update()
	local root = getRoot()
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

-- Call every frame after the camera script.
function CameraTurn.carryEye()
	local root = getRoot()
	local camera = workspace.CurrentCamera
	if not root then
		return
	end
	local body = root.Position
	local eye = camera.CFrame.Position
	body = Vector3.new(body.X, eye.Y, body.Z) -- only being ahead of the body counts, not being above its middle
	for _, portal in PortalRegistry.getPlaced() do
		-- The body itself can rest slightly past the plane, see Travel.
		local from = body + portal.cframe.LookVector * PAST_PLANE
		if portal.exit and PortalMath.crossing(portal, from, eye - from) then
			own = camera.CFrame
			camera.CFrame = PortalMath.transform(portal.cframe, portal.exit.cframe) * camera.CFrame
			return
		end
	end
end

RunService.PreAnimation:Connect(restore) -- the first event after the frame is drawn

return CameraTurn
