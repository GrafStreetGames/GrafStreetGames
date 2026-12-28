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
	LitWidth = 5, -- neon parts count as this much wider: the strokes of sign letters are small and stand out
	MaxCopies = 3000, -- parts per view, the most noticeable first
	SpareCopies = 300, -- of those, kept free for things that appear later, such as rubble
	ReadyCopies = 700, -- a view is shown once it has this many, and the rest follow
	ReadyChecks = 2500, -- or once this many of the most noticeable parts were looked at, seen or not
	LookAgainTime = 3, -- seconds between two full looks at a view that has lost parts, as when a wall breaks
	LooksPerFrame = 6, -- of the parts looked at again, how many get the slower test for what hides them
	CopyTime = 0.12, -- share of each frame spent copying: 2 ms at 60 a second
	CopyTimeWaiting = 0.3, -- the same while a view can't be shown yet
	FullDistance = 6, -- closer than this a view shows all its copies; twice as far away, half of them
	FittedPerFrame = 600, -- copies per view and frame that are put in or taken out as the player comes closer or leaves
	CheckedPerFrame = 150, -- parts looked at again per frame, to catch what has moved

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
