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
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local PAST_PLANE = 0.2
local NEAR_BODY = 3 -- the eye is never further from the body than this
-- Closer than about 0.45 studs the picture in the opening no longer shows. This also has to be more than how far the
-- eye trails the body (0.5), or the picture would show the back of your own head. No larger than needed, because
-- beyond the ring it shows air instead of wall.
local CUT_DISTANCE = 0.6

local CameraTurn = {}

local turnedRoot: BasePart? = nil
local turnedYaw = 0

local own: CFrame? = nil -- the camera's real CFrame while another is being drawn
local hidden: { BasePart } = {} -- parts out of the way of the drawn eye
local behind = OverlapParams.new()
behind.FilterType = Enum.RaycastFilterType.Exclude

local function getRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function restore()
	if own then
		workspace.CurrentCamera.CFrame = own
		own = nil
	end
	for _, part in hidden do
		part.LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end

-- An eye drawn from inside a wall looks out through it, because parts aren't drawn from the inside. A thin panel is the
-- exception: the eye is behind it and sees its back. So whatever lies between the eye and the exit is left out.
local function clearWay(exit: PortalMath.Portal, eye: Vector3)
	local depth = -PortalMath.signedDistance(exit, eye)
	if depth <= 0 then
		return
	end
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	behind.FilterDescendantsInstances = characters
	local box = Vector3.new(exit.size.X * 0.7, exit.size.Y * 0.7, depth) -- clear of the floor and the gate's frame
	for _, part in workspace:GetPartBoundsInBox(exit.cframe * CFrame.new(0, 0, depth / 2), box, behind) do
		local at, half = part.CFrame:PointToObjectSpace(eye):Abs(), part.Size / 2
		local isInside = at.X < half.X and at.Y < half.Y and at.Z < half.Z
		if part.Anchored and not isInside and part.LocalTransparencyModifier == 0 then
			part.LocalTransparencyModifier = 1
			table.insert(hidden, part)
		end
	end
end

-- Call every frame just before the camera script. Roblox's camera scripts work out each frame's direction from the
-- current Camera.CFrame, so turning it here lasts, keeps the pitch and doesn't fight the mouse.
function CameraTurn.update()
	local root = getRoot()
	if not root then
		return
	end
	local yaw = (portalState(root):GetAttribute("PortalYaw") :: number?) or 0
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

local function isInOpening(portal: PortalMath.Portal, eye: Vector3): boolean
	local at = portal.cframe:PointToObjectSpace(eye)
	return (at.X / portal.size.X) ^ 2 + (at.Y / portal.size.Y) ^ 2 <= 0.25
end

-- Call every frame after the camera script and anything else that moves the camera or first-person models.
function CameraTurn.carryEye()
	local root = getRoot()
	if not root then
		return
	end
	local camera = workspace.CurrentCamera
	local drawn = camera.CFrame
	local portals = PortalRegistry.getPlaced()
	local cameOut: PortalMath.Portal? = nil

	-- The body itself can rest slightly past the plane, see Travel.
	for _, portal in portals do
		if
			portal.exit
			and PortalMath.signedDistance(portal, root.Position) > -PAST_PLANE
			and PortalMath.signedDistance(portal, root.Position) < NEAR_BODY
			and PortalMath.signedDistance(portal, drawn.Position) < 0
			and isInOpening(portal, drawn.Position)
		then
			drawn = PortalMath.transform(portal.cframe, portal.exit.cframe) * drawn
			cameOut = portal.exit
			break
		end
	end

	-- This close, the camera would cut through the picture in the opening and show the wall behind it. The opening
	-- fills the screen by now, so draw the other side itself, from just inside the exit's wall. Walls aren't drawn
	-- from the inside.
	for _, portal in portals do
		local distance = PortalMath.signedDistance(portal, drawn.Position)
		if
			portal.exit
			and distance >= 0
			and distance < CUT_DISTANCE
			and drawn.LookVector:Dot(portal.cframe.LookVector) < 0
			and isInOpening(portal, drawn.Position)
		then
			drawn = PortalMath.transform(portal.cframe, portal.exit.cframe) * drawn
			cameOut = portal.exit
			break
		end
	end

	if drawn ~= camera.CFrame then
		if cameOut then
			clearWay(cameOut, drawn.Position)
		end
		own = camera.CFrame
		camera.CFrame = drawn
		-- First-person models are posed against the camera every frame, so they come along and need no putting back.
		local carry = drawn * (own :: CFrame):Inverse()
		for _, child in camera:GetChildren() do
			if child:IsA("PVInstance") then
				child:PivotTo(carry * child:GetPivot())
			end
		end
	end
end

RunService.PreAnimation:Connect(restore) -- the first event after the frame is drawn

return CameraTurn
