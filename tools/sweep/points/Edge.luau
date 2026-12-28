--!strict
-- The round edge of the map as something one sees: a low dark wall just outside where MapRules stops players, with a
-- thin line that shows where it runs.
local Facade = require("./Facade")
local Frame = require("../frame")
local Layout = require("../layout")

return function(k: any)
	local radius = Layout.edge + 1.5
	for i = 0, 71 do
		local frame = Frame.at(nil, (i + 0.5) * 5)
		local wide = Frame.chord(radius + 2, 5) / 2
		local put = Facade.put(k, frame, "edge")
		put("edge wall", -wide, 25, radius, wide, 33, radius + 2, Facade.TONES.coal.wall)
		put("edge coping", -wide, 33, radius - 0.3, wide, 33.8, radius + 2.3, Facade.TONES.coal.trim)
		if i % 2 == 0 then
			put(
				"light",
				-wide * 0.5,
				32.2,
				radius - 0.15,
				wide * 0.5,
				32.45,
				radius,
				Facade.WARM,
				{ material = "Neon", solid = false, shadow = false }
			)
		end
	end
end
