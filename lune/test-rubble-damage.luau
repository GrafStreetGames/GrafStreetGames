-- Tests how falling rubble hurts players. Usage: lune run test-rubble-damage [table]
local process = require("@lune/process")

local Config = require("../src/shared/Config/RubbleDamage")
local Destruction = require("../src/shared/Config/Destruction")
local RubbleDamage = require("../src/shared/Destruction/RubbleDamage")

local STEP = 1 / 60
local GRAVITY = 196.2
local BIG, SMALL = 1200, 24
local HIGH, SHORT = 40, 0.7

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

-- Drops a piece `studs` with the game's speed cap.
local function drop(fall: RubbleDamage.Fall, volume: number, studs: number)
	local speed, done = 0, 0
	while done < studs do
		speed = math.min(speed + GRAVITY * STEP, Destruction.chunk.maxFallSpeed)
		done += speed * STEP
		RubbleDamage.advance(fall, volume, 0, -speed, 0, STEP, Config)
	end
end

local function move(fall: RubbleDamage.Fall, volume: number, vx: number, vy: number, seconds: number)
	for _ = 1, math.ceil(seconds / STEP) do
		RubbleDamage.advance(fall, volume, vx, vy, 0, STEP, Config)
	end
end

local function falling(volume: number, studs: number): RubbleDamage.Fall
	local fall = RubbleDamage.newFall()
	drop(fall, volume, studs)
	return fall
end

-- The piece is right above the player's head.
local function onHead(fall: RubbleDamage.Fall, who: any): number
	return RubbleDamage.strike(fall, who, 0, -2.5, 0, Config)
end

if process.args[1] == "table" then
	local heights = { 8, 12, 16, 20, 24, 40 }
	print("volume  " .. table.concat(heights, "    "))
	for _, volume in { 24, 64, 128, 256, 350, 600, 900, 1800 } do
		local row = {}
		for _, height in heights do
			table.insert(row, string.format("%3d%%", math.round(onHead(falling(volume, height), "a") * 100)))
		end
		print(string.format("%6d  %s", volume, table.concat(row, "  ")))
	end
	return
end

-- Size and height
check(onHead(falling(SMALL, HIGH), "a") == 0, "small piece, high fall: nothing")
check(onHead(falling(BIG, SHORT), "a") == 0, "large piece, short fall: nothing")
check(onHead(falling(BIG, HIGH), "a") == 1, "large piece, high fall: kills")
check(onHead(falling(Config.lethalVolume - 100, HIGH), "a") < 1, "a bit too small to kill")
check(onHead(falling(BIG, Config.lethalFall - 4), "a") < 1, "a bit too low to kill")

-- Scaling: never drops with size, height or speed, never leaves 0 to 1, no sudden jumps.
do
	local function at(volume: number, fallen: number, speed: number): number
		return RubbleDamage.damage(
			{ volume = volume, fallen = fallen, speed = speed, state = "falling" },
			Config
		)
	end
	local good, smooth = true, true
	for volume = 0, 1500, 50 do
		for fallen = 0, 40, 2 do
			for speed = 0, 80, 10 do
				local share = at(volume, fallen, speed)
				good = good and share >= 0 and share <= 1
				good = good
					and at(volume + 50, fallen, speed) >= share
					and at(volume, fallen + 2, speed) >= share
					and at(volume, fallen, speed + 10) >= share
				smooth = smooth and at(volume + 1, fallen, speed) - share < 0.01
				smooth = smooth and at(volume, fallen + 0.1, speed) - share < 0.03
			end
		end
	end
	check(good, "damage grows with size, height and speed, within 0 to 1")
	check(smooth, "damage has no jumps")
	local middle =
		at((Config.minVolume + Config.lethalVolume) / 2, (Config.minFall + Config.lethalFall) / 2, 70)
	check(middle > 0.2 and middle < 0.3, "half size and half height: about a quarter")
end

-- Collapses, from contacts logged in Studio on the test buildings: one row per piece that reached the player,
-- as { cubic studs, studs fallen, speed towards them }.
do
	local function health(pieces: { { number } }): number
		local lost = 0
		for _, piece in pieces do
			local fall = RubbleDamage.newFall()
			fall.state = "falling"
			fall.volume, fall.fallen, fall.vy = piece[1], piece[2], -piece[3]
			lost += onHead(fall, "a")
		end
		return math.max(100 - lost * 100, 0)
	end
	check(health({ { 839, 2.9, 40 }, { 512, 12.3, 68 } }) == 0, "two storeys on them: dead")
	check(health({ { 575, 3, 40 }, { 468, 10, 26 }, { 1380, 12.2, 53 } }) == 0, "three storeys on them: dead")
	local corners = {
		{ { 164, 2.3, 34 }, { 272, 2.8, 42 } },
		{ { 203, 2.4, 42 }, { 203, 2.4, 35 } },
		{ { 261, 1.9, 36 }, { 301, 1.8, 35 } },
		{ { 286, 2.2, 41 } },
	}
	for _, corner in corners do
		local lost = 100 - health(corner)
		check(lost >= 25 and lost <= 60, `a corner right above hurts but does not kill: {lost}`)
	end
	check(health({ { 96, 16, 70 } }) == 100, "a small piece from high up: harmless")
	check(health({ { 900, 1, 20 } }) == 100, "a large piece dropping a stud: harmless")
	check(health({ { 900, 2, 28 } }) > 80, "a large piece dropping two studs: a knock")
