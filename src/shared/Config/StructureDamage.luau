--!strict
-- What bullets do to buildings and glass; how much a wall takes is in Config/Strength. FIRST GUESSES, not playtested. Plain values only, for the Lune tests.

local StructureDamage = {
	-- Per bullet, and per pellet for the Breaker
	points = {
		Relay = 10,
		Zip = 6,
		Breaker = 6,
		Vesper = 60,
		Cadence = 12,
		Beacon = 12,
		RPG = 150,
	} :: { [string]: number },
	paneToughness = 30,

	spot = 2.5, -- bullets within this of an earlier one count towards the same bite
	bitesPerSecond = 12, -- whole server; the rest wait in line
}

return StructureDamage
