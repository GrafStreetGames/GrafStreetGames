--!strict
-- The match: two teams fighting over A, B and C. Conquest is a WORKING ASSUMPTION, and so is every number here:
-- see docs/GAME_DESIGN.md. Times are in seconds, distances in studs.
export type Side = "North" | "South"

return {
	TeamSize = 15,
	MinPlayers = 1,
	Warmup = 30,
	Live = 900,
	End = 15,
	-- Open question to the user: does the match start with everyone back at base and no portals left over?
	ReloadAtLive = true,

	Score = { target = 600, every = 2 }, -- one point per held objective every `every` seconds
	PointsPerKill = 0,

	Capture = {
		tick = 0.1,
		captureTime = 10, -- neutral to owned with one player
		speed = { 1, 4 / 3, 5 / 3, 2 }, -- by players of one team in the zone; more than four add nothing
		decayTime = 20, -- an empty zone goes back to its owner's state at this rate
	},
	-- A slow server catches up at most this far, and the match clock moves with it.
	MaxCatchUp = 1,

	RespawnTime = 5,
	-- Seconds between tries when a character fails to load. The last one repeats, so nobody stays dead.
	LoadRetry = { 1, 2, 4, 8 },
	Protection = { seconds = 3, distance = 70 },
	Balance = { gap = 2, after = 10, sameAgain = 180, notInLast = 60 },
	-- A death without a lethal shot goes to the last attacker within this long.
	FallCredit = 8,
	Pads = { bodyRadius = 6, reserve = 2 },
	-- Frames the camera is still held towards the plaza once it follows the new body.
	Face = { frames = 10, timeout = 5 },

	Teams = {
		North = {
			name = "North",
			brick = BrickColor.new("Bright blue"),
			color = Color3.fromRGB(86, 168, 255),
			-- The neon ring on the ground: deeper, so it is not mistaken for the cyan of the gadgets.
			ringColor = Color3.fromRGB(32, 72, 255),
		},
		South = {
			name = "South",
			brick = BrickColor.new("Neon orange"),
			color = Color3.fromRGB(255, 138, 72),
			ringColor = Color3.fromRGB(255, 92, 20),
		},
	},

	-- Objective ring segments nobody has filled, while the match runs: pale, so they do not read as a team.
	neutralRingColor = Color3.fromRGB(72, 88, 112), -- dim: the ring lights up only as a team takes it

	-- A thin outline in the enemy's colour on enemies in direct view. A default: false turns it off.
	EnemyOutline = true,
	Outline = {
		-- At once. Roblox draws up to 255 Highlights; this is for a readable screen. Protected teammates have theirs.
		max = 12,
		keep = 0.8, -- how much better a new enemy has to be to take an outline over (lower is stickier)
		transparency = 0.2,
		fadeIn = 0.1, -- seconds
		fadeOut = 0.2,
		grace = 0.15, -- seconds out of sight before it starts to fade; Roblox already hides what is covered
		-- Dust from rubble hides the outline behind it: a cloud counts this much wider than its emitter.
		dustSpread = 2,
	},

	Markers = {
		mateFade = 200, -- teammate chevrons fade beyond this
		mateNames = 60, -- teammate names only this close, near the crosshair
	},
	Feed = { rows = 5, seconds = 5 },
	-- Where the top bar starts. The menu's touch button takes the top right corner (`corner` wide); on a screen so
	-- narrow that the bar would reach it, the bar sits at `touchY`, under the button and its line of text.
	TopBar = { y = 6, height = 58, touchY = 80, corner = 128 },
	-- A dead body breaks into voxel pieces on every screen. Looks only.
	Collapse = {
		pieces = 14,
		size = 0.9, -- edge of a piece, studs
		speed = 7, -- sideways
		lift = 9, -- upwards
		gravity = 70,
		spin = 6, -- radians a second while in the air
		hold = 1.2, -- seconds before the pieces start to fade
		fade = 0.8,
	},
}
