--!strict
-- Bases: two storeys with two doors on each level. A lobby wall hides the spawn room.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local UP, UNDER = Layout.UP, Layout.UNDER
	local STONE, STONE2, EDGE, WARM, GLOW =
		Palette.STONE, Palette.STONE2, Palette.EDGE, Palette.WARM, Palette.GLOW
	local box, light = k.box, k.light
	for _, s in { -1, 1 } do
		local team = if s < 0 then { 60, 140, 220 } else { 230, 110, 60 }
		local function b(name, x0, y0, z0, x1, y1, z1, rgb, o)
			return box(
				"Bases",
				name,
				x0,
				y0,
				math.min(s * z0, s * z1),
				x1,
				y1,
				math.max(s * z0, s * z1),
				rgb,
				o
			)
		end
		for _, l in { { 0, UNDER, { 74, 72, 78 } }, { UP, 50, STONE } } do
			b("front", -44, l[1], 372, 44, l[2], 375, l[3])
			for _, q in { -1, 1 } do
				b("front", math.min(q * 64, q * 70), l[1], 372, math.max(q * 64, q * 70), l[2], 375, l[3])
				b(
					"door head",
					math.min(q * 44, q * 64),
					l[1] + 14,
					372,
					math.max(q * 44, q * 64),
					l[2],
					375,
					team
				)
				b("side", math.min(q * 67, q * 70), l[1], 375, math.max(q * 67, q * 70), l[2], 398, l[3])
			end
			b("lobby wall", -52, l[1], 404, 52, l[2], 407, l[3])
			-- A deep jamb on the plaza side of each door, so that the gate in front cannot see into the base.
			for _, q in { -1, 1 } do
				b("door jamb", math.min(q * 41, q * 44), l[1], 360, math.max(q * 41, q * 44), l[2], 372, l[3])
			end
		end
		b("roof", -70, 50, 372, 70, 53, 480, EDGE)
		b("team band", -70.4, 54, 371.6, 70.4, 57, 390, team, { material = "SmoothPlastic" })
		b("back", -70, -9, 474, 70, 50, 480, STONE2)
		-- 15 places for 15 players, all facing out to the plaza.
		for _, z in { 431, 445, 459 } do
			for _, x in { -32, -16, 0, 16, 32 } do
				local p = b(
					if s < 0 then "North spawn" else "South spawn",
					x - 3,
					UP,
					z,
					x + 3,
					UP + 0.4,
					z + 6,
					team,
					{ class = "SpawnLocation", material = "SmoothPlastic", solid = false }
				)
				if s < 0 then
					p.CFrame = p.CFrame * k.CF.Angles(0, math.pi, 0)
				end
				p.Neutral, p.Duration = true, 0
			end
		end
		for _, x in { -40, 40 } do
			light(
				b("ceiling lamp", x - 4, 49.4, 438, x + 4, 50, 442, { 220, 214, 200 }, GLOW),
				{ 255, 244, 226 },
				50,
				1.2
			)
			light(
				b("ceiling lamp", x - 4, 24.4, 440, x + 4, UNDER, 444, { 190, 120, 60 }, GLOW),
				WARM,
				50,
				1.4
			)
		end
	end
end
