--!strict
-- Light of the projector, the column, the roof and the lines of the centre. Played by src/client/CityHologram.
-- The states and their lengths are the cycle "hologram" of CityMotion.

local CityHologram = {}

CityHologram.tag = "CityHologram"
CityHologram.cycle = "hologram" -- 1 city, 2 atlas, 3 night, 4 signal

-- How bright each role is in the four states: 1 is the baked colour, below it darker, above it whiter.
CityHologram.roles = {
	-- The column, the roof and the floor below share the clock of the hologram.
	lamp = { 1, 0.85, 1.45, 1 },
	band = { 0.55, 0.55, 0.5, 0.8 },
	emitter = { 1, 1, 0.8, 1.45 },
	line = { 0.8, 0.8, 0.8, 1 },
} :: { [string]: { number } }

-- A wave of light: `laps` a second round the `At` places of a role, `width` in the same measure, `gain` added.
CityHologram.waves = {
	lamp = { laps = 0.45, width = 0.18, gain = 0.5 },
	band = { laps = 0.22, width = 0.3, gain = 0.3 },
	line = { laps = 0.16, width = 0.2, gain = 0.5 },
} :: { [string]: { laps: number, width: number, gain: number } }

-- The emitter flares while the holographic fish (Config/HoloFish) dives through the projector's light: seconds of its lap.
CityHologram.flare = { period = 80, from = 2, to = 6, gain = 1.4 }

CityHologram.fade = 1.6 -- seconds from one state into the next
CityHologram.rate = 20 -- updates a second
CityHologram.farRate = 5 -- farther than `near` studs from the camera
CityHologram.near = 260
CityHologram.partsPerUpdate = 260 -- most colours written in one update; the rest follow in the next
CityHologram.step = 0.03 -- smaller changes of brightness are not written

return CityHologram
