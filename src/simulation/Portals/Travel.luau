--!strict
-- Moves a character through a linked portal, keeping its speed.
--
-- The wall behind a portal is solid, so the trip happens just before the body would touch it: the character is
-- moved from BodyRadius in front of one wall to BodyRadius in front of the other.
--
-- The attribute PortalExit holds the name of the portal just left. Until PortalExitUntil it ignores a character
-- that keeps heading into it from close by, because keys still held from before the camera turned would send the
-- character straight back. It is only a moment, so holding back on purpose returns through the portal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)

-- Body measurements from the root's centre, in studs. Fixed, because the limbs' real positions are animated.
local HALF_WIDTH = 1
local HEAD_HEIGHT = 1.5

local MIN_ENTRY_SPEED = 0.5 -- ignores the jitter of a body at rest
local MIN_PUSH = 0.2 -- how directly the player must push at the wall, 0 to 1, when pressed against it
local STALE_INPUT_TIME = 0.2 -- seconds for the camera turn to reach the movement keys, even at a low frame rate
local AWAY = 1 -- distance from the portal just left at which it works again
local SAME_DIRECTION = 1e-3
local ALONG_WALL = Vector3.new(1, 1, 0) -- drops the part of a portal-space vector that points through the wall

type Portal = PortalMath.Portal

local Travel = {}

-- How far the root must be from the wall, along its normal, for an upright body to clear it.
-- A leaning wall reaches out towards the feet or the head.
local function reach(portal: Portal, footDepth: number): number
	local lean = portal.cframe.LookVector.Y
	return Config.BodyRadius + math.max(footDepth * lean, -HEAD_HEIGHT * lean)
end

local function heading(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

-- The turn about world Y from facing into `entry` to facing out of `exit`.
local function turnBetween(entry: CFrame, exit: CFrame): number
	local turn = heading(exit.LookVector) - heading(-entry.LookVector)
	-- Into -pi to pi, with a half turn always the same sign.
	return (turn + math.pi + SAME_DIRECTION) % (2 * math.pi) - math.pi - SAME_DIRECTION
end

-- When this step the body gets to the portal, and where in the opening it is then. nil if it doesn't.
local function arrival(
	portal: Portal,
	root: BasePart,
	footDepth: number,
	gap: number,
	inwardSpeed: number,
	deltaTime: number
): (number?, Vector3)
	local isBehind = PortalMath.signedDistance(portal, root.Position) < 0
	if isBehind or gap > math.max(inwardSpeed, 0) * deltaTime then
		return nil, Vector3.zero
	end
	local side = portal.size.X / 2 - HALF_WIDTH
	local bottom = -portal.size.Y / 2 + footDepth
	local top = math.max(bottom, portal.size.Y / 2 - HEAD_HEIGHT)
	local start = portal.cframe:PointToObjectSpace(root.Position) * ALONG_WALL
	local along = portal.cframe:VectorToObjectSpace(root.AssemblyLinearVelocity) * ALONG_WALL

	-- Usually it is in front of the opening on reaching the wall. A fast fall down the wall can also pass the
	-- whole opening within one step, so try the moment it is closest to the middle too.
	local touch = if gap > 0 then math.min(gap / inwardSpeed, deltaTime) else 0
	local toMiddle = Vector3.new(0, (bottom + top) / 2, 0) - start
	local passing = if along.Magnitude > 0 then toMiddle:Dot(along) / along:Dot(along) else 0
	for _, after in { touch, math.clamp(passing, touch, deltaTime) } do
		local at = start + along * after
		local inside = Vector3.new(math.clamp(at.X, -side, side), math.clamp(at.Y, bottom, top), 0)
		if (inside - at).Magnitude <= Config.EntryForgiveness then
			return after, inside
		end
	end
	return nil, Vector3.zero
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

local function go(
	root: BasePart,
	entry: Portal,
	exit: Portal,
	exitName: string,
	inside: Vector3,
	footDepth: number
)
	local through = PortalMath.transform(entry.cframe, exit.cframe)
	local position = through * (entry.cframe * inside) + exit.cframe.LookVector * reach(exit, footDepth)
	local turn = turnBetween(entry.cframe, exit.cframe)
	local velocity = root.AssemblyLinearVelocity

	-- Only the turn about Y, so the body stays upright whatever the walls do. This moves the whole assembly.
	root.CFrame = CFrame.new(position) * CFrame.Angles(0, turn, 0) * root.CFrame.Rotation
	root.AssemblyLinearVelocity = through:VectorToWorldSpace(velocity)

	root:SetAttribute("PortalExit", exitName)
	root:SetAttribute("PortalExitUntil", time() + STALE_INPUT_TIME)
	root:SetAttribute("PortalYaw", root:GetAttribute("PortalYaw") :: number + turn)
	root:SetAttribute("PortalTrips", root:GetAttribute("PortalTrips") :: number + 1)
end

function Travel.step(humanoid: Humanoid, root: BasePart, deltaTime: number)
	local velocity = root.AssemblyLinearVelocity
	local footDepth = humanoid.HipHeight + root.Size.Y / 2
	local ignored = root:GetAttribute("PortalExit")

	-- The portal reached first, and by name when two are reached together, as in a corner. The order of getPlaced
	-- can differ between client and server.
	local soonest = math.huge
	local entry: PortalRegistry.PlacedPortal? = nil
	local inside = Vector3.zero
	for _, portal in PortalRegistry.getPlaced() do
		if not portal.exit then
			continue
		end
		local inward = -portal.cframe.LookVector
		local inwardSpeed = velocity:Dot(inward)
		local isPushing = humanoid.MoveDirection:Dot(inward) > MIN_PUSH
		local gap = PortalMath.signedDistance(portal, root.Position) - reach(portal, footDepth)

		if portal.part.Name == ignored then
			local isRecent = time() < root:GetAttribute("PortalExitUntil") :: number
			if isRecent and gap < AWAY and (isPushing or inwardSpeed > MIN_ENTRY_SPEED) then
				continue
			end
			root:SetAttribute("PortalExit", "")
		end
		if inwardSpeed > MIN_ENTRY_SPEED or (isPushing and inwardSpeed > -MIN_ENTRY_SPEED) then
			local after, at = arrival(portal, root, footDepth, gap, inwardSpeed, deltaTime)
			local isFirst = after ~= nil
				and (after < soonest or (after == soonest and entry and portal.part.Name < entry.part.Name))
			if after and isFirst and isPathClear(root, portal.cframe * at - inward * 0.1) then
				soonest, entry, inside = after, portal, at
			end
		end
	end

	if entry and entry.exit then
		local exit = entry.exit :: PortalRegistry.PlacedPortal
		go(root, entry, exit, exit.part.Name, inside, footDepth)
	end
end

return Travel
