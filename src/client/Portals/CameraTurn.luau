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

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalView = require(ReplicatedStorage.Shared.Config.PortalView)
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
local turnedTrips = 0
-- The look before the last trip that set it, and that trip's number, in case that very trip is rolled back.
local before: CFrame? = nil
local beforeTrips = 0
-- What the camera still has to turn to the look a trip set, in radians. Added bit by bit, so the mouse keeps working.
local yawLeft, pitchLeft, timeLeft = 0, 0, 0

local own: CFrame? = nil -- the camera's real CFrame while another is being drawn
local hidden: { BasePart } = {} -- parts out of the way of the drawn eye
local behind = OverlapParams.new()
behind.FilterType = Enum.RaycastFilterType.Exclude

local function getRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Movement works out where the keys point from the camera it finds, and sends this along, so the simulation knows
-- which side of the trip that camera was on.
local function tellYaw(yaw: number)
	workspace.CurrentCamera:SetAttribute("PortalYaw", yaw)
end

local function restore()
	if own then
		workspace.CurrentCamera.CFrame = own
		tellYaw(turnedYaw - yawLeft)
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

local function easeLook(face: Vector3)
	local pitch, yaw = workspace.CurrentCamera.CFrame:ToOrientation()
	local wantPitch, wantYaw = CFrame.lookAlong(Vector3.zero, face):ToOrientation()
	yawLeft = (wantYaw - yaw + math.pi) % (2 * math.pi) - math.pi
	pitchLeft = wantPitch - pitch
	timeLeft = if GuiService.ReducedMotionEnabled then 0 else PortalView.LookEaseTime
end

local function stepEase(deltaTime: number)
	if yawLeft == 0 and pitchLeft == 0 then
		return
	end
	local part = if timeLeft > deltaTime then deltaTime / timeLeft else 1
	local camera = workspace.CurrentCamera
	local pitch, yaw = camera.CFrame:ToOrientation()
	camera.CFrame = CFrame.new(camera.CFrame.Position)
		* CFrame.fromOrientation(pitch + pitchLeft * part, yaw + yawLeft * part, 0)
	yawLeft, pitchLeft = yawLeft * (1 - part), pitchLeft * (1 - part)
	timeLeft -= deltaTime
end

-- Call every frame just before the camera script. Roblox's camera scripts work out each frame's direction from the
-- current Camera.CFrame, so turning it here lasts, keeps the pitch and doesn't fight the mouse.
function CameraTurn.update(deltaTime: number)
	local root = getRoot()
	if not root then
		return
	end
	local yaw = (portalState(root):GetAttribute("PortalYaw") :: number?) or 0
	local trips = (portalState(root):GetAttribute("PortalTrips") :: number?) or 0
	local face = (portalState(root):GetAttribute("PortalFace") :: Vector3?) or Vector3.zero
	if root ~= turnedRoot then
		before = nil -- a look from an earlier life is never restored
		yawLeft, pitchLeft = 0, 0
	end
	-- Out of a pair with an end facing down the look is set, not turned.
	if root == turnedRoot and trips > turnedTrips and face ~= Vector3.zero then
		local camera = workspace.CurrentCamera
		before, beforeTrips = camera.CFrame.Rotation, trips
		easeLook(face)
	elseif root == turnedRoot and trips < turnedTrips and before and trips < beforeTrips then
		local camera = workspace.CurrentCamera
		camera.CFrame = CFrame.new(camera.CFrame.Position) * before
		before = nil
		yawLeft, pitchLeft = 0, 0
	elseif root == turnedRoot and yaw ~= turnedYaw then
		local camera = workspace.CurrentCamera
		local position = camera.CFrame.Position
		camera.CFrame = CFrame.new(position)
			* CFrame.Angles(0, yaw - turnedYaw, 0)
			* CFrame.new(-position)
			* camera.CFrame
	end
	turnedTrips = trips
	turnedRoot, turnedYaw = root, yaw -- a new root starts from its own value, so respawning doesn't turn
	stepEase(deltaTime)
	tellYaw(yaw - yawLeft) -- the camera is still this far short of the trip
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
	-- Pairs with an end facing down are not seamless: nothing to carry across.
	local portals = {}
	for _, portal in PortalRegistry.getPlaced() do
		local exit = portal.exit
		if
			exit
			and math.abs(portal.cframe.LookVector.Y) < 0.9
			and math.abs(exit.cframe.LookVector.Y) < 0.9
		then
			table.insert(portals, portal)
		end
	end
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
		local ahead = carry:VectorToWorldSpace(-Vector3.zAxis)
		tellYaw(turnedYaw - yawLeft + math.atan2(-ahead.X, -ahead.Z))
		for _, child in camera:GetChildren() do
			if child:IsA("PVInstance") then
				child:PivotTo(carry * child:GetPivot())
			end
		end
	end
end

RunService.PreAnimation:Connect(restore) -- the first event after the frame is drawn

return CameraTurn
