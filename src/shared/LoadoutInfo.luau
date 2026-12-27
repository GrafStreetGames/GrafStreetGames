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

export type Bars = { speed: number, rate: number, range: number, handling: number }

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

-- Where the kill speed bar is measured, and the shortest a bar may be.
local CLOSE = 15
local FLOOR = 0.12

-- Four values from 0 to 1. Kill speed: time to kill up close, against the
-- slowest gun. Rate: rounds a minute against the fastest. Range: how far it
-- keeps its hit count, on a square root so short guns still show. Handling:
-- how quickly it comes up.
function LoadoutInfo.bars(weapon: Weapon, all: { Weapon }, health: number): Bars
	local function best(score: (Weapon) -> number): number
		local most = 0
		for _, other in all do
			most = math.max(most, score(other))
		end
		return most
	end
	local function against(score: (Weapon) -> number): number
		local most = best(score)
		return if most > 0 then score(weapon) / most else 0
	end
	local function killSeconds(other: Weapon): number
		return LoadoutInfo.killTime(other, health, CLOSE) or 0
	end
	local slowest = best(killSeconds)
	return {
		speed = if slowest > 0 then math.max(FLOOR, 1 - killSeconds(weapon) / (slowest * 1.2)) else 1,
		rate = against(function(other)
			return other.rpm * other.burst
		end),
		range = math.max(
			FLOOR,
			math.sqrt(against(function(other)
				return LoadoutInfo.holdRange(other, health)
			end))
		),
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
	-- A deadline of 0 means the clock has not started.
	return (deadline > 0 and now > deadline) or walked > limit or shots > 0 or hurts > 0
end

-- The menu's design sizes. `short` is the compact one without the big preview.
LoadoutInfo.Menu = {
	wide = Vector2.new(960, 544),
	compact = Vector2.new(660, 290),
	short = Vector2.new(660, 224),
}
local COMPACT_BELOW = 0.8
local MAX_SCALE = 1.4

-- Which layout fits a screen of `size` whose bottom `reserved` pixels are taken, and at what scale.
-- The panel is centred in what is left.
function LoadoutInfo.menuFit(size: Vector2, reserved: number): (boolean, boolean, number)
	local designs = LoadoutInfo.Menu
	local height = size.Y - reserved
	local wide = math.min(size.X / (designs.wide.X + 24), height / (designs.wide.Y + 16))
	if wide >= COMPACT_BELOW then
		return false, false, math.min(MAX_SCALE, wide)
	end
	-- Shrinking the compact panel above the card would make its buttons too small to touch.
	local short = reserved > 0 and height < designs.compact.Y + 8
	local design = if short then designs.short else designs.compact
	return true, short, math.min(MAX_SCALE, size.X / (design.X + 12), height / (design.Y + 8))
end

return LoadoutInfo
