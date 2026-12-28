--!strict
-- Which map this place runs: the attribute "Map" on Workspace, set by the project file. Without it, today's city.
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
local off: { HoloFish: boolean?, Sky: boolean?, Drones: boolean? } = if sweep
	then { HoloFish = true, Sky = true, Drones = true }
	else {}

return table.freeze({ Bounds = bounds, Match = match, Off = off })
