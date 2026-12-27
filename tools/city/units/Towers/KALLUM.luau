--!strict
-- KALLUM, south-east: a rust-red lattice round a slim blue-grey core. I-beams with plates and bolts, floors with
-- machines and fans, a slewing crane with a load on its hook, an outside hoist, crossed struts on big bolts below.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local RUST = { 156, 68, 44 }
local RUST2 = { 122, 52, 36 }
local PLATE = { 92, 44, 34 }
local BOLT = { 208, 190, 170 }
local CORE = { 62, 74, 86 }
local GLASS = { 96, 124, 144 }
local STEEL = { 70, 70, 74 }
local ORANGE = { 255, 150, 70 }
local COOL = { 206, 224, 232 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = Palette.towers.KALLUM
	local CF, V, rad, dice = k.CF, k.V, math.rad, Common.dice
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local FAR, FARLINE = Common.FAR_METAL, Common.FAR_LINE
	local centre = CF.new(cx, 0, cz)
	Common.footLight(k, t, c.glow)

	local HALF, LOW, TOP, TIERS = 41, 54, 276, 5
	local TIER = (TOP - LOW) / TIERS
	local function level(i: number): number
		return LOW + i * TIER + (if i == 0 then 14 elseif i == TIERS then -3 else 0)
	end

	-- Core: glass between steel mullions, a floor plate every 12, windows in runs.
	local core = { cx - 20, cz - 20, cx + 20, cz + 20 }
	k.box("KALLUM", "core", core[1], LOW, core[2], core[3], TOP, core[4], CORE, FAR)
	for y = 66, TOP - 12, 12 do
		k.box("KALLUM", "floor plate", cx - 22, y, cz - 22, cx + 22, y + 1.4, cz + 22, STEEL, FAR)
	end
	for _, side in { "+x", "-x", "+z", "-z" } do
		local frame = Common.face(k, core, side)
		local put = Common.put(k, frame)
		for u = -20, 20, 8 do
			put(
				"Core",
				"mullion",
				math.max(-20.4, u - 0.5),
				math.min(20.4, u + 0.5),
				LOW,
				TOP,
				0,
				0.9,
				STEEL,
				Common.METAL
			)
		end
		for floor = 0, 17 do
			local y = 55.4 + floor * 12
			if y > TOP - 10 then
				break
			end
			local first = math.floor(dice(floor, #side + side:byte(2), 1) * 4)
			local long = 1 + math.floor(dice(floor, side:byte(2), 2) * 3)
			local roll = dice(floor, side:byte(1) + side:byte(2), 3)
			for bay = 0, 4 do
				local lit = bay >= first and bay < first + long and roll < 0.7
				put(
					"Core",
					if lit then "window" else "glass",
					-19.3 + bay * 8,
					-12.7 + bay * 8,
					y + 1.2,
					y + 8.6,
					0,
					0.2,
					if lit then (if roll < 0.3 then ORANGE else COOL) else GLASS,
					Common.SMOOTH
				)
			end
		end
	end

	-- Legs: I-beams, two flanges and a web.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = cx + sx * HALF, cz + sz * HALF
			k.box("KALLUM", "leg web", x - 1, LOW + 2, z - 3.2, x + 1, TOP + 2, z + 3.2, RUST2, FAR)
			for _, face in { -1, 1 } do
				k.box(
					"KALLUM",
					"leg flange",
					x - 4,
					LOW + 2,
					z + face * 3.2,
					x + 4,
					TOP + 2,
					z + face * 4.6,
					RUST,
					FAR
				)
			end
			k.box("KALLUM", "base plate", x - 7, LOW, z - 7, x + 7, LOW + 2, z + 7, PLATE, Common.METAL)
			for _, bx in { -5.6, 5.6 } do
				for _, bz in { -5.6, 5.6 } do
					k.box(
						"Bolts",
						"bolt",
						x + bx - 1,
						LOW + 2,
						z + bz - 1,
						x + bx + 1,
						LOW + 3.6,
						z + bz + 1,
						BOLT,
						Common.METAL
					)
				end
			end
		end
	end

	-- A slanted I-beam in the plane of a face, from (u0, y0) to (u1, y1).
	local function strut(frame, name, u0, y0, u1, y1, thick, d, options)
		local a, b = V.new(u0, y0, d), V.new(u1, y1, d)
		local long = (b - a).Magnitude
		local cf = frame * CF.new((a + b) / 2) * CF.Angles(0, 0, math.atan2(y1 - y0, u1 - u0))
		k.part("KALLUM", name, { long, thick, 1 }, cf, RUST, options)
		k.part("KALLUM", name, { long, 1, thick }, cf * CF.new(0, -thick / 2 - 0.5, 0), RUST2, options)
	end

	for side = 0, 3 do
		local frame = centre * CF.Angles(0, rad(side * 90), 0) * CF.new(0, 0, HALF)
		local put = Common.put(k, frame)
		for i = 0, TIERS do
			local y = level(i)
			put("KALLUM", "ring web", -37, 37, y - 2.6, y + 2.6, -0.8, 0.8, RUST2, FAR)
			put("KALLUM", "ring flange", -37, 37, y + 2.6, y + 3.8, -2.4, 2.4, RUST, FAR)
			put("KALLUM", "ring flange", -37, 37, y - 3.8, y - 2.6, -2.4, 2.4, RUST, FAR)
			for _, end_ in { -1, 1 } do
				local u = end_ * 36
				put("Plates", "gusset", u - 5, u + 5, y - 7, y + 7, 2.6, 3.4, PLATE, Common.METAL)
				for _, bu in { -2.8, 2.8 } do
					for _, by in { -4.6, 0, 4.6 } do
						put(
							"Plates",
							"bolt",
							u + bu - 0.7,
							u + bu + 0.7,
							y + by - 0.7,
							y + by + 0.7,
							3.4,
							4.2,
							BOLT,
							Common.METAL
						)
					end
				end
			end
		end
		for i = 0, TIERS - 1 do
			local y0, y1 = level(i) + 4, level(i + 1) - 4
			strut(frame, "brace", -36, y0, 36, y1, 3, 0.9, FAR)
			strut(frame, "brace", -36, y1, 36, y0, 3, -0.9, FAR)
			local mid = (y0 + y1) / 2
			put("Plates", "cross plate", -4.5, 4.5, mid - 4.5, mid + 4.5, 2.4, 3, PLATE, Common.METAL)
			for _, bu in { -2.6, 2.6 } do
				for _, by in { -2.6, 2.6 } do
					put(
						"Plates",
						"bolt",
						bu - 0.7,
						bu + 0.7,
						mid + by - 0.7,
						mid + by + 0.7,
						3,
						3.8,
						BOLT,
						Common.METAL
					)
				end
			end
		end
		-- The crossed struts of the foot, heavier than the rest.
		for _, end_ in { -1, 1 } do
			strut(
				frame,
				"foot strut",
				end_ * 40,
				LOW + 3,
				end_ * 14,
				level(0) - 4,
				4.4,
				2.6 + end_ * 0.2,
				Common.METAL
			)
			strut(
				frame,
				"foot strut",
				end_ * 14,
				LOW + 3,
				end_ * 40,
				level(0) - 4,
				4.4,
				1 + end_ * 0.2,
				Common.METAL
			)
			put(
				"KALLUM",
				"strut shoe",
				end_ * 14 - 3,
				end_ * 14 + 3,
				LOW,
				LOW + 3,
				-1,
				5,
				PLATE,
				Common.METAL
			)
			for _, bu in { -1.8, 1.8 } do
				put(
					"Bolts",
					"bolt",
					end_ * 14 + bu - 0.9,
					end_ * 14 + bu + 0.9,
					LOW + 1,
					LOW + 2.6,
					5,
					6.2,
					BOLT,
					Common.METAL
				)
			end
		end
	end

	-- Machine floors: a deck between core and cage with rails, tanks, cabinets and pipes.
	for n, floor in { 66, 114, 162, 210 } do
		local y = floor + 1.4
		for side = 0, 3 do
			local frame = centre * CF.Angles(0, rad(side * 90), 0) * CF.new(0, 0, 20)
			local put = Common.put(k, frame)
			put("Floors", "deck", -20, 20, y - 2.8, y - 1.6, 2, 14, STEEL, Common.METAL)
			put("Floors", "rail", -30, 30, y + 2.4, y + 2.9, 13.4 + side * 0.02, 13.9, BOLT, Common.METAL)
			for u = -28, 28, 8 do
				put(
					"Floors",
					"rail post",
					u - 0.25,
					u + 0.25,
					y - 1.6,
					y + 2.4,
					13.4,
					13.9,
					BOLT,
					Common.METAL
				)
			end
			local roll = dice(n, side, 5)
			local u = -17 + math.floor(roll * 3) * 3
			-- A tank, a cabinet with a lit slit and two pipes, in another order on every floor.
			put("Machines", "tank", u, u + 7, y - 1.6, y + 4.6, 3, 10, { 112, 118, 122 }, Common.METAL)
			put("Machines", "tank band", u - 0.3, u + 7.3, y + 0.6, y + 1.6, 2.7, 10.3, RUST, Common.METAL)
			put("Machines", "tank cap", u + 1.5, u + 5.5, y + 4.6, y + 6.2, 4.5, 8.5, STEEL, Common.METAL)
			put("Machines", "cabinet", -u - 10, -u - 2, y - 1.6, y + 3.8, 3, 7, PLATE, Common.METAL)
			put("Machines", "cabinet light", -u - 9, -u - 3, y + 2, y + 2.7, 7, 7.25, ORANGE, Common.LINE)
			put("Machines", "pipe", -20, 20, y + 6.4, y + 7.6, 2.4 + side * 0.03, 3.6, BOLT, Common.METAL)
			put("Machines", "pipe", u + 3, u + 4.2, y + 6.2, y + 10.6, 3.4, 4.6, BOLT, Common.METAL)
		end
	end

	-- Fans on the faces that look at the plaza and at the street.
	for index, fan in { { "-z", -9, 133.2 }, { "-x", 9, 181.2 }, { "+z", -12, 181.2 }, { "-z", 9, 229.2 } } do
		local side, u, y = fan[1] :: string, fan[2] :: number, fan[3] :: number
		local frame = Common.face(k, core, side)
		local put = Common.put(k, frame)
		put("Fans", "fan house", u - 7, u + 7, y - 7, y + 7, 0.9, 1.6, STEEL, Common.METAL)
		for _, e in { -1, 1 } do
			put(
				"Fans",
				"fan rim",
				u - 7,
				u + 7,
				y + e * 6.2 - 0.8,
				y + e * 6.2 + 0.8,
				1.6,
				4,
				RUST,
				Common.METAL
			)
			put(
				"Fans",
				"fan rim",
				u + e * 6.2 - 0.8,
				u + e * 6.2 + 0.8,
				y - 5.4,
				y + 5.4,
				1.6,
				4.02,
				RUST,
				Common.METAL
			)
		end
		local pivot = frame * CF.new(u, y, 2.8) * CF.Angles(rad(90), 0, 0)
		local blades = k.mover(
			`Kallum fan {index}`,
			pivot,
			{ { "spin", Seconds = 1.6 + index * 0.35 } },
			{ range = 420 }
		)
		for blade = 0, 3 do
			local cf = pivot * CF.Angles(0, rad(blade * 90), 0) * CF.new(2.9, 0, 0)
			k.part(blades, "blade", { 4.6, 0.3, 2.2 }, cf, BOLT, Common.METAL)
		end
		k.part(blades, "hub", { 2, 0.9, 2 }, pivot, ORANGE, Common.METAL)
	end

	-- Steam at two levels.
	for index, at in { { cx - 12, 120, cz - 31 }, { cx - 31, 216, cz + 8 } } do
		k.box(
			"Machines",
			"steam pipe",
			at[1] - 1.2,
			at[2] - 6,
			at[3] - 1.2,
			at[1] + 1.2,
			at[2],
			at[3] + 1.2,
			BOLT,
			Common.METAL
		)
		local mouth = k.box(
			"Machines",
			"steam mouth",
			at[1] - 1.8,
			at[2],
			at[3] - 1.8,
			at[1] + 1.8,
			at[2] + 0.8,
			at[3] + 1.8,
			STEEL,
			Common.METAL
		)
		local r = k.r
		k.effect(mouth, "ParticleEmitter", {
			Name = `steam {index}`,
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Rate = 7,
			Lifetime = r.NumberRange.new(4, 6),
			Speed = r.NumberRange.new(3, 5),
			SpreadAngle = r.Vector2.new(14, 14),
			LightEmission = 0.25,
			LightInfluence = 0.8,
			Color = r.ColorSequence.new(k.C.fromRGB(226, 226, 230)),
			Size = r.NumberSequence.new({
				r.NumberSequenceKeypoint.new(0, 3),
				r.NumberSequenceKeypoint.new(1, 14),
			}),
			Transparency = r.NumberSequence.new({
				r.NumberSequenceKeypoint.new(0, 0.5),
				r.NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end

	-- The outside hoist on the south face: guide mast, ties and a car that rides it.
	do
		local frame = centre * CF.new(0, 0, HALF)
		local put = Common.put(k, frame)
		for _, u in { 16, 24 } do
			put("KALLUM", "hoist mast", u - 0.5, u + 0.5, LOW + 2, TOP + 8, 5, 6, BOLT, Common.METAL)
		end
		for y = LOW + 8, TOP, 10 do
			put("Hoist", "hoist rung", 16.5, 23.5, y, y + 0.5, 5.2, 5.8, STEEL, Common.METAL)
		end
		for i = 0, TIERS do
			put(
				"Hoist",
				"hoist tie",
				19.5,
				20.5,
				level(i) - 0.5,
				level(i) + 0.5,
				2.4,
				5.2,
				STEEL,
				Common.METAL
			)
		end
		local car = k.mover(
			"Kallum hoist",
			frame * CF.new(20, 57, 9),
			{ { "lift", Studs = 208, Seconds = 24, Wait = 4 } },
			Common.SEEN
		)
		put(car, "car floor", 14.5, 25.5, 56, 57.4, 6.2, 12.6, PLATE, Common.METAL)
		put(car, "car roof", 14.5, 25.5, 66, 67.4, 6.2, 12.6, PLATE, Common.METAL)
		put(car, "car wall", 15, 25, 57.4, 60.6, 11.4, 12.2, ORANGE, Common.METAL)
		for _, u in { 15, 24.2 } do
			put(car, "car post", u, u + 0.8, 57.4, 66, 6.4, 7.2, BOLT, Common.METAL)
			put(car, "car post", u, u + 0.8, 60.6, 66, 11.4, 12.2, BOLT, Common.METAL)
		end
		k.light(put(car, "car lamp", 18, 22, 65.4, 66, 8, 10, ORANGE, Common.LINE), c.light, 34, 1.4)
	end

	-- Roof deck and the crane: a lattice mast, and a jib that turns with cab, counterweight, trolley and load.
	k.box("KALLUM", "roof deck", cx - 30, TOP, cz - 30, cx + 30, TOP + 2.4, cz + 30, PLATE, FAR)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = cx + sx * 4.5, cz + sz * 4.5
			k.box("KALLUM", "crane leg", x - 0.9, TOP + 2.4, z - 0.9, x + 0.9, 314, z + 0.9, RUST, FAR)
		end
	end
	for side = 0, 3 do
		local frame = centre * CF.Angles(0, rad(side * 90), 0) * CF.new(0, 0, 4.5)
		for s = 0, 3 do
			local y = TOP + 3 + s * 9
			local way = if s % 2 == 0 then 1 else -1
			strut(frame, "crane brace", -4 * way, y, 4 * way, y + 8, 0.9, side * 0.03, FAR)
		end
	end
	k.box("KALLUM", "turntable", cx - 7, 314, cz - 7, cx + 7, 316.6, cz + 7, STEEL, FAR)
	local crane = k.mover("Kallum crane", CF.new(cx, 318, cz), { { "spin", Seconds = 110 } }, Common.SEEN)
	local function jib(name, x0, y0, z0, x1, y1, z1, rgb, options)
		return k.box(crane, name, cx + x0, y0, cz + z0, cx + x1, y1, cz + z1, rgb, options or Common.METAL)
	end
	for _, z in { -3.4, 3.4 } do
		jib("jib chord", -30, 317, z - 0.7, 78, 318.4, z + 0.7, RUST)
	end
	jib("jib chord", -2, 325, -0.7, 76, 326.4, 0.7, RUST)
	for i = 0, 8 do
		local x = 6 + i * 8
		for _, z in { -3.4, 3.4 } do
			local a, b = V.new(cx + x, 318.4, cz + z), V.new(cx + x + 4, 325.2, cz + z * 0.1)
			local e = V.new(cx + x + 8, 318.4, cz + z)
			k.part(
				crane,
				"jib brace",
				{ 0.6, 0.6, (b - a).Magnitude },
				CF.lookAt((a + b) / 2, b),
				RUST2,
				Common.METAL
			)
			k.part(
				crane,
				"jib brace",
				{ 0.6, 0.6, (e - b).Magnitude },
				CF.lookAt((b + e) / 2, e),
				RUST2,
				Common.METAL
			)
		end
	end
	jib("counter deck", -32, 316.6, -4.6, -6, 317, 4.6, STEEL)
	for i = 0, 2 do
		jib(
			"counterweight",
			-32 + i * 4.4,
			308,
			-6,
			-28.4 + i * 4.4,
			316.6,
			6,
			if i == 1 then PLATE else STEEL
		)
	end
	jib("slew box", -6, 316.6, -5.6, 6, 320, 5.6, RUST)
	jib("tower head", -1, 320, -1, 1, 340, 1, RUST)
	for _, tie in { { 46, 326.4 }, { -28, 318.4 } } do
		local a, b = V.new(cx, 339.4, cz), V.new(cx + tie[1], tie[2], cz)
		k.part(
			crane,
			"tie rod",
			{ 0.5, 0.5, (b - a).Magnitude },
			CF.lookAt((a + b) / 2, b),
			BOLT,
			Common.METAL
		)
	end
	jib("cab floor", 10, 310.4, 4, 19, 311.4, 11, PLATE)
	jib(
		"cab glass",
		10.4,
		311.4,
		4.4,
		18.6,
		315.4,
		10.6,
		COOL,
		{ material = "Glass", solid = false, clear = 0.25 }
	)
	jib("cab roof", 9.6, 315.4, 3.6, 19.4, 316.8, 11.4, ORANGE)
	jib("trolley", 56, 315, -4.2, 64, 317, 4.2, STEEL)
	for _, z in { -2, 2 } do
		jib("cable", 59.7, 306, z - 0.25, 60.3, 315, z + 0.25, STEEL)
	end
	jib("hook block", 57.6, 302.6, -2.6, 62.4, 306, 2.6, ORANGE)
	jib("hook", 59.2, 299.6, -0.8, 60.8, 302.6, 0.8, BOLT)
	jib("sling", 51, 299, -0.3, 69, 299.6, 0.3, BOLT)
	jib("load", 50, 289, -5.5, 70, 299, 5.5, RUST)
	for x = 53, 67, 4.6 do
		jib("load rib", x - 0.4, 289.3, -5.9, x + 0.4, 298.7, 5.9, PLATE)
	end
	local tip = jib("jib lamp", 76.4, 315.4, -1.6, 79.4, 318.6, 1.6, c.glow, Common.LINE)
	k.light(tip, c.light, 40, 1.6)
	k.light(jib("cab lamp", 13, 314.6, 6, 16, 315.3, 9, ORANGE, Common.LINE), c.light, 24, 1)

	-- Red warning lamps on the four legs and a mark on the two faces that look at the plaza.
	for index, at in { { -HALF, -HALF }, { HALF, HALF } } do
		local x, z = cx + at[1], cz + at[2]
		local lamp = k.mover(
			`Kallum beacon {index}`,
			CF.new(x, TOP + 4, z),
			{ { "pulse", Seconds = 2.2, Dim = 0.1 } },
			{ range = 1600, far = true, phase = index * 1.1 }
		)
		k.box(lamp, "beacon", x - 1.6, TOP + 2, z - 1.6, x + 1.6, TOP + 5.4, z + 1.6, c.glow, Common.LINE)
	end
	for _, side in { "-z", "-x" } do
		local frame = centre * Common.yaw(k, side) * CF.new(0, 0, HALF + 4.6)
		Common.emblem(k, frame, level(4), 2.4, {
			"..###..",
			".#####.",
			"###.###",
			"##...##",
			"###.###",
			".#####.",
			"..###..",
		}, c.glow)
	end
	for _, side in { "-z", "+z" } do
		Common.lamp(k, centre * Common.yaw(k, side) * CF.new(0, 0, 30), 0, 53.2, 0, ORANGE, c.light, 30, 1)
	end

	-- Lobby: open steel over the core, chains that hang, orange lines on the floor.
	local lobby = { cx - 28, cz - 22, cx + 28, cz + 22 }
	local front = if cz < 0 then "-z" else "+z"
	for _, at in { { lobby, "+z" }, { lobby, "-z" }, { t.box, front } } do
		local side = at[2] :: string
		local frame = Common.face(k, at[1] :: any, side)
		local put = Common.put(k, frame)
		local street = at[1] == t.box
		local reach = if street then 42 else 28
		local step = if street then 14 else 13
		for n = -(if street then 3 else 2), (if street then 3 else 2) do
			local u = n * step
			if not (street and n == 0) then
				put("Lobby", "post", u - 0.8, u + 0.8, 28.2, 53.8, 0, 0.55, RUST, Common.METAL)
			end
		end
		for _, y in { 28.6, 40, 52 } do
			if street and y < 43 then
				put("Lobby", "beam", -reach, -13, y, y + 1.2, 0, 0.47, RUST2, Common.METAL)
				put("Lobby", "beam", 13, reach, y, y + 1.2, 0, 0.47, RUST2, Common.METAL)
			else
				put("Lobby", "beam", -reach, reach, y, y + 1.2, 0, 0.47, RUST2, Common.METAL)
			end
		end
		for _, u in (if street then { -35, -21, 21, 35 } else { -19.5, -6.5, 6.5, 19.5 }) do
			local low = 34 + dice(u, #side, 2) * 8
			local y = 52
			local turn = false
			while y > low do
				turn = not turn
				local half = if turn then 0.5 else 0.15
				put("Lobby", "chain link", u - half, u + half, y - 1.5, y, 0.1, 0.5, BOLT, Common.METAL)
				y -= 1.25
			end
			put("Lobby", "chain hook", u - 0.8, u + 0.8, y - 1.2, y, 0.05, 0.55, ORANGE, Common.METAL)
		end
		for i, u in (if street then { -12, 12 } else { -18, 0, 18 }) do
			put("Lobby", "floor line", u - 0.5, u + 0.5, 28.03, 28.2, 1, 9 - i % 2, ORANGE, Common.LINE)
		end
		put("Lobby", "floor line", -reach + 4, reach - 4, 28.02, 28.18, 0.7, 1.4, ORANGE, Common.LINE)
	end
end
