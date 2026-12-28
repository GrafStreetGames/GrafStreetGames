--!strict
-- Starts destruction, and turns the bullets the simulation noted into wear and bites, after the simulation step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.StructureDamage)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionPanes = require(script.Parent.DestructionPanes)
local DestructionService = require(script.Parent.DestructionService)
local SignPower = require(script.Parent.Signs.SignPower)
local StructureHits = require(ReplicatedStorage.Simulation.Combat.StructureHits)
local TowerCollapse = require(script.Parent.TowerCollapse)
local Wear = require(ReplicatedStorage.Shared.Destruction.Wear)

type Bite = { position: Vector3, strength: number, attacker: Player }

local wear = Wear.new()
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
	if not piece or piece:GetAttribute("Unbreakable") == true then
		return
	end
	local mat = DestructionBody.matOf(part)
	local needed = Config.toughness[mat] or Config.defaultToughness
	if piece:GetAttribute("Role") == "pier" then
		needed *= Config.pierFactor
	end
	local at = hit.position + hit.direction * 0.5
	local full = Wear.add(wear, at.X, at.Y, at.Z, points, needed, time(), Config.spot, Config.forgetSeconds)
	if full then
		-- A power equal to the material's strength gives the hole exactly the bite's radius.
		table.insert(
			bites,
			{ position = at, strength = DestructionBody.material(mat).strength, attacker = hit.attacker }
		)
	end
end

DestructionService.Start()

local round = 0
RunService.PostSimulation:Connect(function(delta: number)
	local hits = StructureHits.drain()
	local enabled = DestructionService.Enabled()
	-- A living sign goes dark at the first bullet, whether or not anything can break right now.
	for _, hit in hits do
		SignPower.PartBroken(hit.part, hit.position, hit.attacker)
	end
	if not enabled or round ~= DestructionService.Round() then
		round = DestructionService.Round()
		wear = Wear.new()
		table.clear(panes)
		table.clear(bites)
	end
	if not enabled then
		return
	end
	for _, hit in hits do
		take(hit)
	end
	budget = math.min(budget + delta * Config.bitesPerSecond, 1)
	while budget >= 1 and #bites > 0 do
		budget -= 1
		local bite = table.remove(bites, 1) :: Bite
		DestructionService.Damage(bite.position, Config.bite, bite.strength, bite.attacker)
	end
end)