end

-- Lying still, pushed, walked into
do
	local fall = falling(BIG, HIGH)
	RubbleDamage.stop(fall)
	check(onHead(fall, "a") == 0, "resting: nothing")
	move(fall, BIG, 5, 0, 1)
	check(fall.state == "pushed" and onHead(fall, "a") == 0, "pushed sideways: nothing")
	move(fall, BIG, 5, -4, 3)
	check(onHead(fall, "a") == 0, "pushed down a slope: nothing")
	for _, state in { "resting", "pushed" } do
		local share =
			RubbleDamage.damage({ volume = 1e6, fallen = 1e6, speed = 1e6, state = state :: any }, Config)
		check(share == 0, `{state} is 0 whatever the numbers`)
	end
	local beside = falling(BIG, HIGH)
	check(RubbleDamage.strike(beside, "a", 3, 0, 0, Config) == 0, "running into the side of a falling piece")
	check(RubbleDamage.strike(beside, "a", 0, 3, 0, Config) == 0, "standing on a falling piece")
	check(onHead(beside, "a") == 1, "a harmless touch does not use up the hit")
end

-- Direction
check(RubbleDamage.approach(0, -70, 0, 0, -2, 0) == 70, "from straight above")
check(math.abs(RubbleDamage.approach(0, -70, 0, 2, -2, 0) - 49.5) < 0.1, "from above at 45 degrees")
check(RubbleDamage.approach(0, -70, 0, 0, 0, 0) == 70, "already around the player")
check(RubbleDamage.strike(falling(BIG, HIGH), "a", 3, -1, 0, Config) < 0.5, "a glancing hit hurts less")

-- Two pieces, and one hit per fall
do
	local one, two = falling(200, 20), falling(200, 20)
	local first, second = onHead(one, "a"), onHead(two, "a")
	check(first > 0 and first < 1 and first == second, "two pieces at once both hurt")
	check(onHead(one, "a") == 0 and onHead(two, "a") == 0, "the same piece touching twice hurts once")
	do
		local tilted = falling(BIG, HIGH)
		local brush = RubbleDamage.strike(tilted, "a", 2, -1.2, 0, Config)
		check(brush > 0 and brush < 1, "a brush hurts a little")
		check(onHead(tilted, "a") == 1, "landing on them right after still kills")
		check(onHead(tilted, "a") == 0, "and no more")
		local lighter = falling(200, 20)
		local whole = onHead(falling(200, 20), "a")
		local part = RubbleDamage.strike(lighter, "a", 2, -1.2, 0, Config)
		local rest = onHead(lighter, "a")
		check(part > 0 and math.abs(part + rest - whole) < 1e-6, "a brush and a landing add up to one hit")
	end
	check(onHead(one, "b") == first, "another player is hurt by the same piece")
	move(one, 200, 0, -70, 0.3)
	check(one.fallen > 40 and onHead(one, "a") == 0, "still once when the same fall goes on")
end

-- Landing: the contact itself slows the piece before the server looks.
do
	local fall = falling(BIG, HIGH)
	move(fall, BIG / 2, 0, 0, STEP)
	check(
		fall.state == "landing" and onHead(fall, "a") == 1,
		"braked by the player it hits, even if it split"
	)
	local late = falling(BIG, HIGH)
	move(late, BIG, 0, 0, Config.landingSeconds + STEP * 2)
	check(onHead(late, "a") == 0, "nothing once it has landed")
end

-- A second fall of the same piece
do
	local fall = falling(BIG, HIGH)
	check(onHead(fall, "a") == 1, "first fall")
	move(fall, BIG, 0, 0, 0.5)
	RubbleDamage.stop(fall)
	drop(fall, BIG, SHORT)
	check(onHead(fall, "a") == 0, "a short second fall does not remember the first height")
	move(fall, BIG, 0, 0, 0.5)
	RubbleDamage.stop(fall)
	drop(fall, BIG, HIGH)
	check(onHead(fall, "a") == 1, "a long second fall hurts again")
	local tumble = falling(BIG, HIGH)
	move(tumble, BIG, 0, 0, STEP)
	drop(tumble, BIG, 1.5)
	check(onHead(tumble, "a") < 0.15, "a tumble straight after landing is a new fall")
end

-- Breaking in the air
do
	local parent = falling(BIG, HIGH)
	onHead(parent, "a")
	local child = RubbleDamage.fork(parent, BIG / 2)
	check(onHead(child, "a") == 0, "a broken-off part does not hit the same player again")
	check(onHead(child, "b") > 0, "but keeps the height for others")
	check(onHead(parent, "b") == 1, "and does not use up the parent's hit")
	RubbleDamage.stop(parent)
	check(onHead(RubbleDamage.fork(parent, BIG), "c") == 0, "broken off a resting piece: nothing")
end

