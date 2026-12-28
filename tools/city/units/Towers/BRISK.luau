--!strict
-- BRISK, south-west: the family tower in leaf green. Five slatted sails that lean one after another, falling water and
-- tanks and coolers on the roof terrace.
local Common = require("./common")
local Family = require("./family")
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Marks = require("./marks")
local Palette = require("../../palette")
local Signs = require("./signs")
local Tech = require("../../tech")
local STONE2 = { 58, 60, 62 }
local CAP = { 72, 74, 76 }
local TIMBER = { 70, 56, 44 }
local SAIL = { 104, 112, 104 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = table.clone(Palette.towers.BRISK)
	c.glow = { 92, 176, 66 }
	local CF, rad = k.CF, math.rad
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local FAR = Common.FAR_STONE
	local MARK = Marks.BRISK
	Family.build(k, t, c.glow, MARK)
	local core = Family.shaftRect(t)
	Family.stack(k, t, core, {
		{ top = 210, inset = { 0, 0, 0, 0 }, slot = true },
		{ top = 262, inset = { 0, 6, 0, 6 }, slot = true },
		{ top = 300, inset = { 5, 8.3, 0, 8.3 } },
	}, c.glow, 5, "+x")
	for n, x in { -49, 49 } do
		Tech.roof(k, cx + x - 6, Family.ROOF, cz - 30, cx + x + 6, cz + 28, n)
	end

	-- Water falling from one roof to the next, with a basin that catches it.
	for index, fall in { { core, "+x", 108, 177, -14 }, { core, "-x", 108, 205, 12 } } do
		local frame = Common.face(k, fall[1] :: any, fall[2] :: string)
		local low, top, u = fall[3] :: number, fall[4] :: number, fall[5] :: number
		local put = Common.put(k, frame)
		put("Water", "spout", u - 7, u + 7, top, top + 1.6, -1, 3, CAP, Common.STONE)
		for _, e in { -6.6, 5.6 } do
			put("Water", "channel", u + e, u + e + 1, low, top, -0.2, 2.2, STONE2, Common.STONE)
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
	k.box("BRISK", "sail deck", cx - 19, 299.7, cz - 20, cx + 26, 305, cz + 14, TIMBER, FAR)
	k.box("BRISK", "sail hub", cx + 1, 305, cz - 7, cx + 9, 314, cz + 1, CAP, FAR)
	local hub = CF.new(cx + 5, 305, cz - 3)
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
	-- A lit edge under the roof, and the one picture sign, towards the north for the south tower.
	local top = Family.inset(core, { 5, 8.3, 0, 8.3 })
	for _, side in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, top, side)
		Common.put(k, frame)(
			"Marks",
			"crown line",
			-half + 4,
			half - 4,
			297.8,
			298.6,
			0.3,
			0.6,
			c.glow,
			Common.FAR_LINE
		)
	end
	Signs.build(k, (Common.face(k, core, "-z")), t.name, 0, 140)
	Signs.front(k, core, t.name)
	-- A large picture sign over the lobby, on the front towards the plaza.
	do
		local b = t.box
		local at = { face = "-z" :: "-z", x = (b[1] + b[3]) / 2 + -24, y = Layout.UP + 22, z = b[2] - 1 }
		LiveSigns.place(k, "panel", at, { colour = "orange", wide = 24, high = 14, thick = 0.26 })
	end
end
