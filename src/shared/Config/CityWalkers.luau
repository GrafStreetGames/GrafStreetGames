--!strict
-- The people of the upper city: how they step, idle and run from shots. Built by tools/city/units/Motion (Crowd and
-- Person), played by src/client/CityMotion/Walkers.

local CityWalkers = {}

CityWalkers.tag = "CityWalker"

CityWalkers.range = 300 -- studs from the camera beyond which they stand still
CityWalkers.near = 140 -- closer: every frame; farther: every third
CityWalkers.partsPerFrame = 900
CityWalkers.stride = 2.4 -- studs walked for one step of each leg

-- Heights of the joints above the feet, and how far to the side, for a person of size 1.
CityWalkers.joints =
	{ hip = 2.35, knee = 1.23, shoulder = 4.0, elbow = 3.13, neck = 4.2, hipSide = 0.34, armSide = 1.01 }
CityWalkers.sit = { thigh = 72, shin = -72, seat = 2.3 } -- degrees, and the height of the hips
CityWalkers.hold = 80 -- degrees of a forearm that carries a cup or an umbrella

-- Walking: degrees each way at the usual pace.
CityWalkers.swing = { thigh = 30, knee = 50, arm = 26, elbow = 24, lean = 5, twist = 5, roll = 3 }
CityWalkers.bob = 0.1
CityWalkers.walkSeconds = 8 -- shortest stretch of walking between two stops at a window
CityWalkers.stopSeconds = 2.6

CityWalkers.fleeSeconds = 6 -- how long one shot keeps people frightened
CityWalkers.fright = 55 -- studs round a shot or an impact within which people run
CityWalkers.runSpeed = 17
CityWalkers.hideSeconds = 8 -- shortest stay inside a shop after the last fright
CityWalkers.duck = 1.3 -- studs those with nowhere to go bend down
CityWalkers.shotsPerSecond = 5 -- the most shots that are listened to

return CityWalkers
