--!strict
-- The screen walls round the terraces: stone blocks with seats, grilles and cooling boxes on top and a slatted canopy
-- hung with screens; the radial walls carry timber panels and a warm line. Places and heights come from Layout.gardens.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Tech = require("../../tech")

local UP = Layout.UP

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local CF = k.CF
	local timber = { material = "WoodPlanks", solid = false }
	local lamps = 0
	for index, w in Layout.gardens do
		local wide = w.to - w.from
		local middle, deep = (w.r0 + w.r1) / 2, w.r1 - w.r0
		local function polar(r: number, a: number, y: number)
			local q = rad(a)
			return CF.new(r * cos(q), y, r * sin(q)) * CF.Angles(0, -q, 0)
		end
		if deep > 12 then
			local at = polar(middle, w.angle, UP)
			local function at3(x, y, z)
				return at * CF.new(x, y, z)
			end
			k.part("Loggia", "garden wall", { deep, w.high, 3 }, at3(0, w.high / 2, 0), Lib.STONE)
			k.part("Loggia", "plinth", { deep + 0.6, 1.3, 3.6 }, at3(0, 0.65, 0), Lib.PLINTH, Lib.SOFT)
			k.part("Loggia", "coping", { deep + 1, 0.8, 4 }, at3(0, w.high + 0.4, 0), Lib.EDGE)
			k.part(
				"Loggia",
				"vent rail",
				{ deep - 2, 0.35, 1.8 },
				at3(0, w.high + 0.95, 0),
				Tech.DARK,
				Tech.GRATE
			)
			for _, s in { -1, 1 } do
				k.part(
					"Loggia",
					"cooling box",
					{ 3.2, 1.2, 2.2 },
					at3(s * deep / 4, w.high + 1.7, 0),
					Tech.WORN,
					Tech.METAL
				)
			end
			for _, side in { -1, 1 } do
				for s = -1, 1 do
					k.part(
						"Loggia",
						"timber panel",
						{ deep / 3 - 1.6, w.high - 4, 0.3 },
						at3(s * deep / 3, w.high / 2 + 0.2, side * 1.65),
						Lib.TIMBER,
						timber
					)
				end
				k.part(
					"Glow",
					"wall line",
					{ deep - 2, 0.25, 0.2 },
					at3(0, w.high - 1.1, side * 1.6),
					Lib.WARM_LINE,
					Lib.GLOW
				)
			end
			continue
		end
		local steps = math.max(1, math.floor(wide / 4.6 + 0.5))
		local step = wide / steps
		k.curve("Loggia", "bed", w.r0, w.r1, UP, UP + w.high, w.from, w.to, step, Lib.STONE)
		k.curve(
			"Loggia",
			"bed coping",
			w.r0 - 0.5,
			w.r1 + 0.5,
			UP + w.high - 0.6,
			UP + w.high + 0.3,
			-- Its ends stand a hair past the bed's, so that the two do not share a plane.
			w.from - 0.04,
			w.to + 0.04,
			step,
			Lib.EDGE,
			Lib.SOFT
		)
		k.curve(
			"Loggia",
			"bed seat",
			w.r0 - 1.2,
			w.r0 + 0.2,
			UP + 1.6,
			UP + 2,
			w.from,
			w.to,
			step,
			Lib.TIMBER,
			timber
		)
		k.curve(
			"Loggia",
			"bed seat",
			w.r1 - 0.2,
			w.r1 + 1.2,
			UP + 1.6,
			UP + 2,
			w.from,
			w.to,
			step,
			Lib.TIMBER,
			timber
		)
		k.curve(
			"Loggia",
			"bed grille",
			w.r0 + 0.7,
			w.r1 - 0.7,
			UP + w.high + 0.3,
			UP + w.high + 0.6,
			w.from + 0.4,
			w.to - 0.4,
			(wide - 0.8) / steps,
			Tech.DARK,
			Tech.GRATE
		)
		for i = 0, math.floor(wide / 7) do
			local a = w.from + 1.6 + i * 7
			if a < w.to - 1 then
				k.part(
					"Loggia",
					"cooling box",
					{ 2.6, 1.1 + i % 2 * 0.4, 2.4 },
					polar(middle, a, UP + w.high + 1.15 + i % 2 * 0.2),
					Tech.WORN,
					Tech.METAL
				)
			end
		end
		if wide < 5 then
			continue
		end
		-- Canopy: posts carry a curved beam; slats lie across it, with a screen under some and a solar plate on top.
		k.curve(
			"Loggia",
			"pergola",
			middle - 0.6,
			middle + 0.6,
			UP + 12.6,
			UP + 13.4,
			w.from,
			w.to,
			step,
			Lib.STEEL,
			Lib.METAL
		)
		for i = 0, steps do
			local a = w.from + 0.6 + i * (wide - 1.2) / steps
			k.part(
				"Loggia",
				"pergola post",
				{ 0.8, 12.6 - w.high, 0.8 },
				polar(middle, a, UP + (w.high + 12.6) / 2),
				Lib.STEEL,
				Lib.METAL
			)
			k.part(
				"Loggia",
				"slat",
				{ deep + 1.6, 0.35, 0.8 },
				polar(middle, a, UP + 13.6),
				Lib.TIMBER,
				timber
			)
			if (i + index) % 3 == 0 then
				k.part(
					"Loggia",
					"hung screen",
					{ 0.3, 3.2 + i % 2, 2.6 },
					polar(middle, a, UP + 10.4 - i % 2 / 2),
					Tech.DARK,
					Tech.METAL
				)
				k.part(
					"Glow",
					"screen stripe",
					{ 0.4, 0.5, 1.8 },
					polar(middle, a, UP + 10.8 - i % 2 / 2),
					if i % 2 == 0 then Tech.TEAL else Tech.WARM,
					Lib.GLOW
				)
				k.part(
					"Loggia",
					"solar plate",
					{ 3.4, 0.3, 2.6 },
					polar(middle, a, UP + 14.1),
					{ 44, 66, 108 },
					Tech.METAL
				)
			end
		end
		if wide >= 9 then
			local lamp = k.part(
				"Glow",
				"pergola lamp",
				{ 1.2, 0.3, 1.2 },
				polar(middle, w.from + wide / 2, UP + 12.3),
				Lib.WARM_LINE,
				Lib.GLOW
			)
			if lamps < 8 then
				lamps += 1
				k.light(lamp, { 255, 214, 166 }, 18, 0.6)
			end
		end
	end
end
