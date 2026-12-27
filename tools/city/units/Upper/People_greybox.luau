--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. People who stand still.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, RING, TERRACE, wells, hit, upperFree, radius =
		Layout.UP, Layout.RING, Layout.TERRACE, Layout.wells, Layout.hit, Layout.upperFree, Layout.radius
	local part, person, CF = k.part, k.person, k.CF
	local rng, people = 7, 0
	local function random()
		rng = (rng * 16807) % 2147483647
		return rng / 2147483647
	end
	local COATS = {
		{ 236, 226, 206 },
		{ 150, 184, 206 },
		{ 226, 178, 150 },
		{ 176, 200, 160 },
		{ 232, 206, 120 },
		{ 200, 204, 212 },
	}
	local SKIN = { { 236, 196, 160 }, { 190, 138, 104 }, { 120, 84, 62 } }
	local function person(x, y, z)
		people += 1
		local cf = CF.new(x, y, z) * CF.Angles(0, random() * 6.28, 0)
		local coat = COATS[people % #COATS + 1]
		local function b(w, h, d, py, rgb)
			part(
				"People",
				"person_greybox",
				{ w, h, d },
				cf * CF.new(0, py, 0),
				rgb,
				{ material = "SmoothPlastic", solid = false }
			)
		end
		b(1.2, 2, 0.8, 1, { 92, 98, 112 })
		b(1.6, 1.8, 0.9, 2.9, coat)
		b(1, 1, 1, 4.3, SKIN[people % 3 + 1])
		b(1.1, 0.35, 1.1, 4.95, { 64, 48, 40 })
	end
	local tries = 0
	while people < 90 and tries < 4000 do
		tries += 1
		local x, z = (random() - 0.5) * 860, (random() - 0.5) * 720
		local d = radius(x, z)
		if d > 90 and d < 110 or d > 160 and upperFree(x, z, 5) and not hit(wells, x, z, 5) then
			person(x, UP, z)
			if random() > 0.5 then
				person(x + 1.8, UP, z + 1.2)
			end
		end
	end
	for i = 0, 11 do
		local a = rad(i * 30 + 9)
		person(56 * cos(a), RING, 56 * sin(a))
		person(126 * cos(rad(i * 90 + 6)), TERRACE, 126 * sin(rad(i * 90 + 6 + i // 4 * 3)))
	end
end