local function hits(fall: RubbleDamage.Fall, who: any, team: any?): number
	return RubbleDamage.strike(fall, who, 0, -2.5, 0, Config, team)
end

-- Who caused it: they and their enemies are hurt, their teammates never, through splits and later falls.
do
	local function caused(cause: RubbleDamage.Cause?): RubbleDamage.Fall
		local fall = RubbleDamage.newFall(cause)
		drop(fall, BIG, HIGH)
		return fall
	end
	local ann = { who = "ann", team = "red" }
	local function rules(fall: RubbleDamage.Fall, name: string)
		check(fall.cause == ann, `{name}: the causer is still known`)
		check(hits(fall, "tom", "red") == 0, `{name}: a teammate is unhurt`)
		check(hits(fall, "ann", "red") > 0, `{name}: the causer is hurt`)
		check(hits(fall, "eve", "blue") > 0, `{name}: an enemy is hurt`)
	end
	local first = caused(ann)
	local part = RubbleDamage.fork(first, BIG)
	rules(first, "collapse")
	rules(part, "split in the air")

	move(part, BIG, 0, 0, 0.5)
	RubbleDamage.stop(part)
	drop(part, BIG, HIGH)
	rules(part, "falling again")

	RubbleDamage.stop(first)
	local off = RubbleDamage.fork(first, BIG)
	check(off.cause == ann and hits(off, "eve", "blue") == 0, "off a resting piece: known, harmless so far")
	drop(off, BIG, HIGH)
	rules(off, "broken off a resting piece")

	local unknown = caused(nil)
	check(unknown.cause == nil, "unknown attacker: nobody to credit")
	check(hits(unknown, "tom", "red") > 0 and hits(unknown, "eve", nil) > 0, "unknown attacker: hurts all")
	local solo = caused({ who = "ann" })
	check(hits(solo, "eve", nil) > 0 and hits(solo, "ann", nil) > 0, "without teams everybody is an enemy")

	local above = RubbleDamage.newFall(ann)
	drop(above, BIG, 5)
	check(RubbleDamage.threatens(above, 20, Config, "eve", "blue"), "an enemy is not pushed to safety")
	check(not RubbleDamage.threatens(above, 20, Config, "tom", "red"), "a teammate still is")
end

-- The early push stays for harmless pieces only
check(not RubbleDamage.threatens(falling(SMALL, HIGH), 10, Config), "small piece: push")
check(not RubbleDamage.threatens(falling(BIG, 0.7), 0, Config), "short fall: push")
check(RubbleDamage.threatens(falling(BIG, 5), 10, Config), "will hurt by the time it arrives: no push")

-- A chunk that breaks as it lands: one hit between all its pieces, with the size and speed from before
do
	local ann = { who = "ann", team = "red" }
	local whole = RubbleDamage.newFall(ann)
	drop(whole, BIG, HIGH)
	local a, b = RubbleDamage.shard(whole), RubbleDamage.shard(whole)
	check(a.cause == ann and b.cause == ann, "pieces: the causer is still known")
	check(a.volume == BIG and a.state == "landing", "pieces land with the size of the whole")
	check(hits(a, "eve", "blue") > 0.9, "and hit as hard")
	check(hits(b, "eve", "blue") == 0, "but only one of them does")
	check(hits(b, "tom", "red") == 0, "a teammate is unhurt")
	move(b, BIG, 0, 0, 0.5)
	drop(b, BIG, HIGH)
	check(hits(b, "eve", "blue") == 0, "nor when a piece falls on: still the same collapse")
	check(hits(b, "kim", "blue") > 0, "somebody else can be hit by that")
	local c = RubbleDamage.shard(b)
	check(c.cause == ann and hits(c, "eve", "blue") == 0, "nor after a second break")
	RubbleDamage.stop(b)
	drop(b, BIG, HIGH)
	check(hits(b, "eve", "blue") > 0, "after a rest it is a new fall")
	local before = RubbleDamage.newFall(ann)
	drop(before, BIG, HIGH)
	check(hits(before, "eve", "blue") > 0, "hit before the break")
	check(hits(RubbleDamage.shard(before), "eve", "blue") == 0, "and not again after it")
end

-- Hit through the rubble that already lies on a player, but not through air
do
	local function pile(spans: { { number } }): number
		local list = {}
		for i, span in spans do
			list[i] = { low = span[1], high = span[2] }
		end
		return #RubbleDamage.pressing(5, list, Config.pressGap)
	end
	check(pile({}) == 0, "open sky: nothing presses")
	check(pile({ { 5.2, 8 }, { 8.1, 20 }, { 20.5, 30 } }) == 3, "a stack on the head presses as a whole")
	check(pile({ { 9, 12 }, { 12, 24 } }) == 0, "an air pocket over the head protects")
	check(pile({ { 5, 8 }, { 14, 20 } }) == 1, "a piece still in the air above the pile does not press yet")
	check(pile({ { 4, 20 }, { 6, 9 }, { 20.5, 30 } }) == 3, "a small piece inside the pile does not break it")
end

print(`{checks - failures} of {checks} checks passed`)
if failures > 0 then
	process.exit(1)
end
