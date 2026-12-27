--!strict
-- The people of the upper city: how they step, idle and scatter. Played by src/client/CityMotion/Walkers.

local CityWalkers = {}

CityWalkers.tag = "CityWalker"

CityWalkers.range = 300 -- studs from the camera beyond which they stand still
CityWalkers.near = 140 -- closer: every frame; farther: every third
CityWalkers.partsPerFrame = 400
CityWalkers.stride = 3.2 -- studs walked for one step of each leg
CityWalkers.swing = 0.5 -- studs a foot goes ahead and behind
CityWalkers.lift = 0.3 -- studs a foot leaves the ground
CityWalkers.flee = 4.5 -- times the walking pace when shots fall
CityWalkers.fleeSeconds = 5
CityWalkers.fright = 55 -- studs round a shot within which people scatter
CityWalkers.duck = 1.3 -- studs those who stand bend down

return CityWalkers
