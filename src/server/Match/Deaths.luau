--!strict
-- Says who gets the kill, counts it and tells the clients.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(shared.Config.Combat)
local Config = require(shared.Config.Match)
local Loadout = require(shared.Config.Loadout)
local Roster = require(script.Parent.Roster)
local State = require(script.Parent.State)

local Deaths = {}

local counted: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function recentAttacker(humanoid: Humanoid): number?
	local by, at = humanoid:GetAttribute("CombatHurtBy"), humanoid:GetAttribute("CombatHurtAt")
	-- Health stamps the hit with time(), not server time. Studio's test players have negative ids.
	if type(by) == "number" and type(at) == "number" and time() - at <= Config.FallCredit then
		return by
	end
	return nil
end

-- True when the character was hurt recently enough that leaving now would dodge the kill.
function Deaths.underFire(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and recentAttacker(humanoid) ~= nil
end

-- Returns the killer, when there is one still here. `live` is false outside the match itself: no counting.
-- `left` is a victim who left under fire.
function Deaths.record(victim: Player, character: Model, live: boolean, left: boolean?): Player?
	if counted[character] then
		return nil
	end
	counted[character] = true
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local killer: number?, weapon: string?, head, distance: number? = nil, nil, false, nil
	local kind = "fall"
	if humanoid then
		local by = humanoid:GetAttribute("CombatEliminatedBy")
		if type(by) == "number" then
			killer, kind = by, "shot"
			local name = humanoid:GetAttribute("CombatEliminatedWith")
			weapon = if type(name) == "string" then name else nil
			head = humanoid:GetAttribute("CombatEliminatedHead") == true
			local studs = humanoid:GetAttribute("CombatEliminatedDistance")
			distance = if type(studs) == "number" then studs else nil
		else
			killer = recentAttacker(humanoid)
			kind = if left then "left" else "fall"
		end
	end
	if killer == victim.UserId then
		killer, kind = nil, "self"
	end
	-- A shot with a weapon that no longer exists shows no name.
	if weapon then
		local known = (Loadout.Gadgets :: any)[weapon] ~= nil
		for _, entry in Combat.Weapons do
			known = known or entry.name == weapon
		end
		weapon = if known then weapon else nil
	end
	local attacker = if killer then Players:GetPlayerByUserId(killer) else nil
	if live then
		Roster.count(victim, "deaths")
		if attacker and Roster.side(attacker) ~= Roster.side(victim) then
			Roster.count(attacker, "kills")
		end
	end
	-- Names go along: either of the two may be gone before the message is read.
	local killerName, killerSide = nil, ""
	if killer then
		killerName, killerSide = Roster.info(killer)
	end
	State.feed:FireAllClients({
		victim = victim.UserId,
		victimName = victim.DisplayName,
		victimSide = Roster.side(victim),
		killer = killer,
		killerName = killerName,
		killerSide = killerSide,
		weapon = weapon,
		head = head,
		distance = distance,
		kind = kind,
	})
	return attacker
end

return Deaths
