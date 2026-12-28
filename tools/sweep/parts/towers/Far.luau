--!strict
-- Far towers outside the map: the four shapes at half again the size, two colours, windows as level bands.
local r = require("@lune/roblox")

local Frame = require("../../frame")
local Skin = require("./Skin")

local CF, Angles = r.CFrame.new, r.CFrame.Angles

-- { x0, x1, share of the height from, to, how far out } in units of the tower's width.
local SHAPES = {
	{ { -0.3, 0.3, 0, 0.75, 0 }, { -0.5, 0.5, 0.75, 1, 4 }, { -0.5, 0.5, 0.2, 0.4, 6 } }, -- hanger
	{ { -0.5, -0.08, 0, 1, 2 }, { -0.08, 0.08, 0, 0.7, -8 }, { 0.08, 0.5, 0, 0.73, 0 } }, -- split
	{ { -0.5, -0.1, 0, 1, 3 }, { -0.1, 0.2, 0, 0.7, 0 }, { 0.2, 0.5, 0, 0.45, 0 } }, -- shoulder
	{
		{ -0.5, 0.5, 0, 0.3, 0 },
		{ -0.5, 0.2, 0.33, 0.55, 6 },
		{ -0.3, 0.5, 0.58, 0.8, 0 },
		{ -0.5, 0.2, 0.83, 1, 5 },
	},
}

return function(k: any, count: { n: number })
	for i = 1, 16 do
		local degrees = (i - 0.5) * 22.5
		local radius = 1150 + (i % 3) * 90
		local x, z = radius * math.cos(math.rad(degrees)), radius * math.sin(math.rad(degrees))
		local top = 260 + (i * 137) % 361
		if x < 0 and math.abs(z) < 260 then
			top = math.min(top, 28 + (-x - 90) / 2.8)
		end
		local frame = CF(x, 0, z) * Angles(0, math.atan2(-x, -z) + math.pi, 0)
		local put = Frame.put(k, frame, "far")
		local function box(name, x0, y0, z0, x1, y1, z1, colour, more)
			count.n += 1
			local rgb, options = Skin.paint(colour, more)
			options.far, options.shadow = true, false
			put(name, x0, y0, z0, x1, y1, z1, rgb, options)
		end
		local wide, deep = 96 + (i % 4) * 12, 60
		-- One shaft from the ground up, so that no box floats in the haze.
		box("far core", -wide * 0.18, 0, 4, wide * 0.18, top * 0.8, deep - 4, "coal")
		for _, s in SHAPES[(i - 1) % 4 + 1] do
			local y0, y1 = s[3] * top, s[4] * top
			box(
				"far tower",
				s[1] * wide,
				y0,
				-s[5],
				s[2] * wide,
				y1,
				deep,
				if i % 2 == 0 then "deep" else "glass"
			)
			for y = math.max(y0, 80) + 12, y1 - 6, 34 do
				box("far band", s[1] * wide + 3, y, -s[5] - 0.5, s[2] * wide - 3, y + 5, -s[5], "coal")
			end
		end
	end
end
