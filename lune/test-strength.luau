-- Strength classes outside Roblox: the rules, how long each class holds against the real gun configs (every shot
-- hitting, nobody shooting back), and the reinforced test building. Usage: lune run test-strength
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local Check = require("../tools/destruction/check")
local Config = require("../src/shared/Config/Destruction")
local Damage = require("../src/shared/Config/StructureDamage")
local Rules = require("../src/shared/Config/Strength")
local Strength = require("../src/shared/Destruction/Strength")
local Strongblock = require("../tools/destruction/strongblock")
local Support = require("../src/shared/Destruction/Support")
local Wear = require("../src/shared/Destruction/Wear")

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

-- Defaults
check(Strength.classOf(nil, "foundation", false) == "unbreakable", "foundation")
for _, role in { "pier", "core", "ring" } do
	check(Strength.classOf(nil, role, false) == "reinforced", `{role} is reinforced`)
end
check(Strength.classOf(nil, "wall", false) == "normal", "a wall is normal")
check(Strength.classOf("weak", "pier", false) == "weak", "the attribute wins")
check(Strength.classOf("weak", "wall", true) == "unbreakable", "Unbreakable wins over all")
check(Strength.partClass("reinforced", "glass") == "weak", "glass is weak anywhere")
check(Strength.partClass("unbreakable", "glass") == "unbreakable", "but not where nothing breaks")
check(Strength.pool(Rules, "pier", nil) == 20000 and Strength.pool(Rules, "slab", nil) == 15000, "pools")
check(Strength.pool(Rules, "pier", 45000) == 45000, "Toughness overrides the pool")

-- Stages
local function stage(left: number): number
	return Strength.stage(Rules, left, 20000)
end
check(stage(20000) == 0 and stage(13500) == 0 and stage(13400) == 1, "chipped at 67 %")
check(stage(6700) == 1 and stage(6600) == 2 and stage(1) == 2 and stage(0) == 3, "bare at 33 %, gone at 0")

