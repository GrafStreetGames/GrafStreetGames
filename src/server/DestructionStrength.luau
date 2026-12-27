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

-- Would losing this piece bring a whole storey down?
local function fellsStorey(all: { Support.Piece }, lost: Support.Piece): boolean
	local copy = {}
	for _, piece in all do
		local one = table.clone(piece)
		if piece == lost then
			one.remaining = 0
		end
		table.insert(copy, one)
	end
	local _, storey = Support.evaluate(copy, Config)
	return storey ~= nil
end

-- Takes `points` from a piece's pool. Nil: the support is held and takes no wear.
function DestructionStrength.hit(
	model: Model,
	piece: Instance,
	data: Support.Piece,
	all: { Support.Piece },
	points: number,
	attacker: Player?
): Outcome?
	if model:GetAttribute("Held") then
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
	if left <= 0 and fellsStorey(all, data) then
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
		if allowed == "never" then
			model:SetAttribute("Held", true)
			return nil
		elseif allowed == "wait" then
			left = 1 -- stands as bare steel until the limits allow it
		else
			falls[kind] = (falls[kind] or 0) + 1
			lastFall = time()
		end
	end
	if attacker then
		local tally = tallies[model] or {}
		tallies[model] = tally
		tally[attacker] = (tally[attacker] or 0) + math.min(points, current.left)
	end
	local was = current.stage
	current.left = math.max(left, 0)
	current.stage = Strength.stage(Rules, current.left, current.full)
	return { stage = current.stage, was = was, killer = mostDamage(tallies[model] or {}, attacker) }
end

return DestructionStrength
