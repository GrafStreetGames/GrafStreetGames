--!strict
-- Distance in studs, full swing arc in degrees, timing in seconds.
return table.freeze({
	Katana = table.freeze({
		reach = 8,
		arc = 105,
		delay = 0.14,
		interval = 0.44,
		comboTimeout = 0.85,
		parryWindow = 0.20,
		parryCooldown = 0.65,
		parryArc = 120,
	}),
	RPG = table.freeze({
		radius = 14,
		glassRadius = 6,
		fullRadius = 4,
		edgeDamage = 18,
		speed = 150,
		gravity = 16,
	}),
})
