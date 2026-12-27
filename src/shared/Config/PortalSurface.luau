--!strict
-- Look and cost of the liquid sheet in a portal spot. Lengths in studs, times in seconds.
-- Read by src/client/Effects/PortalSurface.luau and PortalSurfaceBake.luau.

-- One travelling wave: radians per stud across and up, radians per second, height.
export type Wave = { across: number, up: number, speed: number, height: number }

local waves: { Wave } = {
	{ across = 0.62, up = 0.16, speed = 1.05, height = 0.30 },
	{ across = 1.05, up = -0.34, speed = 1.5, height = 0.17 },
	{ across = 0.38, up = 0.52, speed = 0.8, height = 0.16 },
	{ across = 1.9, up = 0.7, speed = 2.3, height = 0.05 },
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
	RELIEF_IDLE = 0.85,
	RELIEF_NEAR = 1.35,
	-- Share of the relief left at the frame, and how far from the frame it is back to full.
	EDGE_RELIEF = 0.4,
	EDGE_WIDTH = 1.4,

	-- Studs covered by one repeat of the texture. Wider than the sheet, so no repeat is ever visible.
	TEXTURE_SPAN = 16,
	-- Texture repeats per second, left to right.
	FLOW_SPEED = 0.055,

	-- Second, darker layer behind the sheet.
	BACK_DEPTH = 1.1,
	BACK_SPAN = 23,
	BACK_FLOW_SPEED = 0.022,
	BACK_TINT = Color3.fromRGB(150, 120, 190),
	BACK_GLOW = 0.35,
	BACK_GLOW_CLOSED = 0.1,

	GLOW_IDLE = 0.52,
	GLOW_NEAR = 0.66,

	-- A player this close brings the sheet to its near state, fading over the second distance.
	PLAYER_NEAR = 14,
	PLAYER_FADE = 12,
	NEAR_RESPONSE = 3,

	OPEN_TIME = 0.75,
	CLOSE_TIME = 0.55,
	-- The wave front of the sweep.
	FRONT_HEIGHT = 0.7,
	FRONT_WIDTH = 1.3,
	FRONT_LINE = 0.11,
	-- Half the line's width per stud of distance, once that is wider.
	FRONT_LINE_FAR = 0.0035,
	FRONT_GLOW = 1.5,
	FRONT_COLOR = Color3.fromRGB(176, 128, 255),

	-- Raking light, so crests catch light. Only on detailed panels. Offset from the sheet's middle: right, up, out.
	RAKE_OFFSET = Vector3.new(-8.6, 1.6, 4.2),
	RAKE_COLOR = Color3.fromRGB(176, 96, 255),
	RAKE_BRIGHTNESS = 2,
	RAKE_RANGE = 26,
	RAKE_ANGLE = 115,
	-- Spill on the reveal, floor and wall, on every open panel.
	SPILL_OFFSET = Vector3.new(0, -3.5, 2.6),
	SPILL_COLOR = Color3.fromRGB(140, 66, 255),
	SPILL_BRIGHTNESS = 2.4,
	SPILL_RANGE = 13,
	-- How far the spill light follows the waves, and how much they dim it.
	SPILL_DRIFT = 3.5,
	SPILL_PULSE = 0.3,

	TEXTURE_PIXELS = 512,
	-- Milliseconds per frame spent drawing the texture while the game loads.
	BAKE_BUDGET = 3,
	DEEP = Color3.fromRGB(24, 7, 76),
	BODY = Color3.fromRGB(116, 30, 208),
	CREST = Color3.fromRGB(210, 176, 255),
	-- Opacity of the darkest and brightest parts of the body. Crest lines are solid.
	OPACITY_DEEP = 0.5,
	OPACITY_BODY = 0.95,
})
