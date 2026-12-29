--!strict
-- How a rocket or grenade blast looks. Looks only: damage and reach are in Specials and Loadout.
-- Lengths are shares of the real blast radius times the kind's `scale`; times are seconds.
return table.freeze({
	rocket = table.freeze({
		scale = 1.15,
		blocks = table.freeze({ 4, 7, 9 }), -- hot inside, orange round it, dark at the rim
		flames = 14,
		blazes = 12,
		sparks = 16,
		chips = 8,
		puffs = 11,
	}),
	-- Smaller and thinner, so the two read apart at the same radius.
	grenade = table.freeze({
		scale = 0.72,
		blocks = table.freeze({ 3, 5, 7 }),
		flames = 8,
		blazes = 8,
		sparks = 10,
		chips = 8,
		puffs = 8,
	}),

	core = table.freeze({ size = 0.13, life = 0.08 }),
	-- Small blocks over the core in the first instant.
	pop = table.freeze({ count = 6, size = 0.075, out = 0.13, front = 0.3, life = 0.1 }),
	-- The fireball, inside to rim: block size, distance from the middle, how far towards the viewer, seconds, and
	-- the colour at the start, half way and at the end of `life`. `shrink` is when it starts to shrink and when it
	-- is gone, in seconds: the rim goes first.
	fire = table.freeze({
		table.freeze({
			size = 0.155,
			out = 0.13,
			front = 0.17,
			life = 0.6,
			shrink = table.freeze({ 0.18, 0.3 }),
			glow = true,
			tones = table.freeze({
				table.freeze({
					Color3.fromRGB(208, 142, 96),
					Color3.fromRGB(184, 98, 58),
					Color3.fromRGB(172, 112, 46),
				}),
			}),
		}),
		table.freeze({
			size = 0.19,
			out = 0.23,
			front = 0.05,
			life = 0.66,
			shrink = table.freeze({ 0.155, 0.27 }),
			glow = false,
			tones = table.freeze({
				table.freeze({
					Color3.fromRGB(255, 166, 62),
					Color3.fromRGB(194, 100, 36),
					Color3.fromRGB(66, 38, 30),
				}),
				table.freeze({
					Color3.fromRGB(232, 132, 44),
					Color3.fromRGB(152, 80, 34),
					Color3.fromRGB(54, 36, 32),
				}),
			}),
		}),
		table.freeze({
			size = 0.155,
			out = 0.36,
			front = -0.07,
			life = 0.68,
			shrink = table.freeze({ 0.135, 0.235 }),
			glow = false,
			tones = table.freeze({
				table.freeze({
					Color3.fromRGB(164, 90, 42),
					Color3.fromRGB(98, 50, 30),
					Color3.fromRGB(46, 36, 34),
				}),
				table.freeze({
					Color3.fromRGB(84, 62, 54),
					Color3.fromRGB(62, 50, 46),
					Color3.fromRGB(38, 34, 34),
				}),
			}),
		}),
	}),
	-- Soft fire between the blocks.
	flame = table.freeze({ size = 0.24, speed = 1.5, life = 0.26 }),
	-- The soft fire that takes over from the blocks.
	blaze = table.freeze({ size = 0.3, speed = 1.3, delay = 0.08, life = 0.36 }),
	spark = table.freeze({ length = 0.13, width = 0.2, speed = 4.2, drag = 4, gravity = 55, life = 0.5 }),
	chip = table.freeze({ size = 0.5, speed = 2.6, drag = 1.5, gravity = 90, life = 0.75 }),
	-- `delay + life` is the longest the smoke can stand in a player's view.
	smoke = table.freeze({ size = 0.27, speed = 1.1, rise = 1.4, delay = 0.11, life = 0.9 }),
	light = table.freeze({ range = 2, brightness = 7, rise = 0.07, life = 0.3 }),

	colors = table.freeze({
		core = Color3.fromRGB(255, 244, 226),
		flame = Color3.fromRGB(255, 128, 34),
		pop = Color3.fromRGB(230, 122, 34),
		popDeep = Color3.fromRGB(216, 100, 34),
		ember = Color3.fromRGB(172, 76, 34),
		light = Color3.fromRGB(255, 140, 52),
		spark = Color3.fromRGB(255, 122, 62),
		chip = Color3.fromRGB(52, 46, 46),
		smoke = Color3.fromRGB(184, 154, 128),
		soot = Color3.fromRGB(136, 118, 104),
	}),

	-- Caps. The oldest blast makes way for a new one.
	maxBlasts = 6,
	maxDistance = 600,
	thinDistance = 180, -- beyond this a blast draws half its pieces
	-- A camera closer than `closeFrom` studs plus `closeShare` of the radius sees a smaller fireball, never a
	-- screen of one colour. Below `closeVeil` of full size its blocks turn see-through as well.
	closeFrom = 3,
	closeShare = 0.8,
	closeLeast = 0.18,
	closeVeil = 0.6,
	closeSeeThrough = 0.55, -- the least transparency right on top of it
})