-- Wear expires per spot, whatever a later bullet's class says
do
	local wear = Wear.new()
	Wear.add(wear, 0, 0, 0, 100, 600, 0, 2.5, 60)
	Wear.add(wear, 40, 0, 0, 10, 120, 45, 2.5, 30)
	check(#wear.spots == 2 and wear.spots[1].points == 100, "normal wear outlives a weak hit's 30 s")
	Wear.add(wear, 40, 0, 0, 10, 120, 61, 2.5, 30)
	check(#wear.spots == 1, "and goes after its 60 s")
end

-- Limits on whole storeys falling
local function may(since: number, sinceFall: number?, falls: number, kind: string?): string
	return Strength.fallAllowed(Rules, kind or "building", since, sinceFall, falls)
end
check(may(179, nil, 0) == "wait" and may(181, nil, 0) == "yes", "not before 3:00")
check(may(600, 119, 1) == "wait" and may(600, 121, 1) == "yes", "120 s between falls")
check(may(600, 500, 2) == "never" and may(600, 500, 1, "tower") == "never", "quota")

-- Seconds for `points`, `players` shooting, with each gun's real rate, burst and reloads.
local function seconds(gun: string, points: number, players: number, burst: boolean): number
	local weapon = require(`../src/shared/Config/Weapons/{gun}`)
	local per = Damage.points[gun] * weapon.pellets
	local shots, t = 0, 0
	while true do
		-- The gap after the shot before: within a burst, or to the next one. A reload runs alongside it.
		if shots > 0 then
			local gap = if shots % weapon.burst == 0
				then 60 / weapon.rpm - (weapon.burst - 1) * weapon.burstDelay
				else weapon.burstDelay
			t += if shots % weapon.magazine == 0 then math.max(gap, weapon.reloadTime) else gap
		end
		local at = t
		shots += 1
		local done = players * shots * per
		if burst and at >= 1.6 then
			done += players * Rules.burst.reinforcedPoints * (1 + math.floor((at - 1.6) / 18))
		end
		if done >= points then
			return t
		end
	end
end

-- The design's tables: seconds for 1 and 5 players. An opening is 3 weak bites or 5 normal ones.
local TABLE: { [string]: { number } } = {
	Relay = { 5, 1, 21, 3, 227, 44, 304, 60 },
	Zip = { 5, 1, 24, 5, 255, 50, 340, 68 },
	Breaker = { 4, 1, 24, 3, 253, 50, 338, 67 },
	Vesper = { 7, 1, 34, 5, 365, 71, 489, 97 },
	Cadence = { 6, 1, 27, 5, 278, 55, 370, 73 },
	Beacon = { 7, 1, 32, 6, 328, 65, 437, 87 },
}
local needs = { 3 * Rules.bites.weak.points, 5 * Rules.bites.normal.points, Rules.floorPool, Rules.pool }
local block = 7 * Rules.pool
for _, gun in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon" } do
	local line = gun
	for i, points in needs do
		for j, players in { 1, 5 } do
			local t = seconds(gun, points, players, false)
			local wanted = TABLE[gun][(i - 1) * 2 + j]
			line ..= ` {math.round(t)}/{wanted}`
			check(
				math.abs(t - wanted) <= math.max(wanted * 0.1, 1.5),
				`{gun} {points} x{players}: {t} s, not {wanted}`
			)
		end
	end
	print(line)
	for players, floor in { [1] = 1200, [5] = 240, [15] = 80 } do
		for _, burst in { false, true } do
			local t = seconds(gun, block, players, burst)
			check(t >= floor, `strongblock stands {math.round(t)} s against {players} {gun}`)
		end
	end
end
for _, players in { 1, 5, 15 } do
	print(
		`strongblock, {players} Relay: {math.round(seconds("Relay", block, players, false))} s, with Burst {math.round(
			seconds("Relay", block, players, true)
		)} s`
	)
end
check(math.abs(seconds("Relay", block, 15, false) - 142) <= 15, "15 Relays fell it in about 2:22")

-- The test building
do
	local model, room = Strongblock.build({ id = "strong", origin = roblox.CFrame.new(0, 0, 0) })
	local problems = Check.run({ model, room })
	for i = 1, math.min(#problems, 12) do
		print(problems[i])
	end
	check(#problems == 0, "the strongblock meets the contract")
	local objective, its =
		Strongblock.build({ id = "objective", origin = roblox.CFrame.new(0, 0, 0), objective = true })
	check(#Check.run({ objective, its }) == 0, "and as an objective building")

	local pieces = Check.pieces(model)
	local function after(ids: { string }): ({ string }, number?)
		local copy = {}
		for _, piece in pieces do
			local one = table.clone(piece)
			one.dead = table.find(ids, piece.id) ~= nil or nil
			table.insert(copy, one)
		end
		return Support.evaluate(copy, Config)
	end
	local fallen = after({ "p11", "p12" })
	local bays = {}
	for _, id in fallen do
		if id:match("^b1") then
			table.insert(bays, id)
		end
	end
	check(#bays == 1 and bays[1] == "b11", `two pillars lost drop one bay, not {table.concat(bays, " ")}`)
	local six = { "p11", "p12", "p13", "p14", "p15", "p16" }
	check(select(2, after(six)) == nil, "6 of 10 supports lost stands")
	table.insert(six, "c11")
	check(select(2, after(six)) == 1, "7 of 10 fells the block")
	for _, id in after({ "p11" }) do
		check(not id:match("^p2"), "a lost pillar does not take the one above")
	end
	for _, id in after({ "c11", "c12", "c13", "c14" }) do
		check(not id:match("^[cpr]%d") and not id:match("^w"), `the ground core gone leaves {id} standing`)
	end
	check(not Strength.targetable("ring") and Strength.targetable("core"), "the frame takes no damage")
	-- A storey fall is what the limits hold back: the seventh support of ten, not the first six.
	local function fells(gone: { string }, last: string): boolean
		local copy = {}
		for _, piece in pieces do
			local one = table.clone(piece)
			one.dead = table.find(gone, piece.id) ~= nil or nil
			table.insert(copy, one)
		end
		return Support.fells(copy, last, Config)
	end
	check(not fells({ "p11", "p12", "p13", "p14", "p15" }, "p16"), "the sixth support is no fall")
	table.remove(six)
	check(fells(six, "c11"), "the seventh is")
end

print(`{checks - failures} of {checks} checks passed`)
if failures > 0 then
	process.exit(1)
end
