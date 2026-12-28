--!strict
-- Look and cost of the liquid sheet on every wall that takes a portal. Lengths in studs, times in seconds.
-- Read by src/client/Effects/PortalSheets.

-- One travelling wave: radians per stud across and up, radians per second, height.
export type Wave = { across: number, up: number, speed: number, height: number }

local waves: { Wave } = {
	-- One long swell leads, in step with the bands of the texture: two of them per TEXTURE_SPAN across, one up.
	{ across = 0.785, up = -0.393, speed = 1.3, height = 0.46 },
	{ across = 1.178, up = 0.785, speed = 2.1, height = 0.14 },
	{ across = 0.393, up = -1.178, speed = 0.8, height = 0.13 },
	{ across = 1.8, up = 0.7, speed = 1.9, height = 0.035 },
}

return table.freeze({
	-- Skip the meshes and show the plain look, to check it. A player sees it when the meshes can't be made.
	FORCE_FALLBACK = false,

	WAVES = waves,
	-- Bends the wave fronts so they are never straight. `up` keeps the bend in step with the texture's repeat.
	BEND = { height = 0.9, up = 0.393, speed = 0.35 },
	-- How far the sheet stands off the face of its part, and the least it ever does. It lies flat on the wall, so a
	-- wall run carries over it: the crests stay within a few tenths of a stud.
	BASE = 0.14,
	MIN_OFF_WALL = 0.04,
	-- Relief as a multiple of the wave heights: from far, standing close, and aimed at.
	RELIEF_FAR = 0.18,
	RELIEF_IDLE = 0.25,
	RELIEF_LIVE = 0.36,
	-- How much steeper the light sees the waves than they are, so the flat sheet still shows them.
	RELIEF_SHADING = 3,
	-- Share of the relief left at the edge, and how far from the edge it is back to full.
	EDGE_RELIEF = 0.06,
	EDGE_WIDTH = 2,
	-- The sheet reaches this far past the wall part on every side.
	LAP = 0,

	-- Grids, by the pad's size: studs between points, and the most points a mesh may have, past which the points
	-- spread out. The nearest few panels get their own detailed mesh.
	NEAR_CELL = 0.64,
	NEAR_POINTS = 1600,
	FAR_CELL = 1,
	FAR_POINTS = 640,
	-- A mesh with more points than this is drawn less often: one turn is skipped for each such step.
	POINTS_PER_TURN = 700,
	-- Pads larger than this (square studs) share their far mesh between fewer variants.
	LARGE_AREA = 600,
	-- Past one repeat of the texture, the flow is slowly pushed about so that a large pad never shows the same patch
	-- twice. Studs of push, in full from twice the texture's span.
	WARP = 1.9,
	-- On a pad longer than this, the light and the spill stand by the part of it nearest the player.
	FOCUS_LENGTH = 24,
	DETAIL_PANELS = 3,
	DETAIL_DISTANCE = 75,
	-- Further panels with portals on them need a mesh of their own too. This many at most; any more keep the shared
	-- sheet, which then hides the view through their portals.
	OCCUPIED_PANELS = 12,
	-- Panels of one size share this many moving meshes, so neighbours don't match.
	VARIANTS = 3,

	-- A portal opens in the sheet: the liquid parts to the oval and takes on the portal's colour round it.
	HOLE_MARGIN = 0.05,
	HOLE_OFF_WALL = 0.07,
	-- Studs round the rim where the sheet takes the portal's colour and its waves bend.
	RIM_REACH = 3,
	-- Studs round the rim over which the sheet lies down against the wall.
	RIM_FLAT = 1.1,
	-- How far the bands are bent round the opening and how far they swing along it, in studs, and the height of the
	-- small rings of relief there.
	RIM_BEND = 1.7,
	RIM_SWIRL = 0.7,
	RIM_RIPPLE = 0.09,
	-- The wave from the hit reaches the farthest corner in this many seconds. Its half width in studs and its height.
	WAVE_TIME = 0.5,
	-- On a large pad it takes longer, never running faster than this, in studs a second.
	WAVE_SPEED = 45,
	WAVE_WIDTH = 1.5,
	WAVE_HEIGHT = 0.5,

	-- Brightness follows the swell, so light and dark bands roll across. Colours multiply the texture.
	SHADE_TROUGH = Color3.fromRGB(184, 136, 176),
	SHADE_CREST = Color3.fromRGB(255, 255, 255),
	-- How strongly the shade follows each wave, in the order of WAVES.
	SHADE_WAVES = { 1, 0.3, 0.3, 0 },

	-- A pad no taller than this keeps the pattern above. A taller one is "broad": its shapes grow with its height,
	-- this much of their size again for each NORMAL_HEIGHT more, up to BROAD_MOST times.
	NORMAL_HEIGHT = 14.5,
	BROAD_GROWTH = 1.5,
	BROAD_MOST = 2.5,
	-- A broad pad flows this much slower, in closer and softer tones, and glows less.
	BROAD_SPEED = 0.45,
	BROAD_TONES = {
		Color3.fromRGB(148, 28, 118),
		Color3.fromRGB(166, 34, 132),
		Color3.fromRGB(186, 42, 145),
		Color3.fromRGB(204, 56, 160),
	},
	BROAD_LINE = Color3.fromRGB(214, 74, 170),
	-- Wider than on a normal pad: a thin line drawn large shows the texture's steps.
	BROAD_LINE_WIDTH = 0.36,
	BROAD_TONE_SOFTNESS = 0.6,
	BROAD_GLOW = 0.45,
	-- Its spill light, as a share of a normal pad's: stronger, it lights a hot spot in the middle of the sheet.
	BROAD_SPILL = 0.25,
	-- Its colours are full only within this many studs of the outline or round an open portal; the middle is dimmed.
	BROAD_EDGE = 5,
	BROAD_MIDDLE = Color3.fromRGB(178, 160, 180),
	BROAD_TROUGH = Color3.fromRGB(226, 208, 224),

	-- Studs covered by one repeat of the texture. It is redrawn a quarter a frame, so 15 times a second at 60.
	TEXTURE_SPAN = 16,
	TEXTURE_PIXELS = 128,

	-- The tones from trough to crest and the pale line between them. The red of each also says how much it glows.
	-- Owner, 2026-12-27: pink, hue 310 to 325, not dark purple.
	TONES = {
		Color3.fromRGB(100, 16, 88),
		Color3.fromRGB(162, 30, 130),
		Color3.fromRGB(214, 50, 158),
		Color3.fromRGB(242, 98, 188),
	},
	-- How much of a band it takes to melt into the next, and half the width of the pale line, both 0 to 1.
	TONE_SOFTNESS = 0.22,
	LINE_WIDTH = 0.13,
	LINE = Color3.fromRGB(255, 172, 226),

	EMISSIVE = Color3.fromRGB(255, 214, 240),
	GLOW_IDLE = 1.0,
	-- Aimed at with a portal ready.
	GLOW_LIVE = 1.3,
	-- Aimed at where no portal fits.
	GLOW_REFUSED = 0.5,
	-- 0 is a mirror, 1 is matte. Metal reflects in the sheet's own colour instead of a milky grey.
	ROUGHNESS = 0.85,
	METALNESS = 1,

	-- How often the aim is tried, per second.
	AIM_RATE = 10,
	AIM_RESPONSE = 7,
	-- How much faster the waves run when aimed at: 1 is twice as fast.
	LIVE_SPEED = 1.4,

	-- The one thin pale line round the sheet and the small marks off its corners: thickness, how far they stand off the
	-- part's face, how long each arm of a corner mark is and how far out it sits.
	EDGE_LINE = 0.11,
	EDGE_LINE_OFFSET = 0.12,
	EDGE_COLOR = Color3.fromRGB(116, 134, 156),
	MARK_LENGTH = 1.1,
	MARK_GAP = 0.45,

	-- Raking light, so crests catch light. Only on detailed panels. Offset from the sheet's middle: right, up, out.
	RAKE_OFFSET = Vector3.new(-8.6, 1.6, 4.2),
	RAKE_COLOR = Color3.fromRGB(255, 108, 206),
	RAKE_BRIGHTNESS = 0.4,
	RAKE_RANGE = 18,
	RAKE_ANGLE = 115,
	-- Pink spill on the frame and floor, on the nearest few panels only, so a street is never bathed in it.
	SPILL_PANELS = 3,
	SPILL_DISTANCE = 90,
	SPILL_OFFSET = Vector3.new(0, -2.5, 3),
	SPILL_COLOR = Color3.fromRGB(255, 62, 182),
	SPILL_BRIGHTNESS = 0.7,
	SPILL_RANGE = 14,

	-- Sheets and portal outlines nearer than this move at the full rate, further ones at half of it.
	FULL_RATE_DISTANCE = 45,

	-- Reduced motion: slower and flatter. Low graphics quality (set by hand, this level or lower): one detailed panel,
	-- no veins, no lights.
	CALM_SPEED = 0.3,
	CALM_RELIEF = 0.55,
	LOW_QUALITY = 3,

	-- The plain look: the wall painted pink with soft bands drifting across.
	PLAIN_WALL = Color3.fromRGB(86, 14, 66),
	PLAIN_RATE = 15,
	PLAIN_DISTANCE = 150,

	-- The plain look's three colours, and what the sheet's own part is painted.
	DEEP = Color3.fromRGB(64, 6, 50),
	BODY = Color3.fromRGB(176, 34, 134),
	CREST = Color3.fromRGB(246, 150, 208),
})
