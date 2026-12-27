--!strict
-- Look and cost of the liquid sheet on every wall that takes a portal. Lengths in studs, times in seconds.
-- Read by src/client/Effects/PortalSheets.

-- One travelling wave: radians per stud across and up, radians per second, height.
export type Wave = { across: number, up: number, speed: number, height: number }

local waves: { Wave } = {
	-- One long swell leads; the rest only roughen it.
	{ across = 0.5, up = 0.15, speed = 1.1, height = 0.46 },
	{ across = 0.98, up = -0.34, speed = 1.6, height = 0.14 },
	{ across = 0.36, up = 0.5, speed = 0.75, height = 0.13 },
	{ across = 1.8, up = 0.7, speed = 1.9, height = 0.035 },
}

return table.freeze({
	-- Skip the meshes and show the plain look, to check it. A player sees it when the meshes can't be made.
	FORCE_FALLBACK = false,

	WAVES = waves,
	-- Bends the wave fronts so they are never straight.
	BEND = { height = 0.5, up = 0.4, speed = 0.22 },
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

	-- Grids: columns x rows. The nearest few panels get their own detailed mesh.
	NEAR_GRID = Vector2.new(22, 20),
	FAR_GRID = Vector2.new(14, 12),
	DETAIL_PANELS = 3,
	DETAIL_DISTANCE = 75,
	-- Further panels with portals on them need a mesh of their own too, with holes. This many at most; any more show
	-- the plain dark wall behind the portals.
	OCCUPIED_PANELS = 4,
	-- Panels of one size share this many moving meshes, so neighbours don't match.
	VARIANTS = 3,

	-- A placed portal: the sheet is cut to its oval, lies flat against the wall round it and is darkened there.
	HOLE_MARGIN = 0.05,
	HOLE_OFF_WALL = 0.07,
	MOAT = 2.4,
	MOAT_SHADE = 0.12,

	-- Brightness follows the swell, so light and dark bands roll across. Colours multiply the texture.
	SHADE_TROUGH = Color3.fromRGB(40, 32, 74),
	SHADE_CREST = Color3.fromRGB(255, 255, 255),
	-- How strongly the shade follows each wave, in the order of WAVES.
	SHADE_WAVES = { 1, 0.3, 0.3, 0 },

	-- Studs covered by one repeat of the texture. Wider panels stretch the span, so no repeat is ever visible.
	TEXTURE_SPAN = 16,
	-- Texture repeats per second, left to right.
	FLOW_SPEED = 0.08,

	-- Fine veins float this far in front of the sheet, which gives parallax. They fade out between the two distances.
	VEIL_GAP = 0.3,
	VEIL_FADE = Vector2.new(28, 60),
	VEIL_GLOW = 1.0,

	EMISSIVE = Color3.fromRGB(255, 218, 230),
	GLOW_IDLE = 1.05,
	-- Aimed at with a portal ready.
	GLOW_LIVE = 1.8,
	-- Aimed at where no portal fits.
	GLOW_REFUSED = 0.5,
	-- 0 is a mirror, 1 is matte. Metal reflects in the sheet's own violet instead of a milky grey.
	ROUGHNESS = 0.85,
	METALNESS = 1,

	-- How often the aim is tried, per second.
	AIM_RATE = 10,
	AIM_RESPONSE = 7,
	-- How much faster the waves run when aimed at: 1 is twice as fast.
	LIVE_SPEED = 1.4,

	-- The one thin pale line round the sheet and the small marks off its corners: thickness, how far they stand off the
	-- part's face, how long each arm of a corner mark is and how far out it sits.
	EDGE_LINE = 0.14,
	EDGE_LINE_OFFSET = 0.12,
	EDGE_COLOR = Color3.fromRGB(190, 214, 228),
	MARK_LENGTH = 1.1,
	MARK_GAP = 0.45,

	-- Raking light, so crests catch light. Only on detailed panels. Offset from the sheet's middle: right, up, out.
	RAKE_OFFSET = Vector3.new(-8.6, 1.6, 4.2),
	RAKE_COLOR = Color3.fromRGB(176, 96, 255),
	RAKE_BRIGHTNESS = 0.4,
	RAKE_RANGE = 18,
	RAKE_ANGLE = 115,
	-- Violet spill on the frame and floor, on the nearest few panels only, so a street is never bathed in it.
	SPILL_PANELS = 3,
	SPILL_DISTANCE = 90,
	SPILL_OFFSET = Vector3.new(0, -2.5, 3),
	SPILL_COLOR = Color3.fromRGB(150, 62, 255),
	SPILL_BRIGHTNESS = 0.7,
	SPILL_RANGE = 14,

	-- Reduced motion: slower and flatter. Low graphics quality (set by hand, this level or lower): one detailed panel,
	-- no veins, no lights.
	CALM_SPEED = 0.3,
	CALM_RELIEF = 0.55,
	LOW_QUALITY = 3,

	-- The plain look: the wall painted violet with soft bands drifting across.
	PLAIN_WALL = Color3.fromRGB(46, 14, 86),
	PLAIN_RATE = 15,
	PLAIN_DISTANCE = 150,

	TEXTURE_PIXELS = 512,
	-- Milliseconds per frame spent drawing the texture while the game loads.
	BAKE_BUDGET = 3,
	DEEP = Color3.fromRGB(32, 6, 64),
	BODY = Color3.fromRGB(98, 22, 146),
	CREST = Color3.fromRGB(178, 138, 214),
})
