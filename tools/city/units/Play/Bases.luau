--!strict
-- Bases: two storeys with two doors on each level. A lobby wall hides the spawn room.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local UP, UNDER = Layout.UP, Layout.UNDER
	local EDGE, WARM, GLOW = Palette.EDGE, Palette.WARM, Palette.GLOW
	local box, light = k.box, k.light
	local STEEL, PLINTH, PALE = { 58, 63, 72 }, { 96, 94, 100 }, { 111, 109, 103 }
	-- Walls and roofs of the bases, as dark as the other walls of the upper city (Upper/Tone).
	local WALL, BACK, ROOF = { 108, 106, 101 }, { 96, 95, 90 }, { 118, 116, 111 }
	local DECOR = { solid = false, shadow = false }
	-- Panes in a steel frame. Solid, so shots from outside stop at them.
	local function window(b: any, y0: number, y1: number, half: number, z: number)
		local n = math.floor(half * 2 / 12 + 0.5)
		for i = 0, n - 1 do
			local x0, x1 = -half + i * half * 2 / n, -half + (i + 1) * half * 2 / n
			b(
				"window pane",
				x0,
				y0,
				z,
				x1,
				y1,
				z + 0.4,
				{ 196, 228, 244 },
				{ material = "Glass", clear = 0.8, shadow = false }
			)
			if i > 0 then
				b("window bar", x0 - 0.2, y0, z - 0.35, x0 + 0.2, y1, z + 0.75, STEEL, DECOR)
			end
		end
		b("window sill", -half - 0.4, y0 - 0.45, z - 1.9, half + 0.4, y0 + 0.15, z + 2.3, PALE, DECOR)
		b("window head", -half - 0.3, y1 - 0.2, z - 1.6, half + 0.3, y1 + 0.3, z + 2, STEEL, DECOR)
	end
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
		for _, l in { { 0, UNDER, { 74, 72, 78 } }, { UP, 50, WALL } } do
			if l[1] == UP then
				-- The hall looks out: the plaza, the hologram and the towers show through a high window.
				b("front", -44, UP, 372, 44, UP + 11, 375, l[3])
				b("front", -44, UP + 21, 372, 44, l[2], 375, l[3])
				for _, q in { -1, 1 } do
					b("front", q * 36, UP + 11, 372, q * 44, UP + 21, 375, l[3])
				end
				window(b, UP + 11, UP + 21, 36, 373.3)
			else
				b("front", -44, l[1], 372, 44, l[2], 375, l[3])
			end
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
			if l[1] == UP then
				-- A second window above head height: it shows the view, and keeps spawns out of sight from the doors.
				b("lobby wall", -52, UP, 404, 52, UP + 8, 407, l[3])
				b("lobby wall", -52, l[2] - 0.4, 404, 52, l[2], 407, l[3])
				for _, q in { -1, 1 } do
					b("lobby wall", q * 34, UP + 8, 404, q * 52, l[2] - 0.4, 407, l[3])
				end
				window(b, UP + 8, l[2] - 0.4, 34, 405.3)
			else
				b("lobby wall", -52, l[1], 404, 52, l[2], 407, l[3])
			end
			-- A deep jamb on the plaza side of each door, so that the gate in front cannot see into the base.
			for _, q in { -1, 1 } do
				b("door jamb", math.min(q * 41, q * 44), l[1], 360, math.max(q * 41, q * 44), l[2], 372, l[3])
			end
		end
		-- The roof, open in a skylight over the front of the hall, for sky from the spawns. The hologram stays hidden
		-- from them: the glass hall (top 58) stands in that line.
		b("roof", -70, 50, 372, -30, 53, 480, ROOF)
		b("roof", 30, 50, 372, 70, 53, 480, ROOF)
		b("roof", -30, 50, 404, 30, 53, 480, ROOF)
		window(function(name, x0, y0, z0, x1, y1, z1, rgb, o)
			-- The same panes and bars, laid flat: heights and depths change places.
			local flat = if name == "window pane" then { 51.4, 51.8 } else { 50.6, 52.6 }
			if name == "window pane" or name == "window bar" then
				local inset = if name == "window bar" then 0.1 else 0
				b("skylight " .. name, x0, flat[1], y0 + inset, x1, flat[2], y1 - inset, rgb, o)
			end
			return nil
		end, 372, 404, 30, 0)
		-- The team's colour on the roof at both sides of the skylight; its middle stays low, out of the view.
		b("team band", -30, 49.2, 371.6, 30, 50, 372, team, { material = "SmoothPlastic" })
		for _, q in { -1, 1 } do
			b("team band", q * 30, 53, 371.6, q * 70.4, 57, 390, team, { material = "SmoothPlastic" })
		end
		b("back", -70, -9, 474, 70, 50, 480, BACK)
		-- 15 places for 15 players, all facing out to the plaza.
		for _, z in { 431, 445, 459 } do
			for _, x in { -32, -16, 0, 16, 32 } do
				local p = b(
					if s < 0 then "North spawn" else "South spawn",
					x - 3,
					UP,
					z,
					x + 3,
					UP + 0.12,
					z + 6,
					{ 78, 82, 94 },
					{ class = "SpawnLocation", material = "SmoothPlastic", solid = false }
				)
				if s < 0 then
					p.CFrame = p.CFrame * k.CF.Angles(0, math.pi, 0)
				end
				p.Neutral, p.Duration = true, 0
				-- The pad lies flush in the floor, marked by two thin lines of light.
				for _, side in { -2.9, 2.65 } do
					b(
						"pad line",
						x + side,
						UP - 0.1,
						z + 0.17,
						x + side + 0.25,
						UP + 0.2,
						z + 5.83,
						team,
						GLOW
					)
				end
			end
		end
		-- The hall: ceiling beams with light strips, ribs on the walls, lockers built into them, a dark foot and a band
		-- in the team's colour.
		for _, z in { 384, 398, 414, 430, 446, 462 } do
			b("hall beam", -67, 48.3, z, 67, 50, z + 2, STEEL, DECOR)
			b("hall strip", -52, 48.1, z + 0.7, 52, 48.3, z + 1.3, { 232, 216, 184 }, GLOW)
		end
		for _, q in { -1, 1 } do
			local function wall(name, d0, d1, y0, y1, z0, z1, rgb, o)
				local at = if z0 < 398 then 67 else 70
				b(name, q * (at - d0), y0, z0, q * (at - d1), y1, z1, rgb, o)
			end
			for _, z in { 380, 394, 408, 422, 436, 450, 464 } do
				wall("hall rib", 0, 0.9, UP, 48.3, z, z + 1.4, PALE, DECOR)
				wall("rib light", 0.9, 1.05, UP + 7, UP + 17, z + 0.55, z + 0.85, { 255, 214, 160 }, GLOW)
			end
			wall("wainscot", 0, 0.25, UP, UP + 5.2, 376, 397.9, PLINTH, DECOR)
			wall("wainscot", 0, 0.25, UP, UP + 5.2, 398.1, 473.9, PLINTH, DECOR)
			wall("hall band", 0, 0.35, UP + 8.4, UP + 9.6, 376, 397.9, team, DECOR)
			wall("hall band", 0, 0.35, UP + 8.4, UP + 9.6, 398.1, 473.9, team, DECOR)
			for _, z in { 410.4, 424.4, 438.4, 452.4 } do
				wall("locker bank", 0, 0.45, UP + 0.2, UP + 7.6, z, z + 9, STEEL, DECOR)
				for i = 0, 2 do
					wall(
						"locker door",
						0.45,
						0.6,
						UP + 0.7,
						UP + 7.1,
						z + 0.4 + i * 2.85,
						z + 2.9 + i * 2.85,
						{ 176, 184, 188 },
						DECOR
					)
					wall(
						"locker tag",
						0.6,
						0.7,
						UP + 5.6,
						UP + 6,
						z + 1.1 + i * 2.85,
						z + 2.2 + i * 2.85,
						team,
						GLOW
					)
				end
			end
			-- Over the way out: an arch of light in each half of the passage.
			for _, z in { 381, 391, 401 } do
				b("exit beam", q * 52, UP + 13, z, q * 67, UP + 14.2, z + 1.2, STEEL, DECOR)
				b("exit strip", q * 53, UP + 12.82, z + 0.35, q * 66, UP + 13, z + 0.85, team, GLOW)
			end
			b("exit post", q * 52, UP, 403, q * 53.2, UP + 13, 404, PALE, DECOR)
			-- Guide lines in the floor from the spawns to the door.
			b("guide", q * 53.6, UP - 0.1, 377, q * 54.4, UP + 0.14, 424, PALE, DECOR)
			b("guide", q * 6, UP - 0.1, 424, q * 54.4, UP + 0.16, 424.8, PALE, DECOR)
		end
		-- The guard wall beside the stairs down, seen from every spawn: a dark foot and a line of light.
		b("well foot", -28, UP, 427.5, 28, UP + 1.3, 427.62, PLINTH, DECOR)
		b("well line", -27, UP + 2.3, 427.5, 27, UP + 2.55, 427.62, team, GLOW)
		b("back wainscot", -69.7, UP, 473.75, 69.7, UP + 5.2, 474, PLINTH, DECOR)
		b("back band", -69.6, UP + 20, 473.65, 69.6, UP + 21.2, 474, team, DECOR)
		for _, x in { -62, -52, 46, 56 } do
			b("back locker", x, UP + 0.2, 473.3, x + 6, UP + 7.6, 473.75, STEEL, DECOR)
			b("back locker light", x + 1, UP + 6.2, 473.15, x + 5, UP + 6.6, 473.3, team, GLOW)
		end
		for _, x in { -68, -10.5, 10, 67 } do
			b("back rib", x, UP, 472.9, x + 1, 48.3, 474, PALE, DECOR)
		end

		for _, x in { -40, 40 } do
			light(
				b("ceiling lamp", x - 4, 49.4, 438, x + 4, 50, 442, { 220, 214, 200 }, GLOW),
				{ 255, 244, 226 },
				50,
				1.2
			)
			-- A lamp that shines down only, so that none of it reaches the floor of the room above.
			local lower = b("ceiling lamp", x - 4, 24.4, 440, x + 4, UNDER, 444, { 190, 120, 60 }, GLOW)
			k.effect(lower, "SurfaceLight", {
				Face = k.r.Enum.NormalId.Bottom,
				Angle = 150,
				Range = 40,
				Brightness = 1.4,
				Color = k.C.fromRGB(WARM[1], WARM[2], WARM[3]),
			})
		end
	end
end
