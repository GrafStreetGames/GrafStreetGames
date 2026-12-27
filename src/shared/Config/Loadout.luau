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
		Gadget = {},
	} :: { [string]: { string } },
	-- The beginner kit: a new player spawns with it at once, with no forced menu.
	Default = { Primary = "Relay", Sidearm = "Beacon", Gadget = "" } :: { [string]: string },

	-- True carries all six guns and ignores the two weapon slots. For testing.
	AllWeapons = false,
	-- Two guns and no pickups would run dry, so reserve ammo never runs out.
	InfiniteReserve = true,
	-- A new kit applies at the next spawn. It also applies at once this soon after
	-- spawning, this close to the spawn, until the player shoots or is hurt.
	FreeSwap = { seconds = 15, distance = 40 },
	Requests = { perSecond = 4 },

	Text = {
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
