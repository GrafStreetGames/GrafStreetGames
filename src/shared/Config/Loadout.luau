--!strict

-- What a player carries into a fight. Every choice here is a working assumption
-- until the team confirms it: see docs/GAME_DESIGN.md.
export type Slot = "Primary" | "Sidearm" | "Gadget"
export type Text = { tags: { string }, line: string }

return {
	-- Weapon names from Config/Weapons. An empty list hides the slot.
	Slots = {
		Primary = { "Relay", "Zip", "Breaker", "Vesper", "Cadence" },
		Sidearm = { "Beacon" },
		Gadget = { "Burst", "Barrier" },
	} :: { [string]: { string } },
	-- The beginner kit: a new player spawns with it at once, with no forced menu.
	Default = { Primary = "Relay", Sidearm = "Beacon", Gadget = "Burst" } :: { [string]: string },

	-- True carries all six guns and ignores the two weapon slots. For testing.
	AllWeapons = false,
	-- Two guns and no pickups would run dry, so reserve ammo never runs out.
	InfiniteReserve = true,
	-- A new kit applies at the next spawn. It also applies at once this close to
	-- the spawn until the player shoots, uses a gadget or is hurt. The clock only
	-- starts once they have moved `still` studs.
	FreeSwap = { seconds = 15, distance = 40, still = 6 },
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
		Beacon = {
			tags = { "SIDEARM", "QUICK DRAW" },
			line = "The standard sidearm, quick to bring up.",
		},
	} :: { [string]: Text },
}
