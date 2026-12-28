--!strict
-- Which weapons a character carries. The server alone decides: it copies the
-- player's choice onto the character, and the client only reads it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)
local WeaponState = require(script.Parent.WeaponState)

local Loadout = {}

local indices: { [string]: number } = {}
for index, weapon in Combat.Weapons do
	indices[weapon.name] = index
end

-- Use the same inventory as ordinary weapon switching. Updating a slot
-- never rewrites ammo, attack IDs, gadget cooldowns or an ongoing reload.
local function decide(player: Player, character: Model, humanoid: Humanoid)
	local fresh = character:GetAttribute("LoadoutPrimary") == nil
	if Config.AllWeapons and not fresh then
		return
	end
	for slot, list in Config.Slots do
		local value = player:GetAttribute("LoadoutNext" .. slot)
		local name = if LoadoutInfo.isChoice(list, value) then value :: string else Config.Default[slot]
		local selection = if slot == "Gadget" then name else indices[name]
		local key = "Loadout" .. slot
		if character:GetAttribute(key) ~= selection then
			character:SetAttribute(key, selection)
		end
		if fresh and slot == "Primary" then
			humanoid:SetAttribute("CombatWeapon", selection)
		end
	end
end

-- Call before the weapon step. Returns nil while the server's choice has not
-- reached this client: skip the weapon then, and never guess.
function Loadout.step(
	player: Player,
	character: Model,
	humanoid: Humanoid,
	_root: BasePart,
	_now: number
): WeaponState.Carry?
	if RunService:IsServer() then
		decide(player, character, humanoid)
	end
	local primary = character:GetAttribute("LoadoutPrimary")
	local sidearm = character:GetAttribute("LoadoutSidearm")
	local special = character:GetAttribute("LoadoutSpecial")
	if type(primary) ~= "number" or type(sidearm) ~= "number" or type(special) ~= "number" then
		return nil
	end
	-- Replace the held weapon in its own slot. Edits to the other slots
	-- leave it alone, even if it's mid-burst. The weapon step handles the draw.
	local active = humanoid:GetAttribute("CombatWeapon")
	local replacement = nil
	if type(active) == "number" and active ~= primary and active ~= sidearm and active ~= special then
		local weapon = Combat.Weapons[active]
		if weapon then
			replacement = if table.find(Config.Slots.Special, weapon.name)
				then special
				elseif table.find(Config.Slots.Sidearm, weapon.name) then sidearm
				else primary
		end
	end
	return {
		slots = if Config.AllWeapons then nil else { primary, sidearm, special },
		replacement = replacement,
		infiniteReserve = Config.InfiniteReserve,
	}
end

return Loadout
