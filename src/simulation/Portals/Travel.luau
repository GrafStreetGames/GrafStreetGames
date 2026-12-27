--!strict
-- Moves a character through a linked portal, keeping its place in the opening, its speed and its direction.
--
-- Near a linked opening the body changes to a collision group that the wall ignores, so it walks right in. When this
-- step would carry the root through the portal's plane, the whole body moves by the portal's transform and the
-- same step carries it out of the other side. Nothing is skipped, so it looks like ordinary walking.
-- Everyone else, and every body that isn't at an opening, still meets a solid wall.
--
-- Attributes on the root, besides those in init:
--   PortalInside        the opening the body is partly in, or identity. If that closes, the body is pushed out.
--   PortalExitUntil     until then the aim may still be the one from before the trip. Combat turns it, see throughAim.
--                       Movement keys need no such time: each says which way its camera was turned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Opening = require(script.Parent.Opening)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local STALE_INPUT_TIME = 0.2 -- seconds for the camera turn to reach the aim, even at a low frame rate
local OVERLAP = 1 -- closer to the plane than this the body is partly inside the wall
local BEHIND = 0.5 -- how far past the plane a body counts as arriving. Less than one behind a thin wall.
local PUSHED_BEHIND = 3 -- the same for a body already in the opening, which others can push
local REST = 0.1 -- a body has to get this far past the plane, so one that stops on it doesn't go back and forth
local SETTLED = 0.2 -- how far off a body standing on the floor in front can be
local MIN_ENTRY_SPEED = 0.5 -- slower bodies are only let into a wall right at the opening
local RIM_CUT = 3 -- how far a body on its way out may fall through the lower rim
local GUIDE_SPEED = 12 -- how fast a body near the rim is moved into the opening, in studs per second
local PUSH_OUT_SPEED = 20 -- when the opening closes around a body
local SAME_DIRECTION = 1e-3
local ACROSS = Vector3.new(1, 1, 0) -- drops the part of a portal-space vector that points through the wall

type Portal = PortalMath.Portal

local Travel = {}

