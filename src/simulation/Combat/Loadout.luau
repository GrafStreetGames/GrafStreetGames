--!strict
-- Which weapons a character carries. The server alone decides: it copies the
-- player's choice onto the character, and the client only reads it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)
local PortalState = require(ReplicatedStorage.Shared.PortalState)
local WeaponState = require(script.Parent.WeaponState)

local Loadout = {}

local indices: { [string]: number } = {}
for index, weapon in Combat.Weapons do
	indices[weapon.name] = index
end

local function number(object: Instance, key: string): number
	local value = object:GetAttribute(key)
	return if type(value) == "number" then value else 0
end

-- The player's choice for one slot, or the default. Server only.
local function chosen(player: Player, slot: "Primary" | "Sidearm"): number
	local list = if slot == "Primary" then Config.Slots.Primary else Config.Slots.Sidearm
	local default = if slot == "Primary" then Config.Default.Primary else Config.Default.Sidearm
	local value = player:GetAttribute("LoadoutNext" .. slot)
	local name = if LoadoutInfo.isChoice(list, value) then value :: string else default
	return indices[name]
end

local function chosenGadget(player: Player): string
	local value = player:GetAttribute("LoadoutNextGadget")
	return if LoadoutInfo.isChoice(Config.Slots.Gadget, value) then value :: string else Config.Default.Gadget
end

-- Whether a new kit would reach this life. Reads only, so the menu can use it too.
function Loadout.swapOpen(character: Model, humanoid: Humanoid, root: BasePart, now: number): boolean
	local spawned = character:GetAttribute("LoadoutSpawn")
	if typeof(spawned) ~= "Vector3" or character:GetAttribute("LoadoutLocked") == true then
		return false
	end
	return number(PortalState(root), "PortalTrips") == 0
		and not LoadoutInfo.swapClosed(
			now,
			number(character, "LoadoutDeadline"),
			(root.Position - spawned).Magnitude,
			Config.FreeSwap.distance,
			number(humanoid, "CombatShot") + number(character, "GadgetUses"),
			number(humanoid, "CombatHurtCount")
		)
end

-- Puts a kit in the character's hands, fresh. This does not go through the
-- normal weapon switch, which would save the old weapon's ammo.
local function equip(character: Model, humanoid: Humanoid, primary: number, sidearm: number, readyAt: number)
	character:SetAttribute("LoadoutPrimary", primary)
	character:SetAttribute("LoadoutSidearm", sidearm)
	for index = 1, #Combat.Weapons do
		character:SetAttribute(`CombatAmmo{index}`, nil)
		character:SetAttribute(`CombatReserve{index}`, nil)
		character:SetAttribute(`CombatReady{index}`, nil)
	end
	humanoid:SetAttribute("CombatWeapon", primary)
	humanoid:SetAttribute("CombatAmmo", nil)
	humanoid:SetAttribute("CombatReserve", nil)
	humanoid:SetAttribute("CombatReloadUntil", 0)
	humanoid:SetAttribute("CombatEquipUntil", readyAt)
	humanoid:SetAttribute("CombatNextFire", 0)
	humanoid:SetAttribute("CombatBurstLeft", 0)
	humanoid:SetAttribute("CombatBurstAt", 0)
	humanoid:SetAttribute("CombatADS", false)
end

local function decide(player: Player, character: Model, humanoid: Humanoid, root: BasePart, now: number)
	if character:GetAttribute("LoadoutPrimary") == nil then
		equip(character, humanoid, chosen(player, "Primary"), chosen(player, "Sidearm"), 0)
		character:SetAttribute("LoadoutGadget", chosenGadget(player))
		character:SetAttribute("LoadoutSpawn", root.Position)
		return
	end
	if Config.AllWeapons or character:GetAttribute("LoadoutLocked") == true then
		return
	end
	if not Loadout.swapOpen(character, humanoid, root, now) then
		character:SetAttribute("LoadoutLocked", true)
		return
	end
	-- The clock only starts once they move off, so a slow loader keeps the swap.
	local spawned = character:GetAttribute("LoadoutSpawn") :: Vector3
	local moved = (root.Position - spawned) * Vector3.new(1, 0, 1)
	if character:GetAttribute("LoadoutDeadline") == nil and moved.Magnitude > Config.FreeSwap.still then
		character:SetAttribute("LoadoutDeadline", now + Config.FreeSwap.seconds)
	end
	local gadget = chosenGadget(player)
	if character:GetAttribute("LoadoutGadget") ~= gadget then
		character:SetAttribute("LoadoutGadget", gadget)
	end
	local primary, sidearm = chosen(player, "Primary"), chosen(player, "Sidearm")
	if primary ~= number(character, "LoadoutPrimary") or sidearm ~= number(character, "LoadoutSidearm") then
		equip(character, humanoid, primary, sidearm, now + Combat.Weapons[primary].equipTime)
	end
end

-- Call before the weapon step. Returns nil while the server's choice has not
-- reached this client: skip the weapon then, and never guess.
function Loadout.step(
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	now: number
): WeaponState.Carry?
	if RunService:IsServer() then
		decide(player, character, humanoid, root, now)
	end
	local primary = character:GetAttribute("LoadoutPrimary")
	local sidearm = character:GetAttribute("LoadoutSidearm")
	if type(primary) ~= "number" or type(sidearm) ~= "number" then
		return nil
	end
	return {
		slots = if Config.AllWeapons then nil else { primary, sidearm },
		infiniteReserve = Config.InfiniteReserve,
	}
end

return Loadout
