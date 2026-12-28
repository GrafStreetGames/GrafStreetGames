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
	Detail = 200, -- things further away than this many times their own width are left out
	LitWidth = 5, -- neon parts count as this much wider: the strokes of sign letters are small and stand out
	MaxCopies = 8000, -- parts per view, the most noticeable first
	SpareCopies = 300, -- of those, kept free for things that appear later, such as rubble
	ReadyCopies = 700, -- a view is shown once it has this many, and the rest follow
	ReadyChecks = 2500, -- or once this many of the most noticeable parts were looked at, seen or not
	LookAgainTime = 3, -- seconds between two full looks at a view that has lost parts, as when a wall breaks
	LooksPerFrame = 6, -- of the parts looked at again, how many get the slower test for what hides them
	CopyTime = 0.12, -- share of each frame spent copying: 2 ms at 60 a second
	CopyTimeWaiting = 0.3, -- the same while a view can't be shown yet
	SmallestPixels = 1.5, -- things that look smaller than this on the screen are left out
	EyeMargin = 4, -- studs the player can move before what shows through the opening must be worked out again
	FittedPerFrame = 1500, -- copies per view and frame that are looked at for that
	-- What SurfaceGuis show is copied as pictures.
	PaintDetail = 0.5, -- of the SurfaceGui's own pixels, how many a picture has at the most
	PaintPixels = 700, -- and how many for a stud, one stud from the exit; half as many twice as far away
	LargeLooks = 24, -- extra looks for whether something is hidden, shared out by how large it looks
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

	-- A portal opens where the shot lands: the shot flies first, then the liquid parts to the oval.
	ShotTime = 0.1,
	ShotWidth = 0.14,
	OpenTime = 0.35,
	CloseTime = 0.35,
	CoverTime = 0.12, -- for the disc to clear once the view is ready
	Overshoot = 0.08, -- how far past full size a portal springs open
	CalmSpeed = 0.3, -- how fast the liquid flows with reduced motion on

	-- Slot A has a blue outline, slot B an orange one, more azure and more amber than the team colours, and a portal
	-- is never tinted by team. They also flow opposite ways.
	EndA = {
		Deep = Color3.fromRGB(0, 72, 204),
		Body = Color3.fromRGB(0, 170, 255),
		Hot = Color3.fromRGB(214, 244, 255),
		Flow = 1,
	},
	EndB = {
		Deep = Color3.fromRGB(190, 66, 0),
		Body = Color3.fromRGB(255, 148, 0),
		Hot = Color3.fromRGB(255, 236, 188),
		Flow = -1,
	},
	-- Off shows the plain look used when the experience does not allow EditableMesh.
	MovingEnergy = true,
	LightRange = 18,
	LightBrightness = 1.8,

	-- Out of a pair with an end under a shuttle the look is set, not turned: it gets there in this time. At once with
	-- reduced motion on.
	LookEaseTime = 0.15,

	RefusedTime = 0.35,
	RefusedColor = Color3.fromRGB(255, 90, 80),
	RefusedOutline = Color3.fromRGB(20, 22, 28),
	-- The line under the cross, by Placement.Reason: too far, not a gate, taken, no room.
	RefusedText = table.freeze({
		"Too far away",
		"Portals only go on pink surfaces",
		"Another portal is in the way",
		"Not enough room",
	}),
	RefusedTextColor = Color3.fromRGB(255, 255, 255),
	RefusedTextTime = 1.2,
	RefusedTextOffset = 70, -- pixels below the screen's centre, clear of the hit result
})
