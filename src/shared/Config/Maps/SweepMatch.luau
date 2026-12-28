--!strict
-- Where the match happens on the curved city. Three of the five points are open at once (owner's decision).
local function zone(name: string, center: Vector3, radius: number)
	return { name = name, center = center, radius = radius, height = 12 }
end

return {
	-- `center` is on the floor. The radius is the painted ring.
	Zones = {
		zone("A", Vector3.new(-423.5, 28, 0), 24),
		zone("B", Vector3.new(0, -24, 0), 48),
		zone("C", Vector3.new(423.5, 28, 0), 24),
		zone("D", Vector3.new(261.3, 28, -359.3), 24),
		zone("E", Vector3.new(-261.3, 28, 359.3), 24),
	},
	-- WORKING ASSUMPTION, only the number three is decided: the sets and times. A and C are twins, D and E are twins
	-- and B is the middle, so each set is fair and B is always open. The match starts with the first set. Seconds are of
	-- live play; the next set is announced `warning` seconds before it opens.
	Rotation = {
		sets = { { "A", "B", "C" }, { "D", "B", "E" } },
		every = 300,
		warning = 30,
	},
	-- Spawn pads of the north base; the south base is the same turned by 180 degrees.
	Spawns = {
		x = { -40, -20, 0, 20, 40 },
		z = { -618, -606, -594 },
		floor = 28,
		-- The doorways out of the pad room: each pad faces the one nearest to it.
		doors = { -34, 0, 34 },
		doorZ = -583,
	},
}
