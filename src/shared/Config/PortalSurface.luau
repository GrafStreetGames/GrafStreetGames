--!strict
-- Look and cost of the liquid sheet in a portal spot. Lengths in studs, times in seconds.
-- Read by src/client/Effects/PortalSurface.luau and PortalSurfaceBake.luau.

-- One travelling wave: radians per stud across and up, radians per second, height.
export type Wave = { across: number, up: number, speed: number, height: number }

local waves: { Wave } = {
	-- One long swell leads; the rest only roughen it.
	{ across = 0.5, up = 0.15, speed = 1.5, height = 0.46 },
	{ across = 0.98, up = -0.34, speed = 2.2, height = 0.14 },
	{ across = 0.36, up = 0.5, speed = 1.0, height = 0.13 },
	{ across = 1.8, up = 0.7, speed = 2.6, height = 0.035 },
}

return table.freeze({
	-- Parts with this tag are portal spots. The sheet fills the part, facing its Front side.
	TAG = "PortalSurface",
	-- Attribute on a tagged part: true starts it closed.
	START_CLOSED = "StartClosed",
	-- Child of a tagged part that holds the baked still for edit mode. Removed when the live sheet starts.
	STILL = "Still",

	SIZE = Vector2.new(13, 11),

	-- Grids: columns x rows. The detailed grid is only used by the nearest panels.
	NEAR_GRID = Vector2.new(28, 24),
	FAR_GRID = Vector2.new(16, 13),
	BACK_GRID = Vector2.new(10, 8),
	NEAR_PANELS = 3,
	NEAR_DISTANCE = 75,
	-- Opening and closing sweep across a detailed sheet up to this distance; further away they switch at once.
	SWEEP_DISTANCE = 160,
	-- Far panels share this many moving meshes, so neighbours don't match.
	VARIANTS = 3,
	FAR_RATE = 1 / 20,

	WAVES = waves,
	-- Bends the wave fronts so they are never straight.
	BEND = { height = 0.5, up = 0.4, speed = 0.3 },
	-- Relief as a multiple of the wave heights.
	RELIEF_FAR = 0.45,
	RELIEF_IDLE = 0.8,
	RELIEF_NEAR = 1.1,
	-- Share of the relief left at the frame, and how far from the frame it is back to full.
	EDGE_RELIEF = 0.06,
	EDGE_WIDTH = 2,
	-- The sheet reaches this far under the frame's lip on every side, so its own edge is never seen.
	LAP = 0.5,

	-- Brightness follows the swell, so light and dark bands roll across. Colours multiply the texture.
	SHADE_TROUGH = Color3.fromRGB(40, 32, 74),
	SHADE_CREST = Color3.fromRGB(255, 255, 255),
	-- How strongly the shade follows each wave, in the order of WAVES.
	SHADE_WAVES = { 1, 0.3, 0.3, 0 },

	-- Studs covered by one repeat of the texture. Wider than the sheet, so no repeat is ever visible.
	TEXTURE_SPAN = 16,
	-- Texture repeats per second, left to right.
	FLOW_SPEED = 0.11,

	-- Fine veins float this far in front of the sheet, which gives parallax. They fade out between the two distances.
	VEIL_GAP = 0.35,
	VEIL_FADE = Vector2.new(28, 60),
	VEIL_GLOW = 1.1,

	-- The dark layer behind the sheet. It is what a closed spot shows.
	-- Must stay deeper than the lowest trough, or it cuts dark holes in the sheet: the wave heights added up, times
	-- 0.75, times the strongest relief (RELIEF_NEAR + SETTLE_RELIEF).
	BACK_DEPTH = 1.1,
	-- It reaches this far past the sheet on every side, so no gap shows from an angle.
	BACK_LAP = 2,
	BACK_SPAN = 23,
	BACK_FLOW_SPEED = 0.022,
	BACK_TINT = Color3.fromRGB(150, 130, 180),
	BACK_GLOW = 0.8,

	EMISSIVE = Color3.fromRGB(255, 218, 230),
	GLOW_IDLE = 1.35,
	GLOW_NEAR = 1.45,
	-- 0 is a mirror, 1 is matte. Metal reflects in the sheet's own violet instead of a milky grey.
	ROUGHNESS = 0.85,
	METALNESS = 1,

	-- Thin light line where the sheet meets the frame: thickness, and how far in front of the spot's plane.
	EDGE_LINE = 0.05,
	EDGE_LINE_OFFSET = 0.16,
	EDGE_OPEN = Color3.fromRGB(104, 40, 225),
	EDGE_CLOSED = Color3.fromRGB(62, 28, 112),

	-- A player this close brings the sheet to its near state, fading over the second distance.
	PLAYER_NEAR = 14,
	PLAYER_FADE = 12,
	NEAR_RESPONSE = 3,

	OPEN_TIME = 0.75,
	CLOSE_TIME = 0.55,
	-- The wave front of the sweep: a swell that is steep ahead and long behind.
	FRONT_HEIGHT = 0.8,
	FRONT_WIDTH = 2.6,
	-- The glow floats this far above the front.
	FRONT_LIFT = 0.1,
	-- Soft glow around the front, half its width, and the thin hot core as a share of that.
	FRONT_GLOW_WIDTH = 1.7,
	FRONT_CORE = 0.035,
	FRONT_GLOW = 1.4,
	FRONT_COLOR = Color3.fromRGB(128, 44, 240),
	FRONT_HOT = Color3.fromRGB(226, 190, 255),
	-- From further away than this the front grows with distance, or it would break up into dots.
	FRONT_FAR = 40,
	-- After a sweep the sheet stays rougher and brighter, then eases back.
	SETTLE_TIME = 0.5,
	SETTLE_RELIEF = 0.45,
	SETTLE_GLOW = 0.45,
	SETTLE_SPILL = 0.6,

	-- Raking light, so crests catch light. Only on detailed panels. Offset from the sheet's middle: right, up, out.
	RAKE_OFFSET = Vector3.new(-8.6, 1.6, 4.2),
	RAKE_COLOR = Color3.fromRGB(176, 96, 255),
	RAKE_BRIGHTNESS = 0.5,
	RAKE_RANGE = 26,
	RAKE_ANGLE = 115,
	-- Spill on the reveal, floor and wall, on every panel.
	SPILL_OFFSET = Vector3.new(0, -1, 7),
	SPILL_COLOR = Color3.fromRGB(150, 62, 255),
	SPILL_BRIGHTNESS = 2,
	SPILL_CLOSED = 0.3,
	SPILL_RANGE = 28,
	-- How far the spill light follows the waves, and how much they dim it.
	SPILL_DRIFT = 4,
	SPILL_PULSE = 0.4,

	TEXTURE_PIXELS = 512,
	-- Milliseconds per frame spent drawing the texture while the game loads.
	BAKE_BUDGET = 3,
	DEEP = Color3.fromRGB(32, 6, 64),
	BODY = Color3.fromRGB(98, 22, 146),
	CREST = Color3.fromRGB(178, 138, 214),
})
