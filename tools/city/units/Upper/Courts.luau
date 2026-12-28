--!strict
-- The courts round the objectives A and C. Each has a stone rim round the opening, a roof with real depth on
-- its own supports, a gallery on columns along its walls, projecting bays and balconies above, and one company front
-- with a large screen. A is the glasshouse court of VERDAL (sage metal, timber, a round roof), C the signal court of ZEMIKO
-- (copper and teal, a square beamed roof). Everything is written for the court of A and turned half round for C.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

type Rgb = Lib.Rgb

local UP = Layout.UP
local MIDDLE = -384 -- x of the court of A, z = 0
local WEST, NORTH, SOUTH = -436, -84, 84 -- the three walls
local GALLERY = UP + 13.9 -- underside, above the shop fronts

type Theme = {
	name: string,
	frame: Rgb, -- metal of the roof, the balconies and the signs
	soffit: Rgb,
	body: Rgb, -- the projecting bays
	accent: Rgb,
	glass: Rgb,
}

local THEMES: { Theme } = {
	{
		name = "VERDAL",
		frame = { 70, 92, 80 },
		soffit = { 150, 108, 72 },
		body = { 204, 192, 166 },
		accent = { 108, 160, 92 },
		glass = { 110, 162, 160 },
	},
	{
		name = "ZEMIKO",
		frame = { 60, 66, 78 },
		soffit = { 176, 108, 72 },
		body = { 72, 122, 128 },
		accent = { 226, 140, 64 },
		glass = { 96, 140, 176 },
	},
}

-- The company marks: boxes on a grid of 10 x 10 (u0, y0, u1, y1).
local MARKS = {
	-- a leaf on its stem
	{
		{ 4.4, 0, 5.6, 4 },
		{ 2, 3, 4.4, 6 },
		{ 0.8, 5, 3, 8 },
		{ 5.6, 4, 8, 7 },
		{ 7, 6, 9.2, 9 },
		{ 4.4, 4, 5.6, 10 },
	},
	-- a mast that sends
	{
		{ 4.4, 0, 5.6, 6 },
		{ 3.6, 6, 6.4, 8 },
		{ 1.8, 5, 2.8, 9 },
		{ 7.2, 5, 8.2, 9 },
		{ 0, 4, 1, 10 },
		{ 9, 4, 10, 10 },
	},
}

