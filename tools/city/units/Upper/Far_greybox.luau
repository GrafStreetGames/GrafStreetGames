--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Far city around the map.
local Kit = require("../../kit")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box = k.box
	box(
		"Beyond",
		"lower city",
		-900,
		-128,
		-900,
		900,
		-124,
		900,
		{ 70, 78, 90 },
		{ material = "SmoothPlastic", shadow = false }
	)

	for i = 0, 35 do
		local a = rad(i * 10 + (i % 3) * 2)
		local d = 640 + (i % 4) * 60
		local w, h = 46 + (i * 17) % 50, 110 + (i * 53) % 230
		local x, z = d * cos(a), d * 1.05 * sin(a)
		local rgb = ({ { 176, 180, 182 }, { 120, 134, 146 }, { 186, 166, 142 }, { 84, 90, 102 } })[i % 4 + 1]
		box(
			"Beyond",
			"far tower",
			x - w / 2,
			-124,
			z - w / 2,
			x + w / 2,
			h,
			z + w / 2,
			rgb,
			{ solid = false, shadow = false }
		)
		for y = 40, h - 20, 40 do
			box(
				"Beyond",
				"far band",
				x - w / 2 - 0.5,
				y,
				z - w / 2 - 0.5,
				x + w / 2 + 0.5,
				y + 14,
				z + w / 2 + 0.5,
				{ 72, 92, 106 },
				{ material = "Glass", solid = false, shadow = false }
			)
		end
	end
end
