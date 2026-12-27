--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. First sketch of THE TWIN CITY: a small round world
-- with one city growing up in the cold light of day and another growing down in warm lamplight, like this map.
local Kit = require("../../kit")
local Palette = require("../../palette")

local Y = 126
local BODY = 12
local HOUSES = 96

return function(k: Kit.Kit)
	local c = Palette.hologram
	local cos, sin, rad = math.cos, math.sin, math.rad
	local centre = k.CF.new(0, Y, 0)
	local light = { material = "Neon", clear = 0.12, solid = false, shadow = false }
	local seen = { range = 1200, far = true }

	local body = k.mover("Body", centre, { { "spin", Seconds = 70 } }, seen)
	k.part(body, "body", { BODY * 2, BODY * 2, BODY * 2 }, centre, c.body, {
		material = "SmoothPlastic",
		shape = "Ball",
		clear = 0.25,
		solid = false,
		shadow = false,
	})
	local halves = {
		k.mover("Upper city", centre, { { "spin", Seconds = 70 } }, seen),
		k.mover("Under city", centre, { { "spin", Seconds = -95 } }, seen),
	}
	for i = 0, HOUSES - 1 do
		-- Even places on a ball.
		local up = 1 - 2 * (i + 0.5) / HOUSES
		if math.abs(up) < 0.12 then
			continue
		end
		local flat, turn = math.sqrt(1 - up * up), i * 2.39996
		local out = k.V.new(flat * cos(turn), up, flat * sin(turn))
		local high = 4 + (i * 7 % 11) * 0.8 + math.abs(up) * 7
		local wide = 1.8 + (i * 5 % 4) * 0.5
		local at = centre.Position + out * (BODY - 0.5 + high / 2)
		local cf = k.CF.lookAt(at, at + out) * k.CF.Angles(rad(90), 0, 0)
		local group = halves[if up > 0 then 1 else 2]
		k.part(group, "house", { wide, high, wide }, cf, if up > 0 then c.upper else c.under, light)
		k.part(
			group,
			"roof",
			{ wide + 0.3, 0.6, wide + 0.3 },
			cf * k.CF.new(0, -high / 2, 0),
			if up > 0 then c.upperEdge else c.underEdge,
			light
		)
	end

	-- Two ring roads with traffic, tilted against each other.
	for ring, r in { { 34, 9, 40, c.upperEdge }, { 43, -16, -64, c.underEdge } } do
		local radius, tilt, seconds, colour = r[1], r[2], r[3], r[4]
		local frame = centre * k.CF.Angles(rad(tilt), 0, rad(tilt / 2))
		local road = k.mover(`Road {ring}`, frame, { { "spin", Seconds = seconds * 5 } }, seen)
		for i = 0, 47 do
			if i % 12 < 10 then
				local cf = frame * k.CF.Angles(0, rad(i * 7.5), 0) * k.CF.new(radius, 0, 0)
				k.part(road, "road", { 0.5, 0.5, radius * 0.128 }, cf, colour, light)
			end
		end
		local cars = k.mover(`Cars {ring}`, frame, { { "spin", Seconds = seconds } }, seen)
		for i = 0, 8 do
			local cf = frame * k.CF.Angles(0, rad(i * 40 + i * i * 3), 0) * k.CF.new(radius, 1.2, 0)
			k.part(cars, "car", { 1.4, 1.2, 3.4 }, cf, c.traffic, light)
		end
	end

	-- A scan line travels through the whole picture.
	local low = centre * k.CF.new(0, -29, 0)
	local scan = k.mover("Scan", low, { { "lift", Studs = 58, Seconds = 7, Wait = 1.5 } }, seen)
	for i = 0, 35 do
		local cf = low * k.CF.Angles(0, rad(i * 10), 0) * k.CF.new(30, 0, 0)
		k.part(scan, "scan", { 0.35, 0.35, 5.4 }, cf, c.upperEdge, light)
	end

	-- Only in some states: circles of latitude like a map, and a tall signal.
	local atlas = k.mover(
		"Atlas",
		centre,
		{ { "spin", Seconds = 90 }, { "stage", Cycle = "hologram", Show = "2" } },
		seen
	)
	for _, tilt in { 0, 60, 120 } do
		for i = 0, 23 do
			local cf = centre
				* k.CF.Angles(0, rad(tilt), 0)
				* k.CF.Angles(rad(90), 0, 0)
				* k.CF.Angles(0, rad(i * 15), 0)
				* k.CF.new(30, 0, 0)
			k.part(atlas, "meridian", { 0.4, 0.4, 7.9 }, cf, c.upper, light)
		end
	end
	k.part(
		k.mover("Beam", k.CF.new(0, 80, 0), { { "pulse", Seconds = 6, Dim = 0.6 } }, seen),
		"beam",
		{ 38, 9, 9 },
		k.CF.new(0, 80.6, 0) * k.CF.Angles(0, 0, rad(90)),
		c.upperEdge,
		{ material = "Neon", clear = 0.93, solid = false, shadow = false }
	)
end
