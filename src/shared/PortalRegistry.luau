--!strict
-- Finds the portals that exist right now. Portals have no ownership in play: everyone can use every pair.
-- An owner only decides which two portals are linked and whose placement replaces them.
--
-- Each portal is one anchored part in Workspace.Portals, created by the server and moved by the simulation:
--   CFrame, Size.X, Size.Y   the opening, using PortalMath's convention
--   OwnerId: number, Slot: "A" | "B", Placed: boolean   attributes
--   PlacedCount: number   goes up with every placement, so a new place is told from a moving one
--   Rides: string, RideOffset: CFrame   the panel under a shuttle it is on ("" for none), and where on it. Such a
--     portal is where the panel is now: read `cframe` here, not the part's, which stays where it was placed.

local PortalHosts = require(script.Parent.PortalHosts)
local PortalMath = require(script.Parent.PortalMath)

export type PlacedPortal = PortalMath.Portal & { part: BasePart, host: BasePart? }

local PortalRegistry = {}

PortalRegistry.ContainerName = "Portals"

function PortalRegistry.getContainer(): Model?
	return workspace:FindFirstChild(PortalRegistry.ContainerName) :: Model?
end

-- Every placed portal, with `exit` set when both ends are down. Reads only, so it is safe in the simulation.
function PortalRegistry.getPlaced(): { PlacedPortal }
	local placed: { PlacedPortal } = {}
	local waiting: { [number]: PlacedPortal } = {}
	local container = PortalRegistry.getContainer()
	if not container then
		return placed
	end
	for _, part in container:GetChildren() do
		local owner = part:GetAttribute("OwnerId")
		if not part:IsA("BasePart") or type(owner) ~= "number" or part:GetAttribute("Placed") ~= true then
			continue
		end
		local cframe, host = part.CFrame, nil :: BasePart?
		local rides = part:GetAttribute("Rides")
		if type(rides) == "string" and rides ~= "" then
			host = PortalHosts.get(rides)
			if not host then
				continue
			end
			cframe = host.CFrame * (part:GetAttribute("RideOffset") :: CFrame)
		end
		local portal: PlacedPortal = {
			part = part,
			host = host,
			cframe = cframe,
			size = Vector2.new(part.Size.X, part.Size.Y),
			exit = nil,
		}
		local other = waiting[owner]
		if other then
			portal.exit, other.exit = other, portal
		else
			waiting[owner] = portal
		end
		table.insert(placed, portal)
	end
	return placed
end

local GATE_DEPTH = 3 -- a gate's panel is thin, and past it a ray meets the wall that carries it
local LEAD = 0.25 -- seconds ahead that count as being on the way in

-- Whether what this ray hit is a linked opening, or the wall around one that a body at `from` is about to enter.
-- To movement that is no wall: nothing to run on, turn onto, kick off or climb.
function PortalRegistry.isWayThrough(hit: RaycastResult, from: Vector3, velocity: Vector3): boolean
	for _, portal in PortalRegistry.getPlaced() do
		local gap = PortalMath.signedDistance(portal, hit.Position)
		if
			portal.exit
			and gap < 0.1
			and gap > -GATE_DEPTH
			and hit.Normal:Dot(portal.cframe.LookVector) > 0.9
			and (
				PortalMath.crossing(portal, from, (hit.Position - from) * 1.05)
				or PortalMath.crossing(portal, from, velocity * LEAD)
				-- Already in the opening, which is only possible on the way through.
				or PortalMath.signedDistance(portal, from) <= 0
			)
		then
			return true
		end
	end
	return false
end

return PortalRegistry
