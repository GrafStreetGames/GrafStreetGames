--!strict
-- The flying shuttles: where they go and when. Plain data, so that the bake and the Lune sweep read it too.
-- Server and client compute the same place from the same clock (src/shared/ShuttleTimetable).

local Shuttles = {}

Shuttles.tag = "Shuttle" -- on each shuttle model, with the attribute "Shuttle" = its name

export type Route = {
	kind: "loop" | "line",
	y: number, -- underside of the hull
	radius: number?, -- loop: round the middle of the map
	z: number?, -- line: flies along x
	stops: { number }, -- loop: degrees, in order; line: x, out and back again
	cruise: number, -- studs a second
	accel: number,
	dwell: number, -- seconds at every stop, to board
}

Shuttles.routes = {
	-- Over the open gap round the centre. From the promenade a jetpack reaches the deck.
	loop = {
		kind = "loop",
		y = 58,
		radius = 70,
		stops = { 0, 90, 180, 270 },
		cruise = 26,
		accel = 9,
		dwell = 5,
	},
	-- The long way across the map, stopping at both elevated walkways and over the middle.
	cross = {
		kind = "line",
		y = 74,
		z = -30,
		stops = { -200, 0, 200, 300, 200, 0, -200, -300 },
		cruise = 40,
		accel = 12,
		dwell = 5,
	},
} :: { [string]: Route }

-- `mirror`: the same timetable turned half round the middle, so that both teams get the same.
Shuttles.fleet = {
	["loop east"] = { route = "loop", mirror = false },
	["loop west"] = { route = "loop", mirror = true },
	["cross north"] = { route = "cross", mirror = false },
	["cross south"] = { route = "cross", mirror = true },
} :: { [string]: { route: string, mirror: boolean } }

return Shuttles
