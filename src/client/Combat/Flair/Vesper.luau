--!strict
-- Phase, local XYZ in studs, then pitch, yaw and roll in degrees.
return {
	-- Carry the barrel low across the frame. The stock catches up as the muzzle rises.
	draw = {
		{ 0, 0.39, -1.48, -0.16, -47, 27, -39 },
		{ 0.21, 0.27, -0.97, -0.19, -34, 23, -32 },
		{ 0.42, 0.08, -0.39, -0.15, -15, 14, -24 },
		{ 0.60, -0.04, -0.08, -0.08, -3, 5, -13 },
		{ 0.76, -0.025, 0.025, -0.035, 2.6, -1.4, -2 },
		{ 0.89, 0.008, -0.012, -0.006, -0.65, -0.4, 0.85 },
		{ 1, 0, 0, 0, 0, 0, 0 },
	},
	-- Roll the optic outboard, then counter the seating impulse. Pull and drive
	-- coincide with the rear stop and forward lock of the empty chamber stroke.
	reload = {
		{ 0, 0, 0, 0, 0, 0, 0 },
		{ 0.14, 0.08, -0.11, -0.09, -8, -4, -11 },
		{ 0.31, 0.025, -0.045, -0.085, -3.5, 4, -7 },
		{ 0.49, 0.065, -0.12, -0.13, -6, 7, -15 },
		{ 0.67, 0.035, -0.07, -0.09, -2, 2, -9 },
		{ 0.742, 0.005, -0.035, -0.13, 1.5, 0, -5 },
		{ 0.795, 0.085, -0.10, 0.015, -5, -3, -14 },
		{ 0.862, 0.045, -0.035, -0.105, 2, 1.5, -3 },
		{ 1, 0, 0, 0, 0, 0, 0 },
	},
	-- Turn the box in the palm below the well and square it before insertion.
	magazine = {
		{ 0, 0, 0, 0, 0, 0, 0 },
		{ 0.333, 0, 0, 0, 0, 0, 0 },
		{ 0.412, -0.07, -0.04, -0.045, -8, 13, -9 },
		{ 0.482, -0.095, -0.025, -0.09, -11, 26, -16 },
		{ 0.557, -0.025, -0.055, -0.04, 6, 8, 7 },
		{ 0.625, 0, 0, 0, 0, 0, 0 },
		{ 1, 0, 0, 0, 0, 0, 0 },
	},
}
