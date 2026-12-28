--!strict
-- Grip-local draw over the normal raised guard. Slide off the left hip,
-- turn edge down, then check the lift with the rear hand at the catch.
local still = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 1, 0, 0, 0, 0, 0, 0 },
}
return {
	draw = {
		{ 0, -0.41, -1.34, 0.21, -109, 22, -34 },
		{ 0.165, -0.51, -0.92, 0.135, -73, 32, -40 },
		{ 0.337, -0.32, -0.29, -0.026, -25, 24, -28 },
		{ 0.47, -0.10, -0.008, -0.13, 1.1, 9, -15 },
		{ 0.55, -0.018, 0.022, -0.143, 5.5, 2, -5 },
		{ 0.66, 0.017, -0.016, -0.036, 1.8, -1.5, 2 },
		{ 0.78, 0.004, -0.008, 0.016, -0.55, -0.4, 0.9 },
		{ 0.90, -0.002, 0.002, 0.004, 0.12, 0.1, -0.3 },
		{ 1, 0, 0, 0, 0, 0, 0 },
	},
	-- Melee has no feed mechanism. Keep the common viewmodel track interface.
	reload = still,
	magazine = still,
}
