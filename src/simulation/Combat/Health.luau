--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Combat)
local Health = {}

local function numberAttribute(root: Instance, key: string, default: number): number
	local value = root:GetAttribute(key)
	return if type(value) == "number" then value else default
end

function Health.step(root: BasePart, now: number, dt: number): boolean
	local hp = numberAttribute(root, "CombatHealth", Config.MaxHealth)
	if hp <= 0 then
		return false
	end
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local injured = humanoid and humanoid:GetAttribute("CombatHurtAt")
	if type(injured) == "number" and now >= injured + Config.RegenDelay then
		hp = math.min(Config.MaxHealth, hp + Config.RegenRate * dt)
	end
	root:SetAttribute("CombatHealth", hp)
	return true
end

-- Check parries and damage against the same teams, shields and living bodies.
function Health.target(player: Player, victim: BasePart): (Humanoid?, Player?, number)
	local model = victim.Parent
	if not model or not model:IsA("Model") or model == player.Character then
		return nil, nil, 0
	end
	local target = Players:GetPlayerFromCharacter(model)
	if not target and model:GetAttribute("CombatTarget") ~= true then
		return nil, nil, 0
	end
	if
		target
		and not Config.FriendlyFire
		and not player.Neutral
		and not target.Neutral
		and player.Team ~= nil
		and target.Team == player.Team
	then
		return nil, nil, 0
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or model:FindFirstChildOfClass("ForceField") then
		return nil, nil, 0
	end
	if RunService:GetPredictionStatus(victim) == Enum.PredictionStatus.None then
		return nil, nil, 0
	end
	local hp = numberAttribute(victim, "CombatHealth", Config.MaxHealth)
	if hp <= 0 then
		return nil, nil, 0
	end
	return humanoid, target, hp
end

-- Called only on the server. A shot can hit several characters, but each
-- victim receives one aggregate hit and the shooter gets a single confirmation.
function Health.resolve(
	player: Player,
	root: BasePart,
	hits: { [BasePart]: { damage: number, headshot: boolean, direction: Vector3 } },
	now: number,
	weaponName: string?,
	onDamage: ((BasePart) -> ())?
)
	-- Keep feedback with weapon state. Animation and movement share the root payload budget.
	local shooter = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local total, critical, lethal = 0, false, false
	for victim, hit in hits do
		local humanoid, target, hp = Health.target(player, victim)
		if not humanoid then
			continue
		end
		local dealt = math.min(hp, hit.damage)
		victim:SetAttribute("CombatHealth", hp - dealt)
		humanoid:SetAttribute("CombatHurtAt", now)
		humanoid:SetAttribute("CombatHurtBy", player.UserId)
		humanoid:SetAttribute("CombatHurtDirection", hit.direction)
		humanoid:SetAttribute("CombatHurtCount", numberAttribute(humanoid, "CombatHurtCount", 0) + 1)
		if onDamage then
			onDamage(victim)
		end
		total += dealt
		critical = critical or hit.headshot
		if dealt >= hp then
			lethal = true
			humanoid:SetAttribute("CombatEliminatedBy", player.UserId)
			-- For the death card and kill feed. The distance is root to root.
			humanoid:SetAttribute("CombatEliminatedWith", weaponName)
			humanoid:SetAttribute("CombatEliminatedHead", hit.headshot)
			humanoid:SetAttribute("CombatEliminatedDistance", (victim.Position - root.Position).Magnitude)
			if target and shooter then
				shooter:SetAttribute("CombatKills", numberAttribute(shooter, "CombatKills", 0) + 1)
			end
		end
	end
	if total > 0 and shooter then
		shooter:SetAttribute("CombatHitDamage", total)
		shooter:SetAttribute("CombatHeadshot", critical)
		shooter:SetAttribute("CombatKill", lethal)
		shooter:SetAttribute("CombatHitCount", numberAttribute(shooter, "CombatHitCount", 0) + 1)
	end
end

-- Server only, outside the simulation step: damage that no gun dealt, such as falling rubble. Writes what a shot
-- writes. `direction` points at where it came from. The attacker may be the victim, and then no kill counts.
function Health.harm(victim: Player, damage: number, attacker: Player?, direction: Vector3)
	local character = victim.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	if character:FindFirstChildOfClass("ForceField") then
		return
	end
	local hp = numberAttribute(root, "CombatHealth", Config.MaxHealth)
	if hp <= 0 or damage <= 0 then
		return
	end
	local dealt = math.min(hp, damage)
	root:SetAttribute("CombatHealth", hp - dealt)
	humanoid:SetAttribute("CombatHurtAt", time())
	humanoid:SetAttribute("CombatHurtDirection", direction)
	humanoid:SetAttribute("CombatHurtCount", numberAttribute(humanoid, "CombatHurtCount", 0) + 1)
	-- A fall that follows is credited to whoever hurt them last, and to nobody after an ownerless hit.
	humanoid:SetAttribute("CombatHurtBy", if attacker then attacker.UserId else nil)
	if dealt >= hp and attacker then
		humanoid:SetAttribute("CombatEliminatedBy", attacker.UserId)
		-- No gun did this: the kill feed must not show the one that hit them last.
		humanoid:SetAttribute("CombatEliminatedWith", nil)
		humanoid:SetAttribute("CombatEliminatedHead", nil)
		humanoid:SetAttribute("CombatEliminatedDistance", nil)
		local shooter = attacker.Character and attacker.Character:FindFirstChildOfClass("Humanoid")
		if shooter and attacker ~= victim then
			shooter:SetAttribute("CombatKills", numberAttribute(shooter, "CombatKills", 0) + 1)
		end
	end
end

-- A dead body is unseen on every screen, so it must not stop shots or players either. It is held where it
-- fell, for the camera that follows it; respawning brings a new body.
local function clearAway(body: Model)
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
end

local cleared: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Server only. CombatHealth drives the Humanoid, and a Humanoid that something else put at zero is dead too.
function Health.mirror()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local hp = root and root:GetAttribute("CombatHealth")
		if not character or not root or not humanoid then
			continue
		end
		if humanoid.Health <= 0 then
			if hp ~= 0 then
				root:SetAttribute("CombatHealth", 0)
			end
		elseif type(hp) == "number" then
			if humanoid.MaxHealth ~= Config.MaxHealth then
				humanoid.MaxHealth = Config.MaxHealth
			end
			if humanoid.Health ~= hp then
				humanoid.Health = hp
			end
		end
		if (humanoid.Health <= 0 or root:GetAttribute("CombatHealth") == 0) and not cleared[character] then
			cleared[character] = true
			clearAway(character)
		end
	end
end

return Health
