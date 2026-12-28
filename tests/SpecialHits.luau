-- Exercise the real spatial selection and structural queue with mocked actors in a room divided at X=0.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local V = require("@lune/roblox").Vector3
local server = true
local hits, weaponName, resolutions = {}, "", 0
local structures = require("../src/simulation/Combat/StructureHits")
local world = { parts = {} }
function world:GetPartBoundsInRadius(point, reach)
	-- Return a superset of parts, as the bounding box query can.
	return self.parts
end
function world:Raycast(origin, delta, params)
	assert(params.RespectCanCollide)
	local dest = origin + delta
	if origin.X * dest.X < 0 then
		return { Position = V.zero }
	end
	return nil
end
local function attributes(t)
	function t:GetAttribute(k)
		return self[k]
	end
	function t:SetAttribute(k, v)
		self[k] = v
	end
	return t
end
local function body(pos)
	local model = attributes({ CombatTarget = true, Humanoid = attributes({ Health = 100 }) })
	local function part(name, point)
		local p = attributes({ Parent = model, Position = point, Name = name })
		function p:IsA(kind)
			return kind == "BasePart"
		end
		table.insert(world.parts, p)
		model[name] = p
		return p
	end
	function model:IsA(kind)
		return kind == "Model"
	end
	function model:FindFirstChildOfClass(kind)
		return self[kind]
	end
	function model:FindFirstChild(name)
		return self[name]
	end
	part("Head", pos + V.yAxis * 1.5)
	part("LeftHand", pos + V.zAxis)
	return part("HumanoidRootPart", pos)
end

local actor = body(V.new(1, 0, 0))
local player = { Character = actor.Parent, UserId = 1, Team = 1, Neutral = false }
local health
local modules = {
	Health = {
		target = function(...)
			return health.target(...)
		end,
		resolve = function(p, root, newHits, now, name, callback)
			assert(p == player and root == actor and now == 1)
			hits, weaponName = newHits, name
			resolutions += 1
			health.resolve(p, root, newHits, now, name, callback)
		end,
	},
	StructureHits = structures,
}
local cfg = {
	Specials = require("../src/shared/Config/Specials"),
	Weapons = {
		Katana = require("../src/shared/Config/Weapons/Katana"),
		RPG = require("../src/shared/Config/Weapons/RPG"),
	},
}
local katana, rpg, blast = cfg.Weapons.Katana, cfg.Weapons.RPG, cfg.Specials.RPG
cfg.Combat = { Weapons = { [7] = katana, [8] = rpg }, MaxHealth = 100, FriendlyFire = false }
local storage = { Shared = { Config = cfg } }
local options = {
	environment = {
		game = {
			GetService = function(_, name)
				if name == "Players" then
					return {
						GetPlayerFromCharacter = function(_, model)
							return model.player
						end,
					}
				end
				if name == "ReplicatedStorage" then
					return storage
				end
				return {
					GetPredictionStatus = function()
						return 1
					end,
					IsServer = function()
						return server
					end,
				}
			end,
		},
		Enum = { PredictionStatus = { None = 0 } },
		script = { Parent = modules },
		workspace = world,
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		Vector3 = V,
		require = function(t)
			return t
		end,
	},
	injectGlobals = true,
}
health = luau.load(fs.readFile("src/simulation/Combat/Health.luau"), options)()
local special = luau.load(fs.readFile("src/simulation/Combat/SpecialHits.luau"), options)()
local direct = body(V.new(1, 0, 3))
local near = body(V.new(1, 0, 0.15))
local edge = body(V.new(1, 0, cfg.Specials.Katana.reach))
local otherSide = body(V.new(-1, 0, 4))
local behind = body(V.new(1, 0, -2))
local flank = body(V.new(3.5, 0, 0.25))
local far = body(V.new(1, 0, 9))
local limit = body(V.new(blast.radius, 0, 0))
local outside = body(V.new(1, 0, blast.radius + 1))
local immune = body(V.new(1, 0, 4))
immune.Parent.ForceField = true
local friend = body(V.new(1, 0, 5))
friend.Parent.player = { Team = 1, Neutral = false }
local function guard(target)
	local h = target.Parent.Humanoid
	h.CombatWeapon = 7
	h.CombatGuard = true
	h.CombatAim = V.zAxis
	h.CombatParryUntil = 1 + cfg.Specials.Katana.parryWindow
	return h
