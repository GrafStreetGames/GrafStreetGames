--!strict
-- BRISK, south-west: warm stone boxes pushed over each other. Loggias with planters and hanging plants, gardens on
-- every roof, water that falls between two roofs, timber under the overhangs, five slatted sails that lean one after
-- another, rough stone courses and roots at the foot.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local STONE = { 210, 188, 150 }
local STONE2 = { 180, 158, 124 }
local CAP = { 238, 228, 206 }
local TIMBER = { 142, 98, 60 }
local RECESS = { 66, 90, 80 }
local WARM = { 255, 208, 138 }
local LEAF = { 84, 134, 62 }
local LEAF2 = { 118, 164, 70 }
local BARK = { 98, 72, 50 }
local SAIL = { 255, 250, 232 }

return function(k: Kit.Kit, t: Layout.Tower)
	-- Neon shows much brighter and yellower than its colour: set to read as leaf green in daylight.
	local c = table.clone(Palette.towers.BRISK)
	c.glow = { 96, 172, 66 }
	local CF, rad, dice = k.CF, math.rad, Common.dice
	local b = t.box
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local FAR, FARLINE = Common.FAR_STONE, Common.FAR_LINE
	local LEAFY = { material = "Grass", solid = false } :: Kit.Options
	local FARLEAF = { material = "Grass", solid = false, far = true } :: Kit.Options
	Common.footLight(k, t, c.glow)

	local steps = {
		{ b[1], b[2] + 24, b[3], b[4], 54, 88 },
		{ cx - 56, cz - 34, cx + 32, cz + 50, 88, 126 },
		{ cx - 28, cz - 48, cx + 50, cz + 26, 126, 164 },
		{ cx - 48, cz - 30, cx + 18, cz + 36, 164, 198 },
		{ cx - 20, cz - 26, cx + 30, cz + 20, 198, 226 },
	}

	local vines = {}
	for n, s in steps do
		local x0, z0, x1, z1, y0, y1 = s[1], s[2], s[3], s[4], s[5], s[6]
		k.box("BRISK", "recess", x0 + 3, y0 + 0.15, z0 + 3, x1 - 3, y1 - 0.15, z1 - 3, RECESS, FAR)
		local floors = math.floor((y1 - y0) / 11 + 0.5)
		local high = (y1 - y0) / floors
		for f = 0, floors - 1 do
			local y = y0 + f * high
			k.box("BRISK", "floor slab", x0, y, z0, x1, y + 2, z1, if f == 0 then STONE2 else CAP, FAR)
		end
		for side, name in { "+x", "-x", "+z", "-z" } do
			local frame, half = Common.face(k, s, name)
			local put = Common.put(k, frame)
			local bays = math.max(3, math.floor(2 * half / 13 + 0.5))
			local wide = 2 * half / bays
			for i = 0, bays do
				local u = -half + i * wide
				put(
					"BRISK",
					"pier",
					math.max(-half + 0.26, u - 1.8),
					math.min(half - 0.26, u + 1.8),
					y0 + 0.2,
					y1 - 3.4,
					-3.2,
					-0.6,
					STONE,
					Common.STONE
				)
			end
			for f = 0, floors - 1 do
				local y = y0 + f * high + 2
				for i = 0, bays - 1 do
					local u0, u1 = -half + i * wide + 1.8, -half + (i + 1) * wide - 1.8
					local roll = dice(n * 7 + side, i, f)
					-- Glass doors at the back of the loggia: warm where somebody is home.
					local lit = dice(n, side * 11 + i, f * 3) < 0.34
					put(
						"Loggias",
						"door",
						u0 + 1,
						u1 - 1,
						y,
						y + high - 4 - side * 0.04,
						-3,
						-2.75,
						if lit then WARM else { 92, 128, 122 },
						Common.SMOOTH
					)
					put(
						"Loggias",
						"door post",
						(u0 + u1) / 2 - 0.25,
						(u0 + u1) / 2 + 0.25,
						y,
						y + high - 4,
						-2.75,
						-2.5,
						TIMBER,
						Common.SMOOTH
					)
					if roll < 0.34 then
						put(
							"Loggias",
							"planter",
							u0 + 0.07,
							u1 - 0.07,
							y,
							y + 1.6,
							-1.5,
							-0.1,
							TIMBER,
							Common.STONE
						)
						put(
							"Loggias",
							"shrub",
							u0 + 0.4,
							u0 + (u1 - u0) * 0.55,
							y + 1.6,
							y + 3.4,
							-1.4,
							-0.2,
							LEAF,
							LEAFY
						)
						put(
							"Loggias",
							"shrub",
							u0 + (u1 - u0) * 0.55,
							u1 - 0.8,
							y + 1.6,
							y + 2.6,
							-1.3,
							-0.3,
							LEAF2,
							LEAFY
						)
					elseif roll < 0.62 then
						put("Loggias", "rail", u0, u1, y + 3, y + 3.5, -0.9, -0.4, TIMBER, Common.STONE)
						for u = u0 + 1, u1 - 0.5, (u1 - u0 - 2) / 3 do
							put(
								"Loggias",
								"baluster",
								u - 0.2,
								u + 0.2,
								y,
								y + 3,
								-0.85,
								-0.45,
								TIMBER,
								Common.SMOOTH
							)
						end
					elseif roll < 0.76 then
						for slat = 0, 3 do
							local u = u0 + 0.4 + slat * 1.4
							put(
								"Loggias",
								"screen",
								u,
								u + 0.6,
								y,
								y + high - 2,
								-1.4,
								-0.7,
								TIMBER,
								Common.STONE
							)
						end
					end
					if dice(n, side + i * 5, f + 9) < 0.2 then
						table.insert(vines, { frame = frame, u = (u0 + u1) / 2, y = y - 2, roll = roll })
					end
				end
			end
			-- Roof edge: a pale parapet with a thin green line under it.
			put(
				"BRISK",
				"parapet",
				-half - 0.8 - side * 0.03,
				half + 0.8 + side * 0.03,
				y1 - 3.4,
				y1 + 1.4 + side * 0.05,
				-1.2,
				1.2,
				CAP,
				FAR
			)
			put("BRISK", "roof line", -half + 0.4, half - 0.4, y1 - 4.2, y1 - 3.4, -0.6, 0.3, c.glow, FARLINE)
		end
		k.box(
			"BRISK",
			"roof garden",
			x0 + 1.2,
			y1 - 0.5,
			z0 + 1.2,
			x1 - 1.2,
			y1 + 0.6,
			z1 - 1.2,
			LEAF,
			FARLEAF
		)
		-- Bushes and small trees along the edge of every roof.
		for side, name in { "+x", "-x", "+z", "-z" } do
			local frame, half = Common.face(k, s, name)
			local put = Common.put(k, frame)
			for i = 0, math.floor(2 * half / 11) - 1 do
				local u = -half + 3 + i * 11
				local roll = dice(n, side, i + 20)
				if roll < 0.55 and n < #steps then
					put(
						"Gardens",
						"bush",
						u,
						u + 5 + roll * 6,
						y1 + 0.6,
						y1 + 3 + roll * 3,
						-5,
						-1.6,
						if roll < 0.3 then LEAF2 else LEAF,
						LEAFY
					)
				elseif roll < 0.72 and n < #steps then
					put("Gardens", "trunk", u + 2, u + 3.2, y1 + 0.6, y1 + 7, -4.4, -3.2, BARK, Common.STONE)
					put("Gardens", "crown", u - 1, u + 6.2, y1 + 7, y1 + 10.4, -7.4, -0.4, LEAF, LEAFY)
					put("Gardens", "crown", u + 0.6, u + 4.6, y1 + 10.4, y1 + 13, -5.8, -1.8, LEAF2, LEAFY)
				end
			end
		end
		-- Under an overhang: timber slats and a frame of green light.
		if n > 1 then
			for x = x0 + 2.5, x1 - 4, 6 do
				k.box(
					"Soffit",
					"timber slat",
					x,
					y0 - 0.7,
					z0 + 0.9,
					x + 2.6,
					y0,
					z1 - 0.9,
					TIMBER,
					Common.STONE
				)
			end
			for _, z in { z0 + 0.1, z1 - 1.1 } do
				k.box(
					"BRISK",
					"under light",
					x0 + 0.2,
					y0 - 0.9,
					z,
					x1 - 0.2,
					y0 - 0.1,
					z + 1,
					c.glow,
					FARLINE
				)
			end
		end
	end

	-- Hanging plants: the longer ones move in the wind, each from where it hangs.
	for index, v in vines do
		local top = v.frame * CF.new(v.u, v.y + 2, 0.4)
		local sways = index % 2 == 0 and index <= 40
		local group = if sways
			then k.mover(
				`Brisk vine {index}`,
				top,
				{ { "sway", Degrees = 4, Seconds = 5 + index % 4 } },
				{ phase = index * 0.7 }
			)
			else "Vines"
		local put = Common.put(k, v.frame)
		-- Never down into the lobby.
		local long = math.min(5 + v.roll * 6, v.y + 2 - 55)
		put(group, "vine", v.u - 1.6, v.u - 0.4, v.y + 2 - long, v.y + 2, 0.15, 0.7, LEAF, LEAFY)
		put(group, "vine", v.u - 0.4, v.u + 0.9, v.y + 2 - long * 0.6, v.y + 2.05, 0.27, 0.9, LEAF2, LEAFY)
		put(group, "vine", v.u + 0.9, v.u + 1.7, v.y + 2 - long * 0.8, v.y + 2.1, 0.1, 0.55, LEAF, LEAFY)
	end

	-- Water falling from one roof to the next, with a basin that catches it.
	for index, fall in { { steps[2], "+x", 93, 123, -14 }, { steps[3], "+z", 130, 161, 8 } } do
		local frame = Common.face(k, fall[1] :: any, fall[2] :: string)
		local low, top, u = fall[3] :: number, fall[4] :: number, fall[5] :: number
		local put = Common.put(k, frame)
		put("Water", "spout", u - 7, u + 7, top, top + 1.6, -1, 3, CAP, Common.STONE)
		for _, e in { -6.6, 5.6 } do
			put("Water", "channel", u + e, u + e + 1, low, top, 0.2, 2.2, STONE2, Common.STONE)
		end
		put("Water", "basin", u - 8, u + 8, low - 5, low - 0.6, 0.2, 6, CAP, Common.STONE)
		put("Water", "basin water", u - 7, u + 7, low - 0.6, low, 0.8, 5.4, { 120, 196, 204 }, {
			material = "Glass",
			solid = false,
			clear = 0.2,
		})
		Common.sheet(
			k,
			`Brisk water {index}`,
			frame,
			u - 5.6,
			u + 5.6,
			low,
			top,
			2,
			-0.45,
			{ 150, 208, 222 },
			{ { 244, 252, 255 }, { 196, 236, 244 }, { 255, 255, 255 } },
			0.25
		)
		local foam =
			put("Water", "foam", u - 4.5, u + 4.5, low, low + 0.6, 1, 3.6, { 240, 248, 250 }, Common.SMOOTH)
		local r = k.r
		k.effect(foam, "ParticleEmitter", {
			Name = "spray",
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Rate = 10,
			Lifetime = r.NumberRange.new(1.2, 2),
			Speed = r.NumberRange.new(3, 6),
			SpreadAngle = r.Vector2.new(50, 50),
			Acceleration = r.Vector3.new(0, -6, 0),
			LightInfluence = 0.6,
			Color = r.ColorSequence.new(k.C.fromRGB(235, 248, 252)),
			Size = r.NumberSequence.new({
				r.NumberSequenceKeypoint.new(0, 1.5),
				r.NumberSequenceKeypoint.new(1, 5),
			}),
			Transparency = r.NumberSequence.new({
				r.NumberSequenceKeypoint.new(0, 0.45),
				r.NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end

	-- Five sails of slats on the top roof. The wind runs along them from one to the next.
	k.box("BRISK", "sail deck", cx - 19, 226.6, cz - 20, cx + 29, 231, cz + 14, TIMBER, FAR)
	k.box("BRISK", "sail hub", cx + 1, 231, cz - 7, cx + 9, 240, cz + 1, CAP, FAR)
	local hub = CF.new(cx + 5, 231, cz - 3)
	for i = 0, 4 do
		local high = 36 + i * 4.5
		local foot = hub * CF.Angles(0, rad(i * 72 + 18), 0) * CF.new(0, 0, 6)
		local sail = k.mover(
			`Brisk sail {i + 1}`,
			foot,
			{ { "sway", Degrees = 8, Seconds = 11 } },
			{ range = 1600, far = true, phase = i * 1.1 }
		)
		k.part(sail, "mast", { 1.8, high, 1.8 }, foot * CF.new(0, high / 2, 0), TIMBER, Common.METAL)
		local slats = math.floor((high - 8) / 4.2)
		for j = 0, slats - 1 do
			local up = j / math.max(1, slats - 1)
			local long = 24 * (1 - up ^ 1.6) + 3
			k.part(
				sail,
				"sail slat",
				{ 0.9, 3.5, long },
				foot * CF.new(0, 9 + j * 4.2, long / 2 + 0.9),
				if j % 3 == 2 then c.glow else SAIL,
				{ material = if j % 3 == 2 then "Neon" else "SmoothPlastic", solid = false }
			)
		end
		k.part(sail, "sail tip", { 2.4, 2.4, 2.4 }, foot * CF.new(0, high + 1, 0), c.glow, Common.LINE)
	end
	for _, side in { "+x", "-x" } do
		Common.emblem(k, (Common.face(k, steps[5], side)), 214, 1.8, {
			"....#....",
			"...##....",
			"..###.#..",
			".####.##.",
			"#####.###",
			".........",
			".#######.",
		}, c.glow)
	end

	-- Foot: three rough courses of stone, roots that creep down, lamps in the joints.
	local base = steps[1]
	for side, name in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, base, name)
		local put = Common.put(k, frame)
		for course = 0, 2 do
			local u = -half - side * 0.03
			local i = 0
			while u < half - 2 do
				i += 1
				local long = math.min(half - u, 7 + dice(side, course, i) * 9)
				local out = 0.63 + side * 0.07 + dice(side, i, course + 4) * 2.2 - course * 0.3
				put(
					"Foot",
					"rough stone",
					u + 0.2,
					u + long - 0.2,
					54.2 + course * 3.6 + side * 0.03,
					57.5 + course * 3.6 + dice(i, course, side) * 0.04 - side * 0.07,
					-0.4,
					math.max(0.3, out),
					if (i + course) % 2 == 0 then STONE2 else { 156, 134, 106 },
					Common.STONE
				)
				u += long
			end
		end
		for r = -1, 1, 2 do
			local u = r * (half - 9)
			local y = 74
			for step = 0, 5 do
				local sway = r * step * 1.3 + (dice(side, step, r) - 0.5) * 2
				put(
					"Foot",
					"root",
					u + sway - 0.9,
					u + sway + 0.9,
					y - 4,
					y + 0.6,
					0.4 + step * 0.06,
					2.9 + step * 0.12,
					BARK,
					Common.STONE
				)
				y -= 3.4
			end
			put("Foot", "root tuft", u - 3, u + 3, 73, 76, 0.3, 2.4, LEAF, LEAFY)
		end
		if side <= 2 then
			Common.lamp(k, frame, 0, 65.6, 0.6, c.glow, c.light, 36, 1.2)
		end
	end
	Common.lamp(k, (Common.face(k, steps[3], "-z")), 0, 125, 0, c.glow, c.light, 40, 1.2)
	Common.lamp(k, (Common.face(k, steps[2], "+x")), 14, 87, 0, c.glow, c.light, 40, 1.2)

	-- Lobby: timber boards that step up like a stair, stone below them, plants climbing between.
	local core = { cx - 28, cz - 22, cx + 28, cz + 22 }
	for side, name in { "+z", "-z" } do
		local frame = Common.face(k, core, name)
		local put = Common.put(k, frame)
		for i = 0, 7 do
			local u = -28 + i * 7
			local high = 32 + (if side == 1 then i else 7 - i) * 2.7
			put(
				"Lobby",
				"stone step",
				u + 0.15,
				u + 6.85,
				28.2,
				high,
				0,
				0.55,
				if i % 2 == 0 then STONE else STONE2,
				Common.STONE
			)
			for slat = 0, 4 do
				put(
					"Lobby",
					"timber",
					u + 0.3 + slat * 1.35,
					u + 1.2 + slat * 1.35,
					high,
					53.8,
					0,
					0.3,
					TIMBER,
					Common.STONE
				)
			end
			if i % 3 == 1 then
				for step = 0, 6 do
					local at = u + 3 + (if step % 2 == 0 then 0 else 1.2)
					put(
						"Lobby",
						"climber",
						at - 1.2 - side * 0.04,
						at + 1.2 - side * 0.04,
						29 + step * 3.3,
						32.6 + step * 3.3,
						0.3 + (step % 2) * 0.03,
						0.6 - (step % 2) * 0.03,
						if step % 2 == 0 then LEAF else LEAF2,
						LEAFY
					)
				end
			end
		end
		Common.lamp(k, frame, 0, 52, 0.4, c.glow, c.light, 24, 0.7)
	end
	-- The street wall outside: boards that rise towards the door from both sides, with plants climbing.
	local front = if cz < 0 then "-z" else "+z"
	local frame = Common.face(k, t.box, front)
	local put = Common.put(k, frame)
	for _, e in { -1, 1 } do
		for i = 0, 4 do
			local a, z = e * (12 + i * 6.4), e * (18.2 + i * 6.4)
			local u0, u1 = math.min(a, z), math.max(a, z)
			local high = 45 - i * 2.8
			put(
				"Lobby",
				"stone step",
				u0 + 0.15,
				u1 - 0.15,
				28.2,
				high,
				0,
				0.55,
				if i % 2 == 0 then STONE2 else STONE,
				Common.STONE
			)
			for slat = 0, 3 do
				put(
					"Lobby",
					"timber",
					u0 + 0.5 + slat * 1.5,
					u0 + 1.4 + slat * 1.5,
					high,
					53.8,
					0,
					0.3,
					TIMBER,
					Common.STONE
				)
			end
			if i % 2 == 0 then
				for n = 0, 6 do
					local at = u0 + 2.6 + (if n % 2 == 0 then 0 else 1.2)
					put(
						"Lobby",
						"climber",
						at - 1.3,
						at + 1.3,
						28.6 + n * 3.4,
						32.2 + n * 3.4,
						0.35 + (n % 2) * 0.03,
						0.6 - (n % 2) * 0.03,
						if n % 2 == 0 then LEAF else LEAF2,
						LEAFY
					)
				end
			end
		end
	end
	put("Lobby", "door head", -12, 12, 42.4, 45, 0, 0.6, TIMBER, Common.STONE)
	put("Lobby", "door garden", -11, 11, 45, 47.4, 0, 0.6, LEAF, LEAFY)
	put("Lobby", "door light", -11.5, 11.5, 42.1, 42.4, 0, 0.6, c.glow, Common.LINE)
end
