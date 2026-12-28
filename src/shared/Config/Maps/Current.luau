--!strict
-- Which map this place runs: the attribute "Map" on Workspace, set by the project file. default.project.json sets
-- "Sweep", the curved city. Without it (old-city.project.json and the test places), the old city.
local Workspace = game:GetService("Workspace")

export type Bounds = {
	Model: string,
	KillHeight: number,
	Radius: number?,
	HalfWidth: number,
	HalfLength: number,
	WallBottom: number,
	WallTop: number,
}

local sweep = Workspace:GetAttribute("Map") == "Sweep"

local bounds: Bounds = if sweep
	then require(script.Parent.Sweep) :: any
	else require(script.Parent.City) :: any
local match = if sweep then require(script.Parent.SweepMatch) else require(script.Parent.CityMatch)

-- What still flies on the old map's paths, and is switched off on the new one.
local off: { Sky: boolean?, Drones: boolean? } = if sweep then { Sky = true, Drones = true } else {}

-- The blue fish's dive under the plaza goes through the curved city's walkway, so there it keeps to its ring.
return table.freeze({ Bounds = bounds, Match = match, Off = off, FishDive = not sweep })
