--!strict
-- Tuning numbers for how portals look. Cosmetic only: nothing here affects gameplay.
return table.freeze({
	-- Portals shown see-through at once. Each one keeps its own copy of the map, so this costs memory and frame time.
	MaxLiveViews = 4,
	-- Further away than this a portal shows its opaque surface.
	MaxLiveDistance = 150,
	-- A portal that is already live counts as this much closer, so two similar ones don't swap back and forth.
	LiveBias = 0.8,
	-- Pixels across each view. It covers only the visible part of the opening, so it stays sharp up close.
	Resolution = 1024,
	-- Map parts copied per frame while a map loads.
	PartsPerFrame = 25,

	-- ViewportFrames can't draw the sky, shadows or post effects. These bring the picture close to the scene:
	-- sun and fill are measured at Lighting.Brightness 1 with the Soft lighting style. Check them on each map.
	SkyColor = Color3.fromRGB(110, 175, 225),
	SunLight = 0.48,
	FillLight = 0.075,

	OpenTime = 0.16,
	CloseTime = 0.1,

	-- The two ends differ in lightness and in the crest above the opening, not only in hue.
	EndColor = {
		A = Color3.fromRGB(205, 240, 95),
		B = Color3.fromRGB(150, 70, 235),
	},
	FrameColor = Color3.fromRGB(28, 30, 36),
	FrameWidth = 0.4,
	FrameDepth = 0.15,

	RefusedTime = 0.35,
	RefusedColor = Color3.fromRGB(255, 90, 80),
})
