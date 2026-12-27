--!strict
-- Takes loadout requests. A good one is remembered on the Player and read by
-- the simulation; anything else is dropped whole. Nothing is saved between visits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)

local windows: { [Player]: { started: number, count: number } } = {}

local remote = Instance.new("RemoteEvent")
remote.Name = "LoadoutRequest"

remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
	-- Count every call, malformed ones included, before looking inside it.
	local now = os.clock()
	local window = windows[player]
	if not window or now - window.started >= 1 then
		window = { started = now, count = 0 }
		windows[player] = window
	end
	window.count += 1
	if window.count > Config.Requests.perSecond or select("#", ...) ~= 3 then
		return
	end
	local primary, sidearm, gadget = ...
	if
		not LoadoutInfo.isChoice(Config.Slots.Primary, primary)
		or not LoadoutInfo.isChoice(Config.Slots.Sidearm, sidearm)
		or not LoadoutInfo.isChoice(Config.Slots.Gadget, gadget)
	then
		return
	end
	player:SetAttribute("LoadoutNextPrimary", primary)
	player:SetAttribute("LoadoutNextSidearm", sidearm)
	player:SetAttribute("LoadoutNextGadget", gadget)
end)

Players.PlayerRemoving:Connect(function(player)
	windows[player] = nil
end)

remote.Parent = ReplicatedStorage
