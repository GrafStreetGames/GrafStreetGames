--!strict
-- Tuning numbers for how portals look. Cosmetic only: nothing here affects gameplay.
return table.freeze({
	-- Portals shown see-through at once. Each one keeps its own copy of what it shows, so this costs memory and frame time.
	MaxLiveViews = 4,
	-- Further away than this a portal shows its opaque surface.
	MaxLiveDistance = 150,
	-- A portal that is already live counts as this much closer, so two similar ones don't swap back and forth.
	LiveBias = 0.8,
	-- Pixels across each view. It covers only the visible part of the opening, so it stays sharp up close.
	Resolution = 1024,
	-- Each view copies the part of the map its exit looks out on.
	Detail = 60, -- things further away than this many times their own width are left out
	LitWidth = 2.5, -- neon parts count as this much wider
	MaxCopies = 3000, -- parts per view, the most noticeable first
	SpareCopies = 300, -- of those, kept free for things that appear later, such as rubble
	ReadyCopies = 700, -- a view is shown once it has this many, and the rest follow
	CopyTime = 0.002, -- seconds of copying per frame
	CopyTimeWaiting = 0.005, -- the same while a view can't be shown yet
	CheckedPerFrame = 150, -- parts looked at again per frame, to catch what has moved

	-- A view whose exit is under a flying shuttle.
	MaxRidingViews = 1,
	RidingCopies = 1200,
	RidingStep = 12, -- studs the exit flies before what to copy is chosen again
	RidingPause = 0.4, -- and the least seconds between two such choices

	-- ViewportFrames can't draw the sky, shadows or post effects. These bring the picture close to the scene:
	-- sun and fill are measured at Lighting.Brightness 1 with the Soft lighting style. Check them on each map.
	SkyColor = Color3.fromRGB(110, 175, 225),
	SunLight = 0.48,
	FillLight = 0.075,
	LampLight = 1.6, -- how much of a lamp's Brightness reaches what it lights
	LampDistance = 150, -- from the exit
	MaxLamps = 24,

	OpenTime = 0.2,
	CloseTime = 0.12,
	CoverTime = 0.12, -- for the disc to clear once the view is ready
	Overshoot = 0.12, -- how far past full size a portal springs open

	-- Both ends are violet. They differ in lightness, in which way the energy flows round the rim, and in the rim itself:
	-- end A is one whole ring, end B gathers into surges with thin gaps between them.
	EndA = {
		Deep = Color3.fromRGB(104, 34, 190),
		Body = Color3.fromRGB(182, 96, 255),
		Hot = Color3.fromRGB(246, 232, 255),
		Flow = 1,
		Surges = 0,
		Twists = 9, -- how often its bright strands wind round the rim
	},
	EndB = {
		Deep = Color3.fromRGB(72, 12, 140),
		Body = Color3.fromRGB(140, 42, 240),
		Hot = Color3.fromRGB(240, 205, 255),
		Flow = -1,
		Surges = 3,
		Twists = 6,
	},
	-- Off shows the plain look used when the experience does not allow EditableMesh.
	MovingEnergy = true,
	LightRange = 18,
	LightBrightness = 1.8,

	RefusedTime = 0.35,
	RefusedColor = Color3.fromRGB(255, 90, 80),
	RefusedOutline = Color3.fromRGB(20, 22, 28),
	-- The line under the cross, by Placement.Reason: too far, not a gate, taken, no room.
	RefusedText = table.freeze({
		"Too far away",
		"Portals only open on gates",
		"Another portal is in the way",
		"Not enough room",
	}),
	RefusedTextColor = Color3.fromRGB(255, 255, 255),
	RefusedTextTime = 1.2,
	RefusedTextOffset = 70, -- pixels below the screen's centre, clear of the hit result
})
