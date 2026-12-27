--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Neon signs of the old street.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local abs = math.abs
	local signs, WAY = Layout.signs, Layout.WAY
	local GLOW, DECOR = Palette.GLOW, Palette.DECOR
	local part, light, CF = k.part, k.light, k.CF
	for i, s in signs do
		local n = WAY[s.face]
		local function piece(along, y, d0, d1, w, h, rgb, o)
			local size = if n[1] ~= 0 then { d1 - d0, h, w } else { w, h, d1 - d0 }
			local d = (d0 + d1) / 2
			return part(
				"Signs",
				"sign",
				size,
				CF.new(s.at[1] + n[1] * d + abs(n[2]) * along, y, s.at[2] + n[2] * d + abs(n[1]) * along),
				rgb,
				o
			)
		end
		light(
			piece(0, 16.5, 0, 0.8, 13, 8, { 26, 26, 32 }, DECOR),
			{ math.min(255, s.rgb[1] * 1.4), math.min(255, s.rgb[2] * 1.4), math.min(255, s.rgb[3] * 1.4) },
			32,
			2.4
		)
		piece(-3, 18.6, 0.8, 1.1, 5, 0.8, s.rgb, GLOW)
		piece(2 - i % 3, 16.4, 0.8, 1.1, 8, 0.8, s.rgb, GLOW)
		piece(-4.5, 14.4, 0.8, 1.1, 2, 0.8, s.rgb, GLOW)
		piece(4.8, 17.5, 0.8, 1.1, 0.8, 4, s.rgb, GLOW)
	end
end
