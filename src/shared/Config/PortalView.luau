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

	OpenTime = 0.2,
	CloseTime = 0.12,
	Overshoot = 0.12, -- how far past full size a portal springs open

	-- Both ends are violet. They differ in lightness, in which way the energy flows round the rim, and in the rim itself:
	-- end A is one whole ring, end B gathers into surges with thin gaps between them.
	EndA = {
		Deep = Color3.fromRGB(96, 40, 200),
		Body = Color3.fromRGB(176, 108, 255),
		Hot = Color3.fromRGB(246, 232, 255),
		Flow = 1,
		Surges = 0,
	},
	EndB = {
		Deep = Color3.fromRGB(52, 10, 170),
		Body = Color3.fromRGB(104, 34, 240),
		Hot = Color3.fromRGB(196, 150, 255),
		Flow = -1,
		Surges = 3,
	},
	-- Off shows the plain look used when the experience does not allow EditableMesh.
	MovingEnergy = true,
	LightRange = 24,
	LightBrightness = 3,

	RefusedTime = 0.35,
	RefusedColor = Color3.fromRGB(255, 90, 80),
	RefusedOutline = Color3.fromRGB(20, 22, 28),
})
