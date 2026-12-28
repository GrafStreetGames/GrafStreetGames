--!strict

-- What a player carries into a fight. Every choice here is a working assumption
-- until the team confirms it: see docs/GAME_DESIGN.md.
export type Slot = "Primary" | "Sidearm" | "Special" | "Gadget"
export type Text = { tags: { string }, line: string }

return {
	-- Weapon names from Config/Weapons. An empty list hides the slot.
	Slots = {
		Primary = { "Relay", "Zip", "Breaker", "Vesper", "Cadence" },
		Sidearm = { "Beacon" },
		Special = { "Katana", "RPG" },
		Gadget = { "Burst", "Barrier" },
	} :: { [string]: { string } },
	-- The beginner kit: a new player spawns with it at once, with no forced menu.
	Default = { Primary = "Relay", Sidearm = "Beacon", Special = "Katana", Gadget = "Burst" } :: { [string]: string },

	-- True carries every weapon and ignores the three weapon slots. For testing.
	AllWeapons = false,
	-- Standard guns have unlimited reserve ammo.
	InfiniteReserve = true,
	-- A living player may change the whole kit at most once per interval.
	SwapCooldown = 5,
	Requests = { perSecond = 4 },

	Gadgets = {
		Burst = {
			cooldown = 18,
			fuse = 1.6,
			speed = 85,
			gravity = 90,
			bounce = 0.35,
			radius = 14,
			fullRadius = 4,
			damage = 85,
			edgeDamage = 25,
		},
		Barrier = { cooldown = 25, life = 12, size = Vector3.new(8, 4, 1), ahead = 6, portalClearance = 14 },
	},

	Text = {
		Burst = {
			tags = { "THROWN", "BLAST" },
			line = "Bounces, then bursts after a moment. Cover stops it. 18 s to recharge.",
		},
		Barrier = {
			tags = { "COVER", "PLACED" },
			line = "Low wall that stops shots. Needs flat open ground, away from portals. 25 s.",
		},
		Relay = {
			tags = { "ALL-ROUND", "AUTOMATIC" },
			line = "Steady automatic fire that works at most distances.",
		},
		Zip = {
			tags = { "CLOSE", "FAST" },
			line = "Very fast fire for rooms, stairs and portal exits.",
		},
		Breaker = {
			tags = { "POINT BLANK", "PELLETS" },
			line = "One heavy blast that fades quickly with distance.",
		},
		Vesper = {
			tags = { "LONG RANGE", "SCOPE" },
			line = "A slow, scoped shot that hits very hard.",
		},
		Cadence = {
			tags = { "MID RANGE", "BURST" },
			line = "Three rounds per trigger pull, accurate when aimed.",
		},
		Katana = {
			tags = { "MELEE", "CLOSE" },
			line = "Time each swing as you close the gap. Walls block the blade.",
		},
		RPG = {
			tags = { "ROCKET", "BLAST" },
			line = "Lead moving targets. Rockets drop in flight and break cover on impact.",
		},
		Beacon = {
			tags = { "SIDEARM", "QUICK DRAW" },
			line = "The standard sidearm, quick to bring up.",
		},
	} :: { [string]: Text },
}
