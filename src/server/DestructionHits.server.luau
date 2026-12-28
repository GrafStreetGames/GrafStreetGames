--!strict
-- Starts destruction, and turns the bullets the simulation noted into wear and bites, after the simulation step.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.StructureDamage)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionPanes = require(script.Parent.DestructionPanes)
local DestructionService = require(script.Parent.DestructionService)
local Rules = require(ReplicatedStorage.Shared.Config.Strength)
local SignPower = require(script.Parent.Signs.SignPower)
local Strength = require(ReplicatedStorage.Shared.Destruction.Strength)
local StructureHits = require(ReplicatedStorage.Simulation.Combat.StructureHits)
local TowerCollapse = require(script.Parent.TowerCollapse)
local Wear = require(ReplicatedStorage.Shared.Destruction.Wear)

type Bite = {
	position: Vector3,
	radius: number,
	strength: number,
	attacker: Player,
	class: string,
	door: DestructionService.Door?,
	blasted: boolean?,
}

-- Wear is kept per class, so that shooting a wall never fills the glass next to it.
local wear: { [string]: Wear.Wear } = { weak = Wear.new(), normal = Wear.new() }
local panes: { [BasePart]: number } = {}
local bites: { Bite } = {}
local budget = 0

-- The piece a part belongs to, or nil for rubble and everything that cannot break.
local function pieceOf(part: BasePart): Instance?
	local at: Instance? = part.Parent
	while at and at.Parent and at ~= workspace do
		if at.Parent:HasTag("MapStructure") then
			return at
		end
		at = at.Parent
	end
	return nil
end

local sight = RaycastParams.new()
sight.RespectCanCollide = true

local function classOf(piece: Instance, mat: string): Strength.Class
	local role = (piece:GetAttribute("Role") :: string?) or "wall"
	local class =
		Strength.classOf(piece:GetAttribute("Strength"), role, piece:GetAttribute("Unbreakable") == true)
	return Strength.partClass(class, mat)
end

local function wearAt(
	class: "weak" | "normal",
	at: Vector3,
	points: number,
	needed: number,
	radius: number,
	attacker: Player,
	mat: string,
	door: DestructionService.Door?,
	blasted: boolean?, -- a rocket or a grenade: what it takes out is thrown as rubble
	spot: number? -- how far apart two hits may be and still add up
): boolean
	local forget = Rules.bites[class].forget
	local full = Wear.add(wear[class], at.X, at.Y, at.Z, points, needed, time(), spot or Config.spot, forget)
	if full then
		-- A power equal to the material's strength gives the hole exactly the bite's radius.
		table.insert(bites, {
			position = at,
			radius = radius,
			strength = DestructionBody.material(mat).strength,
			attacker = attacker,
			class = class,
			door = door,
			blasted = blasted,
		})
	end
	return full
end

local function take(hit: StructureHits.Hit)
	local points = Config.points[hit.weapon]
	local part = hit.part
	if not points or not part.Parent then
		return
	end
	if part:GetAttribute("TowerUpright") then -- only the tower test place tags any
		TowerCollapse.Hit(part, points, hit.attacker)
		return
	end
	if part:HasTag("BreakablePane") then
		panes[part] = (panes[part] or 0) + points
		if panes[part] >= Config.paneToughness then
			panes[part] = nil
			DestructionPanes.shatter(part, hit.attacker)
		end
		return
	end
	local piece = pieceOf(part)
	if not piece then
		return
	end
	local mat = DestructionBody.matOf(part)
	local class = classOf(piece, mat)
	if class == "unbreakable" then
		return
	elseif class == "reinforced" then
		DestructionService.HitSupport(part, points, hit.attacker, hit.position)
		return
	end
	-- A rocket breaks a wall with its blast alone, or one rocket would make two holes.
	if hit.weapon == "RPG" then
		return
	end
	local bite = Rules.bites[class]
	local needed = if mat == "glass" or mat == "sign" then Rules.glassPoints else bite.points
	local at = hit.position + hit.direction * 0.5
	wearAt(class, at, points, needed, bite.radius, hit.attacker, mat)
end

-- The point of a part's box nearest to `point`.
local function nearest(part: BasePart, point: Vector3): Vector3
	local rel = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	local clamped = Vector3.new(
		math.clamp(rel.X, -half.X, half.X),
		math.clamp(rel.Y, -half.Y, half.Y),
		math.clamp(rel.Z, -half.Z, half.Z)
	)
	local world: Vector3 = part.CFrame:PointToWorldSpace(clamped)
	return world
end

type Found = { part: BasePart, at: Vector3, distance: number, piece: Instance }

-- Whether nothing but the piece itself lies between the blast and the point on it.
local function seen(from: Vector3, at: Vector3, piece: Instance): boolean
	local block = workspace:Raycast(from, at - from, sight)
	return not block or pieceOf(block.Instance :: BasePart) == piece or (block.Position - at).Magnitude <= 0.1
end

