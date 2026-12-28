--!strict
-- Distance in studs, full swing arc in degrees, timing in seconds.
return table.freeze({
	Katana = table.freeze({ reach = 8, arc = 105, delay = 0.10 }),
	RPG = table.freeze({
		radius = 14,
		glassRadius = 6,
		fullRadius = 4,
		edgeDamage = 18,
		speed = 150,
		gravity = 16,
	}),
})
