--!strict
-- How a rocket or grenade blast looks. Looks only: damage and reach are in Specials and Loadout.
-- Lengths are shares of the real blast radius times the kind's `scale`; times are seconds.
return table.freeze({
	rocket = table.freeze({ scale = 1, lobes = 6, sparks = 18, chips = 8, puffs = 9 }),
	-- Smaller and thinner, so the two read apart at the same radius.
	grenade = table.freeze({ scale = 0.68, lobes = 5, sparks = 12, chips = 8, puffs = 6 }),

	core = table.freeze({ size = 0.23, life = 0.1 }),
	fire = table.freeze({ size = 0.32, spread = 0.28, life = 0.42 }),
	spark = table.freeze({ length = 0.13, width = 0.2, speed = 4.2, drag = 4, gravity = 55, life = 0.5 }),
	chip = table.freeze({ size = 0.5, speed = 2.6, drag = 1.5, gravity = 90, life = 0.75 }),
	-- `life` is also the longest the smoke can stand in a player's view.
	smoke = table.freeze({ size = 0.34, speed = 1.1, delay = 0.07, life = 0.95 }),
	light = table.freeze({ range = 2, brightness = 7, life = 0.3 }),

	colors = table.freeze({
		core = Color3.fromRGB(255, 232, 150),
		-- The fireball's blocks, the middle one first.
		heat = table.freeze({
			Color3.fromRGB(255, 190, 40),
			Color3.fromRGB(255, 92, 10),
			Color3.fromRGB(255, 138, 18),
			Color3.fromRGB(214, 48, 6),
		}),
		-- Deeper than it looks on screen: neon and bloom push orange towards yellow.
		ember = Color3.fromRGB(255, 82, 10),
		char = Color3.fromRGB(96, 30, 14),
		spark = Color3.fromRGB(255, 166, 52),
		chip = Color3.fromRGB(52, 46, 46),
		smoke = Color3.fromRGB(190, 168, 150),
		soot = Color3.fromRGB(112, 106, 112),
	}),

	-- Caps. The oldest blast makes way for a new one.
	maxBlasts = 6,
	maxDistance = 600,
	thinDistance = 180, -- beyond this a blast draws half its pieces
	-- A camera closer than this share of the radius sees a smaller fireball, never a screen of one colour.
	closeShare = 1.2,
	closeLeast = 0.35,
})
