--!strict
-- Server only: the pools of reinforced pieces, who damaged which building's supports, and the limits on whole
-- storeys falling. DestructionService changes the geometry; this module only keeps the numbers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local Rules = require(ReplicatedStorage.Shared.Config.Strength)
local Strength = require(ReplicatedStorage.Shared.Destruction.Strength)
local Support = require(ReplicatedStorage.Shared.Destruction.Support)

export type Outcome = { stage: number, was: number, killer: Player? }
type Pool = { left: number, full: number, stage: number }

local DestructionStrength = {}

local pools: { [Instance]: Pool } = {}
local tallies: { [Instance]: { [Player]: number } } = {}
local falls: { [string]: number } = {}
local roundStart = time()
local lastFall: number? = nil

function DestructionStrength.reset()
	table.clear(pools)
	table.clear(tallies)
	table.clear(falls)
	roundStart, lastFall = time(), nil
end

-- Points left and the full pool of a reinforced piece.
function DestructionStrength.left(piece: Instance): (number?, number?)
	local pool = pools[piece]
	if pool then
		return pool.left, pool.full
	end
	return nil, nil
end

local function mostDamage(tally: { [Player]: number }, last: Player?): Player?
	local best, most = nil :: Player?, 0
	for player, points in tally do
		if points > most then
			best, most = player, points
		end
	end
	return if best and best.Parent == Players then best else last
end

-- Takes `points` from a piece's pool. Nil: it takes no wear (the frame, or a support held back by the limits).
function DestructionStrength.hit(
	model: Model,
	piece: Instance,
	data: Support.Piece,
	all: { Support.Piece },
	points: number,
	attacker: Player?
): Outcome?
	if not Strength.targetable(data.role) then
		return nil
	end
	local kind = (model:GetAttribute("Kind") :: string?) or "building"
	local pool = pools[piece]
	if not pool then
		local full = Strength.pool(Rules, data.role, piece:GetAttribute("Toughness"))
		pool = { left = full, full = full, stage = 0 }
		pools[piece] = pool
	end
	local current = pool :: Pool
	if current.left <= 0 then
		return nil
	end
	local left = current.left - points
	-- The limits only hold back the hit that would bring a storey down; everything else breaks as usual.
	if left <= 0 and Support.fells(all, data.id, Config) then
		local allowed: string = "yes"
		if model:GetAttribute("CanFall") == false then
			allowed = "never"
		elseif not workspace:GetAttribute("DestructionNoFallLimits") then
			allowed = Strength.fallAllowed(
				Rules,
				kind,
				time() - roundStart,
				if lastFall then time() - lastFall else nil,
				falls[kind] or 0
			)
		end
		if allowed ~= "yes" then
			piece:SetAttribute("Held", true)
			if allowed == "never" then
				model:SetAttribute("Held", true)
			end
			-- Stands as bare steel with a reserve, and never heals.
			left = math.min(current.left, current.full * Rules.reserve)
			if left == current.left then
				return nil
			end
		else
			piece:SetAttribute("Held", nil)
			falls[kind] = (falls[kind] or 0) + 1
			lastFall = time()
		end
	end
	left = math.max(left, 0)
	if attacker then
		local tally = tallies[model] or {}
		tallies[model] = tally
		tally[attacker] = (tally[attacker] or 0) + current.left - left
	end
	local was = current.stage
	current.left = left
	current.stage = Strength.stage(Rules, current.left, current.full)
	return { stage = current.stage, was = was, killer = mostDamage(tallies[model] or {}, attacker) }
end

return DestructionStrength