-- The nearest part of each class within reach of a blast. Cover stops it: for the classes named in `covered`
-- only what can be seen counts. `only` leaves out every piece of another role.
local function inReach(
	position: Vector3,
	reach: { [string]: number },
	covered: { [string]: boolean },
	only: string?
): { [string]: Found }
	local found: { [string]: Found } = {}
	local widest = math.max(reach.weak, reach.normal, reach.reinforced)
	-- Players are not cover.
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	sight.ExcludeInstances = characters
	-- Only parts of structures: a map without any is left as it was.
	for _, part in workspace:GetPartBoundsInRadius(position, widest) do
		local piece = pieceOf(part)
		if not piece then
			continue
		end
		local class = classOf(piece, DestructionBody.matOf(part))
		local role = (piece:GetAttribute("Role") :: string?) or "wall"
		if (class == "reinforced" and not Strength.targetable(role)) or (only and role ~= only) then
			continue
		end
		local at = nearest(part, position)
		local distance = (at - position).Magnitude
		if class == "unbreakable" or distance > reach[class] then
			continue
		end
		if found[class] and found[class].distance <= distance then
			continue
		end
		if covered[class] and not seen(position, at, piece) then
			continue
		end
		found[class] = { part = part, at = at, distance = distance, piece = piece }
	end
	return found
end

local function hole(
	attacker: Player,
	target: Found,
	radius: number,
	class: string,
	door: DestructionService.Door?
)
	local mat = DestructionBody.matOf(target.part)
	DestructionService.Damage(
		target.at,
		radius,
		DestructionBody.material(mat).strength,
		attacker,
		class,
		door,
		true
	)
end

-- A grenade: a hole in weak parts, wear on normal ones, and points off one reinforced piece in sight.
local function blast(attacker: Player, position: Vector3)
	local burst = Rules.burst
	local reach = { weak = burst.weakReach, normal = burst.normalReach, reinforced = burst.reinforcedReach }
	local found = inReach(position, reach, { reinforced = true })
	-- A wall before the floor the grenade lies on.
	local walls = inReach(position, reach, { reinforced = true }, "wall")
	local weak, normal, strong = walls.weak or found.weak, walls.normal or found.normal, found.reinforced
	if weak then
		hole(attacker, weak, burst.weakRadius, "weak", DestructionService.DoorAt(weak.part, weak.at))
	end
	if normal then
		local mat = DestructionBody.matOf(normal.part)
		local opened = wearAt(
			"normal",
			normal.at,
			burst.normalPoints,
			Rules.bites.normal.points,
			burst.normalRadius,
			attacker,
			mat,
			DestructionService.DoorAt(normal.part, normal.at),
			true,
			burst.spot
		)
		if not opened then
			DestructionService.Scar(normal.part, normal.at, position)
		end
	end
	if strong then
		DestructionService.HitSupport(strong.part, burst.reinforcedPoints, attacker, strong.at)
	end
end

-- An RPG: one breach, in a wall the blast can see, a normal one before a weak one; a floor or anything else
-- only where there is no wall. A normal breach also takes the weak parts inside it, so a rocket through a window
-- opens the wall round it.
local function rocket(attacker: Player, position: Vector3)
	local rules = Rules.rocket
	local reach = { weak = rules.weakReach, normal = rules.normalReach, reinforced = rules.reinforcedReach }
	local covered = { weak = true, normal = true, reinforced = true }
	local found = inReach(position, reach, covered)
	local walls = inReach(position, reach, covered, "wall")
	local weak, normal, strong = walls.weak, walls.normal, found.reinforced
	if not (weak or normal) then
		weak, normal = found.weak, found.normal
	end
	if normal then
		local mat = DestructionBody.matOf(normal.part)
		local needed = Rules.bites.normal.points
		local door = DestructionService.DoorAt(normal.part, normal.at)
		-- A whole bite's worth at once: it opens the spot, worn or not.
		wearAt("normal", normal.at, needed, needed, rules.normalRadius, attacker, mat, door, true)
	elseif weak then
		hole(attacker, weak, rules.weakRadius, "weak", DestructionService.DoorAt(weak.part, weak.at))
	end
	if strong then
		DestructionService.HitSupport(strong.part, rules.reinforcedPoints, attacker, strong.at)
	end
end

DestructionService.Start()

local round = 0
RunService.PostSimulation:Connect(function(delta: number)
	local hits = StructureHits.drain()
	local blasts = StructureHits.drainBlasts()
	local enabled = DestructionService.Enabled()
	-- A living sign goes dark at the first bullet, whether or not anything can break right now.
	for _, hit in hits do
		SignPower.PartBroken(hit.part, hit.position, hit.attacker)
	end
	if not enabled or round ~= DestructionService.Round() then
		round = DestructionService.Round()
		wear = { weak = Wear.new(), normal = Wear.new() }
		table.clear(panes)
		table.clear(bites)
	end
	if not enabled then
		return
	end
	for _, hit in hits do
		take(hit)
	end
	for _, one in blasts do
		-- City storefronts use individual panes outside MapStructure. Respect
		-- the same match enable/reset rules as direct glass hits.
		if one.glassRadius then
			-- Only the RPG names a glass radius.
			DestructionPanes.blast(one.position, one.glassRadius, one.attacker)
			rocket(one.attacker, one.position)
		else
			blast(one.attacker, one.position)
		end
	end
	budget = math.min(budget + delta * Config.bitesPerSecond, 1)
	while budget >= 1 and #bites > 0 do
		budget -= 1
		local bite = table.remove(bites, 1) :: Bite
		DestructionService.Damage(
			bite.position,
			bite.radius,
			bite.strength,
			bite.attacker,
			bite.class,
			bite.door,
			bite.blasted
		)
	end
end)
