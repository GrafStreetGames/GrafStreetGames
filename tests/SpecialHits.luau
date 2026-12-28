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
local function body(pos)
	local model = {}
	local function part(name, point)
		local p = { Parent = model, Position = point, Name = name }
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
		return kind == "Humanoid"
	end
	function model:FindFirstChild(name)
		return self[name]
	end
	part("Head", pos + V.yAxis * 1.5)
	part("LeftHand", pos + V.zAxis)
	return part("HumanoidRootPart", pos)
end

local actor = body(V.new(1, 0, 0))
local player = { Character = actor.Parent }
local modules = {
	Health = {
		resolve = function(p, root, newHits, now, name)
			assert(p == player and root == actor and now == 1)
			hits, weaponName = newHits, name
			resolutions += 1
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
local storage = { Shared = { Config = cfg } }
local special = luau.load(fs.readFile("src/simulation/Combat/SpecialHits.luau"), {
	environment = {
		game = {
			GetService = function(_, name)
				if name == "ReplicatedStorage" then
					return storage
				end
				return {
					IsServer = function()
						return server
					end,
				}
			end,
		},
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
})()
local direct = body(V.new(1, 0, 3))
local near = body(V.new(1, 0, 0.15))
local edge = body(V.new(1, 0, cfg.Specials.Katana.reach))
local otherSide = body(V.new(-1, 0, 4))
local behind = body(V.new(1, 0, -2))
local flank = body(V.new(3.5, 0, 0.25))
local far = body(V.new(1, 0, 9))
local limit = body(V.new(blast.radius, 0, 0))
local outside = body(V.new(1, 0, blast.radius + 1))
special.slash(player, actor, actor.Parent.Head.Position, V.zAxis, 1)
assert(hits[near] and hits[edge] and hits[direct] and not hits[actor])
assert(not hits[otherSide] and not hits[behind] and not hits[flank] and not hits[far])
assert(weaponName == "Katana" and hits[direct].damage == katana.damage and not hits[direct].headshot)
assert(#structures.drainBlasts() == 0 and resolutions == 1)
special.blast(player, actor, V.zero, V.xAxis, 1, direct)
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
special.blast(player, actor, V.zero, V.xAxis, 1, direct)
special.slash(player, actor, actor.Parent.Head.Position, V.zAxis, 1)
assert(resolutions == 3 and #structures.drainBlasts() == 0)
print("Katana and RPG checks passed")
