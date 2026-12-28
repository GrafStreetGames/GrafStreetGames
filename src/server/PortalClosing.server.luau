--!strict
-- Closes a player's portals when they die and when they leave, so that the gates are free again. A pair with
-- someone going through stays a moment longer. A closed portal fades out on every screen as usual.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared.Config.Portals)
local PortalClosing = require(shared.PortalClosing)
local PortalHosts = require(shared.PortalHosts)
local PortalRegistry = require(shared.PortalRegistry)
local PortalState = require(shared.PortalState)

type Pending = {
	owner: number,
	left: boolean, -- the parts go with their owner
	since: number,
	portals: { { part: BasePart, count: any } },
}

local weak = { __mode = "k" }
local counted: { [Model]: boolean } = setmetatable({}, weak) :: any
local hadRoot: { [Model]: boolean } = setmetatable({}, weak) :: any
local pending: { Pending } = {}

local function isDead(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		hadRoot[character] = true
	elseif hadRoot[character] then
		-- The engine destroys parts that fall below its limit.
		return true
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	return humanoid.Health <= 0 or (root ~= nil and root:GetAttribute("CombatHealth") == 0)
end

local function close(userId: number, left: boolean)
	local container = PortalRegistry.getContainer()
	if not container then
		return
	end
	local portals = {}
	for _, part in container:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("OwnerId") == userId then
			if left or part:GetAttribute("Placed") == true then
				table.insert(portals, { part = part, count = part:GetAttribute("PlacedCount") })
			end
		end
	end
	if #portals > 0 then
		table.insert(pending, { owner = userId, left = left, since = time(), portals = portals })
	end
end

-- The openings that living bodies are partly in. See PortalInside in Simulation.Portals.Travel.
local function insides(): { CFrame }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and not isDead(character) then
			local inside = PortalState(root):GetAttribute("PortalInside")
			if typeof(inside) == "CFrame" then
				table.insert(list, inside)
			end
		end
	end
	return list
end

local function finish(entry: Pending)
	for _, portal in entry.portals do
		if entry.left then
			portal.part:Destroy()
		elseif portal.part:GetAttribute("PlacedCount") == portal.count then -- not placed again since
			portal.part:SetAttribute("Placed", false)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	close(player.UserId, true)
end)
-- Someone back before the wait is over must not have the old portals next to the new ones.
Players.PlayerAdded:Connect(function(player)
	for index = #pending, 1, -1 do
		if pending[index].owner == player.UserId then
			finish(table.remove(pending, index) :: Pending)
		end
	end
end)

-- A portal whose shuttle is gone is not listed any more: close it.
local function sweepHosts()
	local container = PortalRegistry.getContainer()
	if not container then
		return
	end
	for _, part in container:GetChildren() do
		local rides = part:GetAttribute("Rides")
		if type(rides) == "string" and rides ~= "" and part:GetAttribute("Placed") == true then
			if not PortalHosts.get(rides) then
				part:SetAttribute("Placed", false)
			end
		end
	end
end

RunService.PostSimulation:Connect(function()
	sweepHosts()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and not counted[character] and isDead(character) then
			counted[character] = true
			if Config.CloseOnOwnerDeath then
				close(player.UserId, false)
			end
		end
	end
	if #pending == 0 then
		return
	end
	local bodies = insides()
	for index = #pending, 1, -1 do
		local entry = pending[index]
		local openings = {}
		for _, portal in entry.portals do
			if portal.part:GetAttribute("Placed") == true then
				table.insert(openings, portal.part.CFrame)
			end
		end
		if PortalClosing.mayClose(openings, bodies, time() - entry.since, Config.CloseHold) then
			finish(entry)
			table.remove(pending, index)
		end
	end
end)
