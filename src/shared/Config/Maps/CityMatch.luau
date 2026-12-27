--!strict
-- Where the match happens on the city map. Kept apart from City.luau, so that a new bake keeps it.
local function zone(name: string, center: Vector3, radius: number)
	return { name = name, center = center, radius = radius, height = 12 }
end

return {
	-- `center` is on the floor. The radius is the painted ring, and the height keeps out the storeys above and below.
	Zones = {
		zone("A", Vector3.new(-384, 28, 0), 28),
		zone("B", Vector3.new(0, -24, 0), 48),
		zone("C", Vector3.new(384, 28, 0), 28),
	},
	-- Spawn pads of the north base; the south base is the same turned by 180 degrees. All face the plaza.
	Spawns = {
		x = { -40, -20, 0, 20, 40 },
		z = { -464, -452, -440 },
		floor = 28,
	},
}
