--!strict
-- Pure loadout maths, shared by the server, the menu and the tests. No engine
-- types or requires: lune loads this file on its own.

export type Weapon = {
	read damage: number,
	read headMultiplier: number,
	read range: number,
	read falloffStart: number,
	read minFactor: number,
	read rpm: number,
	read magazine: number,
	read pellets: number,
	read burst: number,
	read burstDelay: number,
	read equipTime: number,
}

export type Bars = { close: number, far: number, reach: number, handling: number }

-- Keeps a one-shot kill (zero seconds) from flattening every other bar.
local KILL_TIME_FLOOR = 0.25
local CLOSE = 15
local FAR = 160

local LoadoutInfo = {}

function LoadoutInfo.damageAt(weapon: Weapon, distance: number, headshot: boolean): number
	local base = weapon.damage * (if headshot then weapon.headMultiplier else 1)
	if distance <= weapon.falloffStart then
		return base
	end
	local progress = math.clamp((distance - weapon.falloffStart) / (weapon.range - weapon.falloffStart), 0, 1)
	return base * (1 - progress * (1 - weapon.minFactor))
end

-- Body hits (pellets for a shotgun) that take down a player at this distance.
function LoadoutInfo.bodyHits(weapon: Weapon, health: number, distance: number): number?
	if distance > weapon.range then
		return nil
	end
	return math.ceil(health / LoadoutInfo.damageAt(weapon, distance, false) - 1e-9)
end

-- The furthest distance at which it still takes as few hits as up close.
function LoadoutInfo.holdRange(weapon: Weapon, health: number): number
	local needed = health / math.ceil(health / weapon.damage - 1e-9)
	local factor = needed / weapon.damage
	if factor <= weapon.minFactor then
		return weapon.range
	end
	local progress = (1 - factor) / (1 - weapon.minFactor)
	return weapon.falloffStart + progress * (weapon.range - weapon.falloffStart)
end

-- Seconds from the first shot to the last, with every body shot landing.
function LoadoutInfo.killTime(weapon: Weapon, health: number, distance: number): number?
	local hits = LoadoutInfo.bodyHits(weapon, health, distance)
	if not hits then
		return nil
	end
	local rounds = math.ceil(hits / weapon.pellets)
	local pulls = math.ceil(rounds / weapon.burst)
	local last = rounds - (pulls - 1) * weapon.burst
	return (pulls - 1) * 60 / weapon.rpm + (last - 1) * weapon.burstDelay
end

function LoadoutInfo.sentence(weapon: Weapon, health: number): string
	local hits = LoadoutInfo.bodyHits(weapon, health, 0) :: number
	if weapon.pellets > 1 then
		return if hits <= weapon.pellets
			then `{hits} of {weapon.pellets} pellets up close`
			else `{math.ceil(hits / weapon.pellets)} shots up close`
	end
	local hold = LoadoutInfo.holdRange(weapon, health)
	local text = `{hits} body hits`
	if weapon.burst > 1 then
		text ..= ` ({math.ceil(hits / weapon.burst)} bursts)`
	end
	if hold >= weapon.range then
		return `{text} at any range`
	end
	return `{text} up to {math.floor(hold)} studs, more beyond`
end

-- Four values from 0 to 1, each measured against the best gun in the list.
function LoadoutInfo.bars(weapon: Weapon, all: { Weapon }, health: number): Bars
	local function speed(other: Weapon, distance: number): number
		local time = LoadoutInfo.killTime(other, health, distance)
		return if time then 1 / (KILL_TIME_FLOOR + time) else 0
	end
	local function against(score: (Weapon) -> number): number
		local best = 0
		for _, other in all do
			best = math.max(best, score(other))
		end
		return if best > 0 then score(weapon) / best else 0
	end
	return {
		close = against(function(other)
			return speed(other, CLOSE)
		end),
		far = against(function(other)
			return speed(other, FAR)
		end),
		reach = against(function(other)
			return other.falloffStart
		end),
		handling = against(function(other)
			return 1 / other.equipTime
		end),
	}
end

-- One slot of a request. An empty list accepts only the empty string.
function LoadoutInfo.isChoice(list: { string }, value: any): boolean
	if type(value) ~= "string" or #value > 20 then
		return false
	end
	if #list == 0 then
		return value == ""
	end
	return table.find(list, value) ~= nil
end

-- Whether the free swap after spawning is over. Once true it stays true for that life.
function LoadoutInfo.swapClosed(
	now: number,
	deadline: number,
	walked: number,
	limit: number,
	shots: number,
	hurts: number
): boolean
	return now > deadline or walked > limit or shots > 0 or hurts > 0
end

return LoadoutInfo
