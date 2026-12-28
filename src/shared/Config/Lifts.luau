--!strict
-- The tower lifts. The bake (tools/city/units/Lifts) and the game (src/simulation/Lifts) both read this.
local Lifts = {}

Lifts.tag = "Lift" -- on each lift's model, with the attributes "Lift" = tower name and "Sign" = its side
Lifts.group = "LiftGlass" -- stops bodies, not shots
Lifts.shots = "Shots" -- the collision group of shot rays

Lifts.speed, Lifts.accel = 60, 30
Lifts.doorTime = 0.6
Lifts.lead = 0.7 -- a departure is announced this long before the car moves, so that clients know in time
Lifts.dwell = 3
Lifts.passDwell = 1.5 -- at the gallery on the way up
Lifts.hurry, Lifts.passHurry = 1, 0.6 -- the same two while someone waits elsewhere
Lifts.park = 8 -- empty this long: back to the street
Lifts.holdCap = 4 -- the longest a body in the doorway holds a car back
Lifts.patience = 20 -- a call older than this goes first
Lifts.easeSpeed = 12 -- how fast a body is moved out of a closing door

Lifts.key, Lifts.pad, Lifts.reach = Enum and Enum.KeyCode.T, Enum and Enum.KeyCode.DPadRight, 8
Lifts.downKey, Lifts.downPad = Enum and Enum.KeyCode.Y, Enum and Enum.KeyCode.ButtonR3

Lifts.half = 5 -- half the car, outside
Lifts.hole = 5.5 -- half the shaft
Lifts.height = 9 -- clear inside the car and of every door
Lifts.doorHalf = 4

Lifts.street = 2 -- the stop the car parks at, in the towers
Lifts.names = { "Under", "Street", "Gallery", "Roof" }
-- Which sides of the shaft open at each stop: "o" away from the tower's centre, "i" towards it.
Lifts.doors = { { "o" }, { "o", "i" }, { "i" }, { "i" } }

-- `side` is where the shaft lies from the tower's centre along x, `at` how far its middle is.
Lifts.towers = {
	ORVANE = { side = 1, at = 26, roof = 356.4, gallery = 342 },
	KALLUM = { side = -1, at = 26, roof = 334.4, gallery = 320 },
	TESSUM = { side = -1, at = 36, roof = 340.4, gallery = 326 },
	BRISK = { side = 1, at = 36, roof = 300.4, gallery = 286 },
}

-- The heights of a lift's stops, their names and the stop it parks at. A lift placed by tools/sweep/parts/Lift carries
-- them on its model; the four towers are listed here.
function Lifts.read(model: Instance): ({ number }, { string }, number)
	local heights = model:GetAttribute("Stops")
	if type(heights) ~= "string" then
		return Lifts.stops(model:GetAttribute("Lift") :: string), Lifts.names, Lifts.street
	end
	local stops = {}
	for _, y in string.split(heights, ",") do
		table.insert(stops, tonumber(y) :: number)
	end
	return stops,
		string.split(model:GetAttribute("Names") :: string, ","),
		model:GetAttribute("Home") :: number
end

function Lifts.stops(name: string): { number }
	local t = (Lifts.towers :: any)[name]
	return { 1, 28, t.gallery, t.roof }
end

return Lifts
