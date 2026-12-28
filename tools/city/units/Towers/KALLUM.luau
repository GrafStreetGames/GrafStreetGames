--!strict
-- KALLUM, south-east: the family tower in red-orange. A slewing crane on top, an outside hoist, fans and steam.
local Common = require("./common")
local Family = require("./family")
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Marks = require("./marks")
local Palette = require("../../palette")
local Signs = require("./signs")
local RUST = { 126, 60, 42 }
local RUST2 = { 122, 52, 36 }
local PLATE = { 56, 44, 44 }
local BOLT = { 208, 190, 170 }
local STEEL = { 70, 70, 74 }
local ORANGE = { 255, 150, 70 }
local COOL = { 206, 224, 232 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = Palette.towers.KALLUM
	local CF, V, rad = k.CF, k.V, math.rad
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local FAR = Common.FAR_METAL
	local centre = CF.new(cx, 0, cz)
	local HALF, TOP = 32, 332
	local UPBY = TOP - 276 -- the crane was drawn for a roof at 276
	local MARK = Marks.KALLUM
	Family.build(k, t, c.glow, MARK)
	local core = Family.shaftRect(t)
	-- Steps back twice towards the plaza and the sides; the face of the hoist stays one line.
	local stages = {
		{ top = 196, inset = { 0, 0, 0, 0 }, slot = true },
		{ top = 266, inset = { 5, 5, 5, 0 }, slot = true },
		{ top = TOP, inset = { 8, 11, 8, 0 } },
	}
	Family.stack(k, t, core, stages, c.glow, 4, "-x")
	local function faceAt(y: number): { number }
		for _, stage in stages do
			if y < stage.top then
				return Family.inset(core, stage.inset)
			end
		end
		return Family.inset(core, stages[#stages].inset)
	end
	-- A slanted I-beam in the plane of a face, from (u0, y0) to (u1, y1).
	local function strut(frame, name, u0, y0, u1, y1, thick, d, options)
		local a, b = V.new(u0, y0, d), V.new(u1, y1, d)
		local long = (b - a).Magnitude
		local cf = frame * CF.new((a + b) / 2) * CF.Angles(0, 0, math.atan2(y1 - y0, u1 - u0))
		k.part("KALLUM", name, { long, thick, 1 }, cf, RUST, options)
		k.part("KALLUM", name, { long, 1, thick }, cf * CF.new(0, -thick / 2 - 0.5, 0), RUST2, options)
	end

	-- Fans on the faces that look at the plaza and at the street.
	for index, fan in { { "+x", -9, 143.2 }, { "-x", 14, 214 }, { "+z", -12, 214.2 }, { "+x", 9, 289.2 } } do
		local side, u, y = fan[1] :: string, fan[2] :: number, fan[3] :: number
		local frame = Common.face(k, faceAt(y), side)
		local put = Common.put(k, frame)
		put("Fans", "fan house", u - 7, u + 7, y - 7, y + 7, -0.1, 1.6, STEEL, Common.METAL)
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
	for index, at in { { cx - 12, 120, cz - 33 }, { cx - 28, 236, cz + 8 } } do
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
			put("KALLUM", "hoist mast", u - 0.5, u + 0.5, 90, TOP + 8, 5, 6, BOLT, Common.METAL)
		end
		for y = 94, TOP, 10 do
			put("Hoist", "hoist rung", 16.5, 23.5, y, y + 0.5, 5.2, 5.8, STEEL, Common.METAL)
		end
		for y = 104, TOP - 10, 40 do -- on the heights of rungs, so that they hold the hoist
			put("Hoist", "hoist tie", 19.5, 20.5, y - 0.56, y + 0.56, -4.6, 5.2, STEEL, Common.METAL)
		end
		local car = k.mover(
			"Kallum hoist",
			frame * CF.new(20, 93, 9),
			{ { "lift", Studs = 228, Seconds = 30, Wait = 4 } },
			Common.SEEN
		)
		put(car, "car floor", 14.5, 25.5, 92, 93.4, 6.2, 12.6, PLATE, Common.METAL)
		put(car, "car roof", 14.5, 25.5, 102, 103.4, 6.2, 12.6, PLATE, Common.METAL)
		put(car, "car wall", 15, 25, 93.4, 96.6, 11.4, 12.2, ORANGE, Common.METAL)
		for _, u in { 15, 24.2 } do
			put(car, "car post", u, u + 0.8, 93.4, 102, 6.4, 7.2, BOLT, Common.METAL)
			put(car, "car post", u, u + 0.8, 96.6, 102, 11.4, 12.2, BOLT, Common.METAL)
		end
		put(car, "car lamp", 18, 22, 101.4, 102, 8, 10, ORANGE, Common.LINE)
	end

	-- Roof deck and the crane: a lattice mast, and a jib that turns with cab, counterweight, trolley and load.
	k.box("KALLUM", "roof deck", cx - 23, TOP + 0.4, cz - 20, cx + 23, TOP + 2.4, cz + 30, PLATE, FAR)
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
	k.box("KALLUM", "turntable", cx - 7, 314 + UPBY, cz - 7, cx + 7, 316.6 + UPBY, cz + 7, STEEL, FAR)
	local crane =
		k.mover("Kallum crane", CF.new(cx, 318 + UPBY, cz), { { "spin", Seconds = 110 } }, Common.SEEN)
	local function jib(name, x0, y0, z0, x1, y1, z1, rgb, options)
		return k.box(
			crane,
			name,
			cx + x0,
			y0 + UPBY,
			cz + z0,
			cx + x1,
			y1 + UPBY,
			cz + z1,
			rgb,
			options or Common.METAL
		)
	end
	for _, z in { -3.4, 3.4 } do
		jib("jib chord", -30, 317, z - 0.7, 78, 318.4, z + 0.7, RUST)
	end
	jib("jib chord", -2, 325, -0.7, 76, 326.4, 0.7, RUST)
	for i = 0, 8 do
		local x = 6 + i * 8
		for _, z in { -3.4, 3.4 } do
			local a, b = V.new(cx + x, 318.4 + UPBY, cz + z), V.new(cx + x + 4, 325.2 + UPBY, cz + z * 0.1)
			local e = V.new(cx + x + 8, 318.4 + UPBY, cz + z)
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
		local a, b = V.new(cx, 339.4 + UPBY, cz), V.new(cx + tie[1], tie[2] + UPBY, cz)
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
	jib("jib lamp", 76.4, 315.4, -1.6, 79.4, 318.6, 1.6, c.glow, Common.LINE)
	jib("cab lamp", 13, 314.6, 6, 16, 315.3, 9, ORANGE, Common.LINE)

	-- Red warning lamps on the four legs and a mark on the two faces that look at the plaza.
	for index, at in { { -22, -20 }, { 22, 30 } } do
		local x, z = cx + at[1], cz + at[2]
		local lamp = k.mover(
			`Kallum beacon {index}`,
			CF.new(x, TOP + 4, z),
			{ { "pulse", Seconds = 2.2, Dim = 0.1 } },
			{ range = 1600, far = true, phase = index * 1.1 }
		)
		k.box(lamp, "beacon", x - 1.6, TOP + 2, z - 1.6, x + 1.6, TOP + 5.4, z + 1.6, c.glow, Common.LINE)
	end
	-- A lit edge under the roof, and the one picture sign, towards the north for the south tower.
	local top = faceAt(TOP - 1)
	for _, side in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, top, side)
		Common.put(k, frame)(
			"Marks",
			"crown line",
			-half + 4,
			half - 4,
			TOP - 2.2,
			TOP - 1.4,
			0.3,
			0.6,
			c.glow,
			Common.FAR_LINE
		)
	end
	Signs.build(k, (Common.face(k, faceAt(230), "-z")), t.name, 0, 200)
	-- A large picture sign over the lobby, on the front towards the plaza.
	do
		local b = t.box
		local at = { face = "-z" :: "-z", x = (b[1] + b[3]) / 2 + 24, y = Layout.UP + 21, z = b[2] - 1 }
		LiveSigns.place(k, "panel", at, { colour = "mint", wide = 18, high = 11, thick = 0.25 })
	end
end
