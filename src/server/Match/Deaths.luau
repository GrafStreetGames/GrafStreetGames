--!strict
-- Says who gets the kill, counts it and tells the clients.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(shared.Config.Combat)
local Config = require(shared.Config.Match)
local Loadout = require(shared.Config.Loadout)
local MatchRules = require(shared.MatchRules)
local Roster = require(script.Parent.Roster)
local State = require(script.Parent.State)

local Deaths = {}

-- What the server last saw on a living body. A player who leaves takes the body and the team with them before
-- PlayerRemoving runs, so the kill is decided from this.
type Wounds = {
	character: Model,
	hurtBy: number?,
	hurtAt: number?,
	killedBy: number?,
	weapon: string?,
	head: boolean,
	distance: number?,
}

local seen: { [Player]: Wounds } = {}

local counted: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function number(value: unknown): number?
	return if type(value) == "number" then value else nil
end

-- Notes who has hit this body. A body that is already gone keeps what was last seen.
function Deaths.watch(player: Player, character: Model)
	local last = seen[player]
	local wounds: Wounds = if last and last.character == character
		then last
		else {
			character = character,
			hurtBy = nil,
			hurtAt = nil,
			killedBy = nil,
			weapon = nil,
			head = false,
			distance = nil,
		}
	seen[player] = wounds
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local weapon = humanoid:GetAttribute("CombatEliminatedWith")
	wounds.hurtBy = number(humanoid:GetAttribute("CombatHurtBy"))
	wounds.hurtAt = number(humanoid:GetAttribute("CombatHurtAt"))
	wounds.killedBy = number(humanoid:GetAttribute("CombatEliminatedBy"))
	wounds.weapon = if type(weapon) == "string" then weapon else nil
	wounds.head = humanoid:GetAttribute("CombatEliminatedHead") == true
	wounds.distance = number(humanoid:GetAttribute("CombatEliminatedDistance"))
end

function Deaths.forget(player: Player)
	seen[player] = nil
end

local function recentAttacker(wounds: Wounds): number?
	-- Health stamps the hit with time(), not server time. Studio's test players have negative ids.
	return MatchRules.creditedAttacker(wounds.hurtBy, wounds.hurtAt, time(), Config.FallCredit)
end

-- True when the player was hurt recently enough that leaving now would dodge the kill.
function Deaths.underFire(player: Player): boolean
	local wounds = seen[player]
	return wounds ~= nil and recentAttacker(wounds) ~= nil
end

-- Returns the killer, when there is one still here. `live` is false outside the match itself: no counting.
-- `left` is a victim who left under fire.
function Deaths.record(victim: Player, character: Model, live: boolean, left: boolean?): Player?
	if counted[character] then
		return nil
	end
	counted[character] = true
	Deaths.watch(victim, character)
	local wounds = seen[victim]
	local killer: number?, weapon: string?, head, distance: number? = nil, nil, false, nil
	local kind = "fall"
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetAttribute("PracticeDefeat") then
		kind = "bot"
	elseif wounds.killedBy then
		killer, kind = wounds.killedBy, "shot"
		weapon, head, distance = wounds.weapon, wounds.head, wounds.distance
	else
		killer = recentAttacker(wounds)
		kind = if left then "left" else "fall"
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
	-- From the roster: a leaver has no team left.
	local _, victimSide = Roster.info(victim.UserId)
	if live then
		Roster.count(victim, "deaths")
		if attacker and Roster.side(attacker) ~= victimSide then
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
		victimSide = victimSide,
		killer = killer,
		killerName = if kind == "bot" and humanoid
			then humanoid:GetAttribute("PracticeDefeat")
			else killerName,
		killerSide = killerSide,
		weapon = weapon,
		head = head,
		distance = distance,
		kind = kind,
	})
	return attacker
end

return Deaths
