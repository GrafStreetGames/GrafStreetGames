--!strict
-- Light of the hologram, the column and the lines of the centre. Played by src/client/CityHologram.
-- The states and their lengths are the cycle "hologram" of CityMotion.

local CityHologram = {}

CityHologram.tag = "CityHologram"
CityHologram.cycle = "hologram" -- 1 city, 2 atlas, 3 night, 4 signal

-- How bright each role is in the four states: 1 is the baked colour, below it darker, above it whiter.
CityHologram.roles = {
	upper = { 1, 0.75, 0.62, 1.1 },
	upperEdge = { 1, 0.9, 0.85, 1.2 },
	tower = { 1, 1, 0.7, 1.25 },
	under = { 1, 0.6, 1.18, 0.9 },
	underEdge = { 1, 0.75, 1.3, 1 },
	street = { 1, 0.6, 1.25, 1.3 },
	lamp = { 1, 0.8, 1.45, 1 },
	beacon = { 1, 1, 1.2, 1.5 },
	rim = { 1, 1, 0.5, 1.2 },
	rimUnder = { 1, 0.8, 1.2, 1 },
	-- The column, the roof and the floor below share the clock of the hologram.
	band = { 0.55, 0.55, 0.5, 0.8 },
	iris = { 1, 1, 0.8, 1.45 },
	line = { 0.8, 0.8, 0.8, 1 },
} :: { [string]: { number } }

-- A wave of light: `laps` a second round the `At` places of a role, `width` in the same measure, `gain` added.
CityHologram.waves = {
	upper = { laps = 0.125, width = 0.14, gain = 0.3 },
	upperEdge = { laps = 0.125, width = 0.14, gain = 0.25 },
	under = { laps = -0.09, width = 0.16, gain = 0.25 },
	underEdge = { laps = -0.09, width = 0.16, gain = 0.3 },
	street = { laps = 0.3, width = 0.12, gain = 0.6 },
	lamp = { laps = 0.45, width = 0.18, gain = 0.5 },
	band = { laps = 0.4, width = 0.2, gain = 0.9 },
	line = { laps = 0.16, width = 0.2, gain = 0.5 },
	rim = { laps = 0.2, width = 0.1, gain = 0.5 },
	rimUnder = { laps = 0.2, width = 0.1, gain = 0.4 },
} :: { [string]: { laps: number, width: number, gain: number } }

CityHologram.fade = 1.6 -- seconds from one state into the next
CityHologram.rate = 20 -- updates a second
CityHologram.farRate = 5 -- farther than `near` studs from the camera
CityHologram.near = 260
CityHologram.partsPerUpdate = 260 -- most colours written in one update; the rest follow in the next
CityHologram.step = 0.03 -- smaller changes of brightness are not written

return CityHologram