end
local h = guard(direct)
guard(friend)
guard(immune)
local function parry(target, angle, now, shown)
	local radians = math.rad(angle)
	return special.parry(
		player,
		target,
		V.new(math.sin(radians), 0, math.cos(radians)),
		target.Position,
		now,
		shown or false
	)
end
local half = cfg.Specials.Katana.parryArc / 2
-- Solo practice pulses have no attacking Player.
assert(special.parry(nil, direct, V.zAxis, direct.Position, 1, true), "front practice pulse")
assert(not special.parry(nil, direct, -V.zAxis, direct.Position, 1, true), "rear practice pulse")
assert(not special.parry(nil, direct, V.zAxis, direct.Position, 2, true), "expired practice guard")
assert(parry(direct, half - 0.1, 1))
assert(parry(direct, 0, h.CombatParryUntil - 0.001, true))
assert(not parry(direct, half + 0.1, 1) and not parry(direct, 180, 1))
assert(not parry(direct, 0, h.CombatParryUntil) and not parry(direct, 0, 2))
assert(not parry(friend, 0, 1) and not parry(immune, 0, 1))
h.CombatWeapon = 8
assert(not parry(direct, 0, 1))
h.CombatWeapon = 7
h.CombatGuard = false
assert(not parry(direct, 0, 1))
h.CombatGuard = true
local events = special.drainContacts()
assert(
	#events == 1
		and events[1].kind == "Parry"
		and events[1].target == direct.Parent
		and events[1].attacker == player
		and events[1].position == direct.Position
		and events[1].combo == 0
)
-- The blade passes a bullet guard. Only damaged targets receive an effect.
special.slash(player, actor, actor.Parent.Head.Position, V.zAxis, 1, 3)
events = special.drainContacts()
assert(
	#events == 3
		and direct.CombatHealth == 100 - katana.damage
		and not friend.CombatHealth
		and not immune.CombatHealth
)
for _, event in events do
	assert(event.kind == "Slash" and event.combo == 3 and event.attacker == player)
	assert(event.target ~= immune.Parent and event.target ~= friend.Parent)
end
assert(hits[near] and hits[edge] and hits[direct] and not hits[actor])
assert(not hits[otherSide] and not hits[behind] and not hits[flank] and not hits[far])
assert(weaponName == "Katana" and hits[direct].damage == katana.damage and not hits[direct].headshot)
assert(#structures.drainBlasts() == 0 and resolutions == 1)
special.blast(player, actor, V.zero, V.xAxis, 1, direct)
assert(direct.CombatHealth == 0 and #special.drainContacts() == 0, "a rocket bypasses the guard")
assert(hits[direct].damage == rpg.damage and hits[flank].damage == rpg.damage and not hits[actor])
assert(not hits[otherSide] and not hits[outside] and hits[limit].damage == blast.edgeDamage)
assert(hits[far].damage > blast.edgeDamage and hits[far].damage < hits[edge].damage)
assert(weaponName == "RPG" and resolutions == 2)
local blasts = structures.drainBlasts()
assert(#blasts == 1 and blasts[1].attacker == player and blasts[1].position.X > 0)
-- One direct hit and its blast wear the same spot on an ordinary voxel wall.
local damage = require("../src/shared/Config/StructureDamage")
local strength = require("../src/shared/Config/Strength")
local wear = require("../src/shared/Destruction/Wear")
local spot = wear.new()
local function apply(x, amount)
	return wear.add(
		spot,
		x,
		0,
		0,
		amount,
		strength.bites.normal.points,
		1,
		damage.spot,
		strength.bites.normal.forget
	)
end
assert(not apply(-0.5, damage.points.RPG))
assert(apply(0, strength.burst.normalPoints))
assert(damage.points.RPG >= damage.paneToughness)
special.blast(player, actor, V.zero, V.xAxis, 1, outside)
assert(hits[outside].damage == rpg.damage and resolutions == 3 and #structures.drainBlasts() == 1)
server = false
direct.CombatHealth = 100
assert(not parry(direct, 0, 1))
special.blast(player, actor, V.zero, V.xAxis, 1, direct)
special.slash(player, actor, actor.Parent.Head.Position, V.zAxis, 1, 3)
assert(resolutions == 3 and #structures.drainBlasts() == 0)
print("Katana and RPG checks passed")
