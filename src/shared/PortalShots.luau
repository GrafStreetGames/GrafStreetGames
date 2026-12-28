--!strict
-- What a shot may do with portals. Reads only and keeps no state, so it runs on the server, in the simulation and
-- in client effects.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)

local PAST_PLANE = 0.2 -- a body can rest slightly past the plane, see Travel
local NEAR_BODY = 3 -- only a body this close to the plane can have its eye through it

local PortalShots = {}

local function mayUse(attacker: Player, part: BasePart): boolean
	local rule: string = Config.ShotsThrough
	if rule == "Everyone" then
		return true
	elseif rule == "Nobody" then
		return false
	end
	local ownerId = part:GetAttribute("OwnerId")
	if ownerId == attacker.UserId then
		return true
	end
	if rule ~= "Team" or attacker.Neutral or attacker.Team == nil then
		return false
	end
	local owner = game:GetService("Players"):GetPlayerByUserId(ownerId :: number)
	return owner ~= nil and not owner.Neutral and owner.Team == attacker.Team
end

-- The portals this player's shots may pass through, out of PortalRegistry.getPlaced(). The rest are plain wall.
function PortalShots.open(attacker: Player, placed: { any }): { PortalMath.Portal }
	local open: { PortalMath.Portal } = {}
	for _, portal in placed do
		if portal.exit and mayUse(attacker, portal.part) then
			table.insert(open, portal)
		end
	end
	return open
end

-- Whether a body is close enough to a linked opening that a trip could be a step or two away.
function PortalShots.isNear(placed: { any }, position: Vector3): boolean
	for _, portal in placed do
		if portal.exit and (position - portal.cframe.Position).Magnitude < Config.AimMemoryRange then
			return true
		end
	end
	return false
end

-- The camera turns only on the next drawn frame, so just after a trip the aim can still be the one from before.
-- `seen` is the last aim taken as current and `turned` how far portals have turned the player since, in radians.
-- After a trip with an end facing down the camera is set to `face` instead of turned, so that is the other choice.
-- Returns the aim to use, and whether it was still the old one.
function PortalShots.freshLook(
	look: Vector3,
	seen: Vector3,
	turned: number,
	face: Vector3?
): (Vector3, boolean)
	if face and face ~= Vector3.zero then
		if look:Dot(seen) <= look:Dot(face) then
			return look, false
		end
		return face, true
	end
	local turn = CFrame.Angles(0, turned, 0)
	-- Closer to the old aim than to the old aim turned: the camera has not turned yet. The mouse may have moved.
	if look:Dot(seen) <= look:Dot(turn * seen) then
		return look, false
	end
	return turn * look, true
end

-- Where a shot really starts. The eye is ahead of the body's middle, so it can be through a portal's plane while the
-- body is still in front of it (or the other way round, walking out backwards). The shot then leaves from the far side.
function PortalShots.fromEye(
	portals: { PortalMath.Portal },
	body: Vector3,
	eye: Vector3,
	ray: Vector3
): (Vector3, Vector3)
	for _, portal in portals do
		local exit = portal.exit
		-- A pair with an end facing down does not carry a body or an eye straight through.
		if
			not exit
			or math.abs(portal.cframe.LookVector.Y) > 0.9
			or math.abs(exit.cframe.LookVector.Y) > 0.9
			or PortalMath.signedDistance(portal, body) <= -PAST_PLANE
			or PortalMath.signedDistance(portal, eye) >= 0
			or PortalMath.signedDistance(portal, body) >= NEAR_BODY
		then
			continue
		end
		local at = portal.cframe:PointToObjectSpace(eye)
		if (at.X / portal.size.X) ^ 2 + (at.Y / portal.size.Y) ^ 2 > 0.25 then
			continue
		end
		local through = PortalMath.transform(portal.cframe, exit.cframe)
		return through * eye, (through:VectorToWorldSpace(ray))
	end
	return eye, ray
end

return PortalShots