return function(k: Kit.Kit)
	local CF, V = k.CF, k.V
	local cos, sin, rad = math.cos, math.sin, math.rad
	local glow = Lib.GLOW
	local metal = { material = "Metal" }
	local decor = Lib.DECOR

	for n, theme in THEMES do
		local turn = if n == 1 then CF.new() else CF.Angles(0, math.pi, 0)
		local function part(
			group: string,
			name: string,
			size: { number },
			cf: any,
			rgb: Rgb,
			o: Kit.Options?
		): any
			return k.part(group, name, size, turn * cf, rgb, o)
		end
		local function box(group, name, x0, y0, z0, x1, y1, z1, rgb: Rgb, o: Kit.Options?): any
			return part(
				group,
				name,
				{ math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0) },
				CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
				rgb,
				o
			)
		end
		-- A block at `angle` round the court's middle: `deep` along the radius, `wide` across it.
		local function around(group, name, r, angle, y, deep, high, wide, rgb: Rgb, o: Kit.Options?): any
			local q = rad(angle)
			return part(
				group,
				name,
				{ deep, high, wide },
				CF.new(MIDDLE + r * cos(q), y + high / 2, r * sin(q)) * CF.Angles(0, -q, 0),
				rgb,
				o
			)
		end
		-- One segment of a ring from r0 to r1. Neighbours differ a little in height, so that no two tops share a plane.
		local function segment(group, name, r0, r1, angle, step, y0, y1, rgb: Rgb, o: Kit.Options?, i: number)
			local lift = (i % 2) * 0.04
			around(
				group,
				name,
				(r0 + r1) / 2,
				angle,
				y0 + lift,
				r1 - r0,
				y1 - y0,
				2 * r1 * math.tan(rad(step) / 2) + 0.1,
				rgb,
				o
			)
		end

		-- The rim of the opening: a planter in stone with a timber seat round it, open towards the four sides.
		for i = 0, 23 do
			local angle = i * 15 + 7.5
			if (angle % 90) < 20 or (angle % 90) > 70 then
				continue
			end
			segment("Courts", "court planter", 13.4, 16.6, angle, 15, UP, UP + 1.5, Lib.STONE, {}, i)
			segment(
				"Courts",
				"court seat",
				16.6,
				18,
				angle,
				15,
				UP,
				UP + 0.9,
				Lib.TIMBER,
				{ material = "WoodPlanks" },
				i
			)
			segment("Courts", "rim back", 14, 16, angle, 15, UP + 1.5, UP + 2.2, theme.frame, metal, i)
			segment("Glow", "rim light", 16.55, 16.8, angle, 15, UP + 1.05, UP + 1.3, Lib.WARM_LINE, glow, i)
		end

		-- The roof.
		if n == 1 then
			-- Round, on eight columns: a timber soffit, a stone deck stepped back on it, and glass skylights on top.
			for i = 0, 7 do
				local angle = i * 45 + 22.5
				around("Courts", "court column", 29, angle, UP, 2.2, 17.9, 2.2, Lib.STONE, {})
				around("Courts", "column base", 29, angle, UP - 0.09, 3.4, 1.66, 3.4, Lib.PLINTH, {})
				around("Courts", "column head", 29, angle, UP + 16.4, 4.4, 1.6, 4.4, theme.frame, metal)
				-- A hanging lamp between two columns.
				local between = angle + 22.5
				around("Courts", "lamp rod", 27, between, UP + 15, 0.2, 3, 0.2, theme.frame, decor)
				around("Courts", "lamp cap", 27, between, UP + 14.6, 2, 0.4, 2, theme.frame, decor)
				around("Glow", "court lamp", 27, between, UP + 13.2, 1.3, 1.4, 1.3, Lib.WARM_LINE, glow)
				-- Ribs of the crown over the opening, from the roof up to a small ring.
				local q = rad(angle)
				local low = V.new(MIDDLE + 23 * cos(q), UP + 20, 23 * sin(q))
				local high = V.new(MIDDLE + 9 * cos(q), UP + 25, 9 * sin(q))
				part(
					"Courts",
					"crown rib",
					{ 0.7, 0.7, (high - low).Magnitude + 0.6 },
					CF.lookAt((low + high) / 2, high),
					theme.frame,
					metal
				)
			end
			for i = 0, 15 do
				local angle = i * 22.5
				segment("Courts", "roof soffit", 22, 34, angle, 22.5, UP + 18, UP + 19.2, theme.soffit, {
					material = "WoodPlanks",
				}, i)
				segment("Courts", "roof deck", 23.5, 32.5, angle, 22.5, UP + 19.2, UP + 20.6, Lib.EDGE, {}, i)
				segment("Courts", "skylight", 26, 30.5, angle, 22.5, UP + 20.6, UP + 21.3, theme.glass, {
					material = "Glass",
					clear = 0.3,
				}, i)
				around(
					"Courts",
					"roof vane",
					28.25,
					angle + 11.25,
					UP + 20.6,
					6,
					1.4,
					0.5,
					theme.frame,
					metal
				)
				segment(
					"Courts",
					"roof light",
					33.9,
					34.3,
					angle,
					22.5,
					UP + 18.4,
					UP + 18.8,
					Lib.WARM_LINE,
					glow,
					i
				)
				segment(
					"Courts",
					"crown ring",
					8.4,
					9.6,
					angle,
					22.5,
					UP + 24.6,
					UP + 25.4,
					theme.frame,
					metal,
					i
				)
			end
		else
			-- Square, on four stepped pylons: deep copper beams, lighter cross beams over them, fins hanging under them.
			local H = 23
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					local x, z = MIDDLE + a * H, b * H
					box("Courts", "pylon foot", x - 3, UP, z - 3, x + 3, UP + 2.2, z + 3, Lib.PLINTH, {})
					box("Courts", "pylon", x - 2, UP + 2.2, z - 2, x + 2, UP + 13, z + 2, theme.frame, metal)
					box(
						"Courts",
						"pylon neck",
						x - 1.4,
						UP + 13,
						z - 1.4,
						x + 1.4,
						UP + 18.6,
						z + 1.4,
						theme.accent,
						metal
					)
					box(
						"Courts",
						"pylon head",
						x - 3.4,
						UP + 18.6,
						z - 3.4,
						x + 3.4,
						UP + 20,
						z + 3.4,
						theme.frame,
						metal
					)
					box(
						"Glow",
						"pylon light",
						x - 2.15,
						UP + 9,
						z - 2.15,
						x + 2.15,
						UP + 9.4,
						z + 2.15,
						Lib.WARM_LINE,
						glow
					)
				end
			end
			for _, a in { -1, 1 } do
				box(
					"Courts",
					"roof beam",
					MIDDLE - 28,
					UP + 20,
					a * H - 2.5,
					MIDDLE + 28,
					UP + 22.4,
					a * H + 2.5,
					theme.soffit,
					metal
				)
				box(
					"Courts",
					"roof beam",
					MIDDLE + a * H - 2.4,
					UP + 20.05,
					-28.1,
					MIDDLE + a * H + 2.4,
					UP + 22.33,
					28.1,
					theme.soffit,
					metal
				)
				box(
					"Courts",
					"beam cap",
					MIDDLE - 28.6,
					UP + 22.4,
					a * H - 3,
					MIDDLE + 28.6,
					UP + 23.1,
					a * H + 3,
					theme.frame,
					metal
				)
				box(
					"Courts",
					"beam cap",
					MIDDLE + a * H - 2.9,
					UP + 22.45,
					-28.7,
					MIDDLE + a * H + 2.9,
					UP + 23.05,
					28.7,
					theme.frame,
					metal
				)
				box(
					"Courts",
					"cross beam",
					MIDDLE - 28,
					UP + 23.1,
					a * 10 - 0.8,
					MIDDLE + 28,
					UP + 24.1,
					a * 10 + 0.8,
					theme.frame,
					metal
				)
				box(
					"Courts",
					"cross beam",
					MIDDLE + a * 10 - 0.8,
					UP + 23.15,
					-28,
					MIDDLE + a * 10 + 0.8,
					UP + 24.05,
					28,
					theme.frame,
					metal
				)
				box(
					"Glow",
					"bar lamp",
					MIDDLE - 12,
					UP + 19.6,
					a * H - 0.5,
					MIDDLE + 12,
					UP + 20,
					a * H + 0.5,
					Lib.WARM_LINE,
					glow
				)
				box(
					"Glow",
					"bar lamp",
					MIDDLE + a * H - 0.5,
					UP + 19.65,
					-12,
					MIDDLE + a * H + 0.5,
					UP + 20.05,
					12,
					Lib.WARM_LINE,
					glow
				)
				for m = -3, 3 do
					local at = m * 5.5
					box(
						"Courts",
						"fin",
						MIDDLE + at - 0.2,
						UP + 17,
						a * (H + 2.6) - 0.6,
						MIDDLE + at + 0.2,
						UP + 22,
						a * (H + 2.6) + 0.6,
						{ 66, 128, 134 },
						Lib.SOFT
					)
					box(
						"Courts",
						"fin",
						MIDDLE + a * (H + 2.6) - 0.6,
						UP + 17.05,
						at - 0.2,
						MIDDLE + a * (H + 2.6) + 0.6,
						UP + 21.95,
						at + 0.2,
						{ 66, 128, 134 },
						Lib.SOFT
					)
				end
			end
		end
		-- Two real lights under each roof.
		for _, a in { -1, 1 } do
			local lamp = box(
				"Glow",
				"roof lamp",
				MIDDLE + a * 25 - 0.6,
				UP + 16,
				-0.6,
				MIDDLE + a * 25 + 0.6,
				UP + 16.5,
				0.6,
				Lib.WARM_LINE,
				glow
			)
			box(
				"Courts",
				"lamp rod",
				MIDDLE + a * 25 - 0.1,
				UP + 16.5,
				-0.1,
				MIDDLE + a * 25 + 0.1,
				UP + 18.1,
				0.1,
				theme.frame,
				decor
			)
			k.light(lamp, { 255, 208, 150 }, 34, 0.8)
		end

		-- The three walls. `at` runs along the wall, `d` comes out of it.
		local walls = {
			{
				from = -84,
				to = 84,
				point = function(at: number, d: number): (number, number)
					return WEST + d, at
				end,
			},
			{
				from = -436,
				to = -334,
				point = function(at: number, d: number): (number, number)
					return at, NORTH + d
				end,
			},
			{
				from = -436,
				to = -334,
				point = function(at: number, d: number): (number, number)
					return at, SOUTH - d
				end,
			},
		}
		local function on(w: number, group, name, a0, a1, y0, y1, d0, d1, rgb: Rgb, o: Kit.Options?): any
			local x0, z0 = walls[w].point(a0, d0)
			local x1, z1 = walls[w].point(a1, d1)
			return box(
				group,
				name,
				math.min(x0, x1),
				y0,
				math.min(z0, z1),
				math.max(x0, x1),
				y1,
				math.max(z0, z1),
				rgb,
				o
			)
		end

		-- A gallery over the shop fronts, on columns where no stairs run.
		for w, wall in walls do
			local from, to = wall.from, wall.to
			if w > 1 then
				from += 5
				to -= 4
			end
			local j = w * 0.031
			on(
				w,
				"Courts",
				"gallery",
				from,
				to,
				GALLERY + j,
				GALLERY + 1.2 + j,
				-0.2,
				5 + j,
				Lib.EDGE,
				Lib.SOFT
			)
			on(
				w,
				"Courts",
				"gallery beam",
				from,
				to,
				GALLERY - 0.7 + j,
				GALLERY + j,
				3.6,
				4.6,
				theme.frame,
				Lib.SOFT
			)
			on(
				w,
				"Glow",
				"gallery light",
				from,
				to,
				GALLERY + 0.3 + j,
				GALLERY + 0.7 + j,
				5 + j,
				5.25 + j,
				Lib.WARM_LINE,
				glow
			)
			on(
				w,
				"Courts",
				"gallery glass",
				from,
				to,
				GALLERY + 1.2 + j,
				GALLERY + 3.6 + j,
				4.5,
				4.7,
				theme.glass,
				{
					material = "Glass",
					clear = 0.5,
					solid = false,
					shadow = false,
				}
			)
			on(
				w,
				"Courts",
				"gallery rail",
				from,
				to,
				GALLERY + 3.6 + j,
				GALLERY + 4 + j,
				4.35,
				4.85,
				theme.frame,
				decor
			)
			local count = math.floor((to - from) / 21)
			for i = 0, count do
				local at = from + 2 + i * (to - from - 4) / count
				if not (w == 1 and math.abs(at) < 32) then
					on(
						w,
						"Courts",
						"gallery column",
						at - 0.8,
						at + 0.8,
						UP,
						GALLERY + j,
						3.3,
						4.9,
						Lib.STONE,
						{}
					)
					on(
						w,
						"Courts",
						"column base",
						at - 1.2,
						at + 1.2,
						UP - 0.03,
						UP + 1.2,
						2.9,
						5.3,
						Lib.PLINTH,
						Lib.SOFT
					)
					on(
						w,
						"Courts",
						"gallery bracket",
						at - 0.6,
						at + 0.6,
						GALLERY - 2 + j,
						GALLERY - 0.7 + j,
						0,
						4.2,
						theme.frame,
						Lib.SOFT
					)
				end
			end
		end

		-- A bay that stands out over several storeys: floor and cap, glass, and slim posts on it.
		local function bay(w, a0, a1, low, high)
			on(w, "Courts", "bay floor", a0 - 0.4, a1 + 0.4, low, low + 1.2, -0.21, 4.4, theme.frame, metal)
			on(w, "Courts", "bay", a0, a1, low + 1.2, high, -0.13, 3.6, theme.body, {})
			on(w, "Courts", "bay cap", a0 - 0.5, a1 + 0.5, high, high + 1, -0.26, 4.5, Lib.EDGE, Lib.SOFT)
			local y = low + 2.4
			while y + 5.4 < high do
				on(w, "UpperWindows", "bay glass", a0 + 0.9, a1 - 0.9, y, y + 5.4, 3.5, 3.75, theme.glass, {
					material = "Glass",
					solid = false,
					shadow = false,
				})
				on(w, "Courts", "bay sill", a0 + 0.5, a1 - 0.5, y - 0.5, y, 3.5, 4.1, Lib.EDGE, decor)
				y += 8.4
			end
			local a = a0 + 0.9
			while a <= a1 - 0.9 do
				on(
					w,
					"Courts",
					"bay post",
					a - 0.18,
					a + 0.18,
					low + 1.2,
					high,
					3.6,
					3.95,
					theme.accent,
					decor
				)
				a += (a1 - a0 - 1.8) / 3
			end
		end
		local function balcony(w, a0, a1, y, unit)
			on(w, "Courts", "balcony", a0, a1, y, y + 0.9, -0.17, 3.1, Lib.EDGE, Lib.SOFT)
			on(
				w,
				"Courts",
				"balcony strut",
				a0 + 0.6,
				a0 + 1.2,
				y - 1.6,
				y,
				-0.09,
				2.6,
				theme.frame,
				Lib.SOFT
			)
			on(
				w,
				"Courts",
				"balcony strut",
				a1 - 1.2,
				a1 - 0.6,
				y - 1.6,
				y,
				-0.09,
				2.6,
				theme.frame,
				Lib.SOFT
			)
			on(w, "Courts", "balcony glass", a0 + 0.1, a1 - 0.1, y + 0.9, y + 3.1, 2.8, 3, theme.glass, {
				material = "Glass",
				clear = 0.45,
				solid = false,
				shadow = false,
			})
			for _, e in { a0, a1 - 0.2 } do
				on(w, "Courts", "balcony side", e, e + 0.2, y + 0.9, y + 3.1, -0.11, 2.8, theme.frame, decor)
			end
			on(w, "Courts", "balcony rail", a0, a1, y + 3.1, y + 3.45, 2.75, 3.15, theme.frame, decor)
			if unit then
				-- a cooling unit with its grille and a small dish
				on(
					w,
					"Courts",
					"cooling unit",
					a0 + 1.6,
					a0 + 5.2,
					y + 0.9,
					y + 2.9,
					1.2,
					2.6,
					{ 188, 190, 186 },
					{
						material = "Metal",
						solid = false,
					}
				)
				on(w, "Courts", "grille", a0 + 2, a0 + 4.8, y + 1.3, y + 2.5, 2.6, 2.74, theme.frame, decor)
				on(
					w,
					"Courts",
					"dish mast",
					a1 - 3.1,
					a1 - 2.8,
					y + 0.9,
					y + 3.6,
					2.3,
					2.6,
					theme.frame,
					decor
				)
				on(
					w,
					"Courts",
					"dish",
					a1 - 4,
					a1 - 1.9,
					y + 3.6,
					y + 4.8,
					2.8,
					3.1,
					{ 214, 214, 208 },
					Lib.SOFT
				)
			end
		end
		-- The west wall: bays of different sizes and balconies between them, either side of the company front.
		bay(1, -72, -56, UP + 19, UP + 52)
		bay(1, 54, 68, UP + 27, UP + 69)
		bay(1, -40, -30, UP + 40, UP + 66)
		for i, spot in
			{
				{ -52, UP + 24 },
				{ -50, UP + 42 },
				{ 30, UP + 22 },
				{ 36, UP + 39 },
				{ 28, UP + 56 },
				{ -76, UP + 61 },
			}
		do
			balcony(1, spot[1], spot[1] + 14, spot[2], i % 2 == 1)
		end
		-- The north wall.
		bay(2, -426, -412, UP + 21, UP + 61)
		bay(2, -376, -356, UP + 36, UP + 78)
		for i, spot in
			{ { -406, UP + 26 }, { -396, UP + 45 }, { -408, UP + 64 }, { -372, UP + 21 }, { -354, UP + 52 } }
		do
			balcony(2, spot[1], spot[1] + 15, spot[2], i % 2 == 0)
		end

		-- The company front above the gallery: a large screen with the name board and mark over it, above the roof of the court, on brackets.
		for _, at in { -23, -17.5, 16.5, 22 } do
			on(1, "Courts", "front bracket", at, at + 1, UP + 33.4, UP + 34.4, 0, 4.4, theme.frame, Lib.SOFT)
			on(1, "Courts", "front bracket", at, at + 1, UP + 61.6, UP + 62.6, 0, 4.4, theme.frame, Lib.SOFT)
		end
		on(1, "Courts", "name board", -25, 25, UP + 57, UP + 65, 4.4, 5.2, { 30, 36, 40 }, metal)
		on(1, "Courts", "board rim", -25.5, 25.5, UP + 56.4, UP + 57, 4.3, 5.5, theme.accent, decor)
		on(1, "Courts", "board rim", -25.5, 25.5, UP + 65, UP + 65.6, 4.3, 5.5, theme.accent, decor)
		-- `at` runs towards +z, which is towards the reader's left.
		for i, b in MARKS[n] do
			local cell = 0.66
			on(
				1,
				"Courts",
				"mark",
				22 - b[3] * cell,
				22 - b[1] * cell,
				UP + 57.7 + b[2] * cell,
				UP + 57.7 + b[4] * cell,
				5.2,
				5.5 + i * 0.01,
				theme.accent,
				Lib.SOFT
			)
		end
		local words = on(1, "Courts", "name", -23, 13, UP + 58, UP + 64, 5.2, 5.4, { 30, 36, 40 }, decor)
		local gui = k.effect(words, "SurfaceGui", {
			Face = k.r.Enum.NormalId.Right,
			CanvasSize = k.r.Vector2.new(720, 120),
			LightInfluence = 0.6,
			MaxDistance = 500,
		})
		local label = k.text(gui, theme.name, { 236, 232, 214 })
		label.FontFace = k.r.Font.fromEnum(k.r.Enum.Font.Arcade)

		on(1, "Courts", "screen frame", -25, 25, UP + 30, UP + 56, 4, 5, theme.frame, metal)
		local x, z = walls[1].point(0, 5.15)
		local at = turn * CF.new(x, UP + 43, z)
		local group = k.mover(
			"court screen",
			at,
			{ { "pictures", Seconds = 7 } },
			{ range = 500, phase = n * 2.3 }
		)
		local screen = part(group, "screen", { 0.3, 23, 47 }, CF.new(x, UP + 43, z), { 26, 36, 44 }, {
			material = "SmoothPlastic",
			solid = false,
			shadow = false,
		})
		local show = k.effect(screen, "SurfaceGui", {
			Face = k.r.Enum.NormalId.Right,
			CanvasSize = k.r.Vector2.new(470, 230),
			LightInfluence = 0.25,
			Brightness = 1.1,
			MaxDistance = 600,
		})
		for p = 1, 2 do
			local page = k.effect(show, "Frame", {
				Name = `Picture {p}`,
				Size = k.r.UDim2.fromScale(1, 1),
				BackgroundColor3 = k.C.fromRGB(28, 48, 56),
				BorderSizePixel = 0,
				Visible = p == 1,
			})
			local function frame(px: number, py: number, w: number, h: number, rgb: Rgb)
				k.effect(page, "Frame", {
					Position = k.r.UDim2.fromScale(px, py),
					Size = k.r.UDim2.fromScale(w, h),
					BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
					BorderSizePixel = 0,
				})
			end
			if p == 1 then
				-- the mark, large, with its name's colour in bands beneath
				for _, b in MARKS[n] do
					frame(
						0.34 + b[1] * 0.032,
						0.76 - b[4] * 0.064,
						(b[3] - b[1]) * 0.032,
						(b[4] - b[2]) * 0.064,
						theme.accent
					)
				end
				frame(0.08, 0.82, 0.84, 0.05, { 236, 232, 214 })
				frame(0.2, 0.9, 0.6, 0.04, theme.accent)
			else
				-- hills under a sun for the garden, a signal that climbs for the mast
				if n == 1 then
					frame(0.68, 0.14, 0.14, 0.28, { 246, 200, 110 })
					for i = 0, 7 do
						local high = 0.2 + 0.28 * math.abs(sin(i * 1.7))
						frame(
							i * 0.125,
							1 - high,
							0.126,
							high,
							if i % 2 == 0 then theme.accent else { 74, 120, 80 }
						)
					end
				else
					for i = 0, 8 do
						local high = 0.12 + i * 0.08
						frame(
							0.07 + i * 0.1,
							0.9 - high,
							0.06,
							high,
							if i % 3 == 2 then theme.accent else { 90, 186, 190 }
						)
					end
					frame(0.07, 0.92, 0.86, 0.025, { 236, 232, 214 })
				end
			end
		end
	end
end
