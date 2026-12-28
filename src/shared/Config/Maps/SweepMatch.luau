--!strict
-- Where the match happens on the curved city. How many points are open at once is the owner's decision: all five are
-- listed for now.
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