local function heading(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

-- The turn about world Y from facing into `entry` to facing out of `exit`.
local function turnBetween(entry: CFrame, exit: CFrame): number
	local turn = heading(exit.LookVector) - heading(-entry.LookVector)
	-- Into -pi to pi, with a half turn always the same sign.
	return (turn + math.pi + SAME_DIRECTION) % (2 * math.pi) - math.pi - SAME_DIRECTION
end

local function setGroup(root: BasePart, group: string)
	for _, part in (root.Parent :: Instance):GetChildren() do
		if part:IsA("BasePart") and part.CollisionGroup ~= group then
			part.CollisionGroup = group
		end
	end
end

-- A fast body arrives from several studs away, so make sure nothing solid is in between.
local function isPathClear(root: BasePart, target: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { root.Parent :: Instance }
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local hit = workspace:Raycast(root.Position, target - root.Position, params)
	return hit == nil or not hit.Instance.Anchored -- other characters and loose props don't close a portal
end

-- Keeps a body that is partly in the wall within the opening, as the sides of a doorway would.
local function guide(root: BasePart, cframe: CFrame, size: Vector2, footDepth: number, deltaTime: number)
	local at = cframe:PointToObjectSpace(root.Position)
	local velocity = cframe:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local next = (at + velocity * deltaTime) * ACROSS
	local off = Opening.fit(size, next, footDepth) - next
	-- On the way out, a steep fall may cut the rim. Stopping it would take the player's speed.
	local isCut = velocity.Z < -MIN_ENTRY_SPEED
		and math.abs(off.X) < Config.EntryForgiveness
		and math.abs(off.Y) < RIM_CUT
	if isCut or off.Magnitude < 1e-3 then
		return
	end
	-- To the edge and no further, or gently back to it from outside.
	local inward = off.Unit
	local speed = velocity:Dot(inward)
	local wanted = math.min(speed + off.Magnitude / deltaTime, math.max(speed, GUIDE_SPEED))
	root.AssemblyLinearVelocity = cframe:VectorToWorldSpace(velocity + inward * (wanted - speed))
end

-- Movement remembers directions between steps. Those that still mean something turn with the body, and the walls
-- and ledges of the side it left are forgotten. Fuel, cooldowns, kicks and the run's time stay as they were.
local function turnMovement(root: BasePart, turn: number)
	local rotation = CFrame.Angles(0, turn, 0)
	for _, name in { "MoveRunNormal", "MoveLastWallNormal", "MoveMantleTarget" } do
		root:SetAttribute(name, Vector3.zero)
	end
	if root:GetAttribute("MoveState") == "Mantle" then
		root:SetAttribute("MoveState", "Airborne")
	end
	-- This step's push is already set, and acts after the trip.
	local force = root:FindFirstChild("MovementForce")
	if force and force:IsA("VectorForce") then
		force.Force = rotation * force.Force
	end
	local character = root.Parent :: Instance
	local manager = character:FindFirstChildOfClass("ControllerManager")
	if manager then
		manager.FacingDirection = rotation * manager.FacingDirection
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Speed out of a portal is earned: movement must not brake it.
		humanoid:SetAttribute("MovePlain", false)
		for _, name in { "MoveRunDir", "MoveGroundWishDir" } do
			local direction = humanoid:GetAttribute(name)
			if typeof(direction) == "Vector3" then
				humanoid:SetAttribute(name, rotation * direction)
			end
		end
	end
end

local function go(root: BasePart, entry: Portal, exit: PortalRegistry.PlacedPortal, shift: Vector3)
	local through = PortalMath.transform(entry.cframe, exit.cframe)
	local turn = turnBetween(entry.cframe, exit.cframe)
	local velocity = through:VectorToWorldSpace(root.AssemblyLinearVelocity)

	-- Only the turn about Y, so the body stays upright whatever the walls do. This moves the whole assembly.
	root.CFrame = CFrame.new(through * (root.Position + shift))
		* CFrame.Angles(0, turn, 0)
		* root.CFrame.Rotation
	root.AssemblyLinearVelocity = velocity
	turnMovement(root, turn)

	portalState(root):SetAttribute("PortalExitUntil", time() + STALE_INPUT_TIME)
	portalState(root):SetAttribute("PortalInside", exit.cframe)
	portalState(root):SetAttribute("PortalYaw", portalState(root):GetAttribute("PortalYaw") :: number + turn)
	portalState(root):SetAttribute("PortalTrips", portalState(root):GetAttribute("PortalTrips") :: number + 1)
end

-- Makes every wall solid to this body again.
function Travel.stop(root: BasePart)
	setGroup(root, "Default")
	portalState(root):SetAttribute("PortalInside", CFrame.identity)
end

function Travel.step(humanoid: Humanoid, root: BasePart, deltaTime: number)
	local footDepth = humanoid.HipHeight + root.Size.Y / 2
	local was = portalState(root):GetAttribute("PortalInside") :: CFrame

	-- The opening the body is at. The one reached first, and by name when two are reached together, as in a
	-- corner. The order of getPlaced can differ between client and server.
	local soonest = math.huge
	local nearest: PortalRegistry.PlacedPortal? = nil
	local shift = Vector3.zero
	local wasIsOpen = false
	for _, portal in PortalRegistry.getPlaced() do
		if not portal.exit then
			continue
		end
		local isInside = portal.cframe == was
		wasIsOpen = wasIsOpen or isInside
		local gap = PortalMath.signedDistance(portal, root.Position)
		local inwardSpeed = -root.AssemblyLinearVelocity:Dot(portal.cframe.LookVector)
		-- Two steps ahead, so the wall has let go before the body touches it.
		if
			gap < -(if isInside then PUSHED_BEHIND else BEHIND)
			or gap > Config.BodyRadius + math.max(inwardSpeed, 0) * deltaTime * 2
		then
			continue
		end
		local after = if gap <= 0
			then 0
			elseif inwardSpeed * deltaTime * 2 > gap then gap / inwardSpeed
			else 2 * deltaTime
		local reached = root.Position
			+ root.AssemblyLinearVelocity * (if gap > OVERLAP then after else math.min(after, deltaTime))
		local at = portal.cframe:PointToObjectSpace(reached) * ACROSS
		local off = Opening.fit(portal.size, at, footDepth) - at
		if
			not isInside
			and off.Magnitude
				> (if inwardSpeed > MIN_ENTRY_SPEED then Config.EntryForgiveness else SETTLED)
		then
			continue
		end
		local isFirst = after < soonest
			or (after == soonest and nearest ~= nil and portal.part.Name < nearest.part.Name)
		local target = portal.cframe * at + portal.cframe.LookVector * 0.1
		if isFirst and (gap < Config.BodyRadius or isPathClear(root, target)) then
			soonest, nearest, shift = after, portal, portal.cframe:VectorToWorldSpace(off)
		end
	end

	if nearest and nearest.exit then
		local exit = nearest.exit :: PortalRegistry.PlacedPortal
		setGroup(root, Config.BodyGroup)
		local gap = PortalMath.signedDistance(nearest, root.Position)
		local outSpeed = root.AssemblyLinearVelocity:Dot(nearest.cframe.LookVector)
		portalState(root):SetAttribute(
			"PortalInside",
			if gap < OVERLAP then nearest.cframe else CFrame.identity
		)
		if gap + outSpeed * deltaTime < -REST then
			go(root, nearest, exit, shift :: Vector3)
		elseif gap < OVERLAP then
			guide(root, nearest.cframe, nearest.size, footDepth, deltaTime)
		end
		return
	end

	-- Placed somewhere else while the body was partly in: out the way it came, before the wall is solid again.
	local gap = (root.Position - was.Position):Dot(was.LookVector)
	if was ~= CFrame.identity and not wasIsOpen and gap < Config.BodyRadius then
		local outSpeed = root.AssemblyLinearVelocity:Dot(was.LookVector)
		root.AssemblyLinearVelocity += was.LookVector * math.max(0, PUSH_OUT_SPEED - outSpeed)
		guide(root, was, Config.Size, footDepth, deltaTime)
		return
	end
	Travel.stop(root)
end

return Travel
