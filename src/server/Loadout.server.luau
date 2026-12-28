--!strict
-- Takes loadout requests. A good one is remembered on the Player and read by
-- the simulation; anything else is dropped whole. Nothing is saved between visits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)

local windows: { [Player]: { started: number, count: number } } = {}

-- Each life starts with a free swap. Death-screen selections set only the
-- next kit and cannot consume the next life's first change.
local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		player:SetAttribute("LoadoutReadyAt", nil)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end

local function chosen(player: Player, slot: Config.Slot): string
	local value = player:GetAttribute("LoadoutNext" .. slot)
	return if LoadoutInfo.isChoice(Config.Slots[slot], value) then value :: string else Config.Default[slot]
end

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
	if window.count > Config.Requests.perSecond or select("#", ...) ~= 4 then
		return
	end
	local primary, sidearm, special, gadget = ...
	if
		not LoadoutInfo.isChoice(Config.Slots.Primary, primary)
		or not LoadoutInfo.isChoice(Config.Slots.Sidearm, sidearm)
		or not LoadoutInfo.isChoice(Config.Slots.Special, special)
		or not LoadoutInfo.isChoice(Config.Slots.Gadget, gadget)
	then
		return
	end
	-- A retry or the same kit again never extends the deadline.
	if
		primary == chosen(player, "Primary")
		and sidearm == chosen(player, "Sidearm")
		and special == chosen(player, "Special")
		and gadget == chosen(player, "Gadget")
	then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:GetAttribute("CombatHealth") ~= 0 then
		local serverNow = Workspace:GetServerTimeNow()
		if LoadoutInfo.cooldownRemaining(serverNow, player:GetAttribute("LoadoutReadyAt")) > 0 then
			return
		end
		player:SetAttribute("LoadoutReadyAt", serverNow + Config.SwapCooldown)
	end
	player:SetAttribute("LoadoutNextPrimary", primary)
	player:SetAttribute("LoadoutNextSidearm", sidearm)
	player:SetAttribute("LoadoutNextSpecial", special)
	player:SetAttribute("LoadoutNextGadget", gadget)
end)

Players.PlayerRemoving:Connect(function(player)
	windows[player] = nil
end)

remote.Parent = ReplicatedStorage
