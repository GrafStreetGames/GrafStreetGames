--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Garden walls round the terraces: curved planted
-- beds under a pergola, and short radial walls. Their places come from Layout.gardens and are binding.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UP, EDGE, STONE2, GREEN = Layout.UP, Palette.EDGE, Palette.STONE2, Palette.GREEN
	for _, w in Layout.gardens do
		local wide = w.to - w.from
		local middle, deep = (w.r0 + w.r1) / 2, w.r1 - w.r0
		if deep > 12 then
			-- A radial wall with a coping.
			local at = k.CF.new(middle * cos(rad(w.angle)), UP, middle * sin(rad(w.angle)))
				* k.CF.Angles(0, -rad(w.angle), 0)
			k.part("Loggia", "garden wall", { deep, w.high, 3 }, at * k.CF.new(0, w.high / 2, 0), EDGE)
			k.part("Loggia", "coping", { deep + 1, 0.8, 4 }, at * k.CF.new(0, w.high + 0.4, 0), STONE2)
			continue
		end
		local steps = math.max(1, math.floor(wide / 3.5 + 0.5))
		local step = wide / steps
		k.curve("Loggia", "bed", w.r0, w.r1, UP, UP + w.high, w.from, w.to, step, EDGE)
		k.curve(
			"Green",
			"bed hedge",
			w.r0 + 0.9,
			w.r1 - 0.9,
			UP + w.high,
			UP + w.high + 1.4,
			w.from + 0.4,
			w.to - 0.4,
			(wide - 0.8) / steps,
			GREEN,
			{ material = "Grass", solid = false }
		)
		if wide < 5 then
			continue
		end
		-- Pergola: posts in the bed carry a curved beam.
		k.curve(
			"Loggia",
			"pergola",
			middle - 0.6,
			middle + 0.6,
			UP + 13,
			UP + 14,
			w.from,
			w.to,
			step,
			STONE2,
			{ solid = false }
		)
		for i = 0, steps do
			local a = rad(w.from + 0.6 + i * (wide - 1.2) / steps)
			k.part(
				"Loggia",
				"pergola post",
				{ 0.8, 13.2 - w.high, 0.8 },
				k.CF.new(middle * cos(a), UP + (w.high + 13.2) / 2, middle * sin(a)) * k.CF.Angles(0, -a, 0),
				STONE2,
				{ solid = false }
			)
		end
	end
end
