--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Combat)
local Health = {}

local function numberAttribute(root: BasePart, key: string, default: number): number
	local value = root:GetAttribute(key)
	return if type(value) == "number" then value else default
end

function Health.step(root: BasePart, now: number, dt: number): boolean
	local hp = numberAttribute(root, "CombatHealth", Config.MaxHealth)
	if hp <= 0 then
		return false
	end
	local injured = root:GetAttribute("CombatHurtAt")
	if type(injured) == "number" and now >= injured + Config.RegenDelay then
		hp = math.min(Config.MaxHealth, hp + Config.RegenRate * dt)
	end
	root:SetAttribute("CombatHealth", hp)
	return true
end

-- Called only on the server. A shot can hit several characters, but each
-- victim receives one aggregate hit and the shooter gets a single confirmation.
function Health.resolve(
	player: Player,
	root: BasePart,
	hits: { [BasePart]: { damage: number, headshot: boolean, direction: Vector3 } },
	now: number
)
	local total, critical, lethal = 0, false, false
	for victim, hit in hits do
		local model = victim.Parent
		if not model or not model:IsA("Model") or model == player.Character then
			continue
		end
		local target = Players:GetPlayerFromCharacter(model)
		if not target and model:GetAttribute("CombatTarget") ~= true then
			continue
		end
		if
			target
			and not Config.FriendlyFire
			and not player.Neutral
			and not target.Neutral
			and player.Team ~= nil
			and target.Team == player.Team
		then
			continue
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or model:FindFirstChildOfClass("ForceField") then
			continue
		end
		if RunService:GetPredictionStatus(victim) == Enum.PredictionStatus.None then
			continue
		end
		local hp = numberAttribute(victim, "CombatHealth", Config.MaxHealth)
		if hp <= 0 then
			continue
		end
		local dealt = math.min(hp, hit.damage)
		victim:SetAttribute("CombatHealth", hp - dealt)
		victim:SetAttribute("CombatHurtAt", now)
		victim:SetAttribute("CombatHurtDirection", hit.direction)
		victim:SetAttribute("CombatHurtCount", numberAttribute(victim, "CombatHurtCount", 0) + 1)
		total += dealt
		critical = critical or hit.headshot
		if dealt >= hp then
			lethal = true
			victim:SetAttribute("CombatEliminatedBy", player.UserId)
			if target then
				root:SetAttribute("CombatKills", numberAttribute(root, "CombatKills", 0) + 1)
			end
		end
	end
	if total > 0 then
		root:SetAttribute("CombatHitDamage", total)
		root:SetAttribute("CombatHeadshot", critical)
		root:SetAttribute("CombatKill", lethal)
		root:SetAttribute("CombatHitCount", numberAttribute(root, "CombatHitCount", 0) + 1)
	end
end

function Health.mirror()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local hp = root and root:GetAttribute("CombatHealth")
		if humanoid and humanoid.Health > 0 and type(hp) == "number" then
			if humanoid.MaxHealth ~= Config.MaxHealth then
				humanoid.MaxHealth = Config.MaxHealth
			end
			if humanoid.Health ~= hp then
				humanoid.Health = hp
			end
		end
	end
end

return Health
