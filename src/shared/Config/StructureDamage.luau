--!strict
-- What bullets do to buildings and glass. FIRST GUESSES, not playtested. Plain values only, for the Lune tests.

local StructureDamage = {
	-- Per bullet, and per pellet for the Breaker
	points = {
		Relay = 10,
		Zip = 6,
		Breaker = 6,
		Vesper = 60,
		Cadence = 12,
		Beacon = 12,
	} :: { [string]: number },
	-- Points that one bite out of a material takes
	toughness = {
		glass = 30,
		sign = 30,
		prop = 60,
		wood = 150,
		cladding = 150,
		brick = 220,
		concrete = 300,
		steel = 600,
	} :: { [string]: number },
	defaultToughness = 300,
	pierFactor = 2, -- piers hold a building up, so they take this much more
	paneToughness = 30,

	bite = 2, -- radius in studs
	spot = 2.5, -- bullets within this of an earlier one count towards the same bite
	forgetSeconds = 30, -- wear on a spot nobody has hit for this long is gone
	bitesPerSecond = 12, -- whole server; the rest wait in line
}

return StructureDamage
