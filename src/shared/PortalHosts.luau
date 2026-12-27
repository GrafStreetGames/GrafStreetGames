--!strict
-- The moving panels that take portals: the undersides of the shuttles, by part name. Both sides fill the list from
-- the same tags, so the simulation can look a portal's host up by the name in its "Rides" attribute.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)

local SURFACE_TAG = "PortalSurface" -- set by the bake, see docs/MAP.md

local hosts: { [string]: BasePart } = {}

local PortalHosts = {}

function PortalHosts.isEnabled(): boolean
	return Config.UndersidePortals or workspace:GetAttribute("UndersidePortals") == true
end

local function isHost(part: Instance): boolean
	return part:IsA("BasePart")
		and part:GetAttribute("Moving") == true
		and part:GetAttribute("Facing") == "down"
end

-- Calls `added` for every host there is and every one to come.
function PortalHosts.watch(added: (BasePart) -> ())
	local function take(part: Instance)
		if isHost(part) then
			added(part :: BasePart)
		end
	end
	CollectionService:GetInstanceAddedSignal(SURFACE_TAG):Connect(take)
	for _, part in CollectionService:GetTagged(SURFACE_TAG) do
		take(part)
	end
end

-- Starts filling the list `get` reads. Call it in Setup: signals can't be connected inside a simulation step.
function PortalHosts.start()
	PortalHosts.watch(function(part)
		hosts[part.Name] = part
	end)
end

function PortalHosts.get(name: string): BasePart?
	local part = hosts[name]
	return if part and part:IsDescendantOf(workspace) then part else nil
end

return PortalHosts
