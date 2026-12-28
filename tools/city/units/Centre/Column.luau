--!strict
-- The column in the middle: one big dark block with a plain stepped foot, a cap, and on top two steps and the square
-- emitter of the holographic fish (src/client/HoloFish). It is whole and flat, with a deep groove under each cap that
-- holds one thin line of light running all round it.
-- It also calls the dressing of the sunken plaza and the two flights (Plaza.luau) and the light and steam under the
-- roof (Air.luau).
local Air = require("./Air")
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Palette = require("../../palette")
local Plaza = require("./Plaza")

local BODY = { 70, 78, 96 }
local BACK = { 27, 31, 42 } -- in the groove and on the upper step
local CAP = { 112, 120, 136 }
-- A light is a small bright core in a dim rim, set deep, so that it shows on the walls round it.
local RIM = { 34, 76, 88 }
local CORE = { 164, 222, 228 } -- pale: it only ever sits on a thin tube
local CAST = { 96, 206, 224 }
local BEAM = { 40, 150, 170 }

return function(k: Kit.Kit)
	local rad = math.rad
	local PLAZA, RING, UNDER = Layout.PLAZA, Layout.RING, Layout.UNDER
	local box, part, CF, V, I, r = k.box, k.part, k.CF, k.V, k.I, k.r
	local metal = { material = "Metal" }
	local rim = { material = "SmoothPlastic", solid = false, shadow = false }
	local function lit(p: any, role: string, at: number)
		p:AddTag("CityHologram")
		p:SetAttribute("Glow", role)
		p:SetAttribute("At", at % 1)
	end
	local function solid(name: string, half: number, y0: number, y1: number, rgb: { number })
		box("Column", name, -half, y0, -half, half, y1, half, rgb, metal)
	end

	-- The block is whole and flat; a deep groove under each cap holds one light that runs all round it.
	local from = PLAZA
	for _, groove in { { low = UNDER - 8.4, high = UNDER - 4 }, { low = RING + 16.8, high = RING + 21.2 } } do
		local mid = (groove.low + groove.high) / 2
		solid("column", 12, from, groove.low, BODY)
		solid("groove", 9.2, groove.low, groove.high, BACK)
		lit(box("Column", "light rim", -9.4, mid - 1.3, -9.4, 9.4, mid + 1.3, 9.4, RIM, rim), "band", 0)
		local core = box("Glow", "light", -9.45, mid - 0.1, -9.45, 9.45, mid + 0.1, 9.45, CORE, Palette.GLOW)
		lit(core, "band", 0)
		for _, face in { "Left", "Right", "Front", "Back" } do
			k.effect(core, "SurfaceLight", {
				Face = r.Enum.NormalId[face],
				Color = k.C.fromRGB(CAST[1], CAST[2], CAST[3]),
				Brightness = 2,
				Range = 6,
				Angle = 160,
				Shadows = false,
			})
		end
		solid("cap", 13.8, groove.high, groove.high + 3.2, CAP)
		from = groove.high + 3.2
	end
	-- Feet in two deep steps on the faces without gates.
	for _, side in { -1, 1 } do
		for _, base in { PLAZA, RING } do
			box("Column", "foot", side * 12, base - 0.1, -12, side * 14.6, base + 2, 12, CAP, metal)
			box("Column", "foot", side * 12, base + 2, -12, side * 13.3, base + 4.4, 12, BODY, metal)
		end
	end

	-- The sides without gates are bare at the point: one picture sign on each, and thin lines up the four corners.
	for _, side in { -1, 1 } do
		LiveSigns.place(k, "panel", {
			face = if side > 0 then "+x" else "-x",
			x = side * 12.55,
			y = PLAZA + 10.4,
			z = if side > 0 then 0.6 else -2,
		}, { colour = if side > 0 then "orange" else "cyanHot", wide = 16, high = 10, thick = 0.24 })
		for _, z in { -1, 1 } do
			box(
				"Column",
				"edge line",
				side * 11.95,
				PLAZA + 0.2,
				z * 11.95,
				side * 12.13,
				UNDER - 8.6,
				z * 12.13,
				{ 48, 164, 176 },
				Palette.GLOW
			)
		end
	end

	-- The projector: two more steps and a square emitter.
	local crown = RING + 24.4
	solid("projector", 9.5, crown, crown + 2.4, BODY)
	solid("projector", 6, crown + 2.4, 63.2, BACK)
	lit(box("Column", "emitter rim", -3.8, 63.2, -3.8, 3.8, 63.5, 3.8, RIM, rim), "emitter", 0)
	lit(box("Glow", "emitter", -1.8, 63.5, -1.8, 1.8, 63.8, 1.8, CORE, Palette.GLOW), "emitter", 0)

	-- The cone of light from the emitter up towards the little world.
	local beam = k.mover(
		"Beam",
		CF.new(0, 64, 0),
		{ { "pulse", Seconds = 6, Dim = 0.65 } },
		{ far = true, range = 700 }
	)
	local holder = part(
		beam,
		"beam holder",
		{ 1, 1, 1 },
		CF.new(0, 64, 0),
		BEAM,
		{ clear = 1, solid = false, shadow = false }
	)
	local function attach(y: number): any
		local a = I.new("Attachment")
		a.CFrame = CF.new(0, y, 0) * CF.Angles(0, 0, rad(90))
		a.Parent = holder
		return a
	end
	local low, high = attach(0), attach(40)
	for _, layer in { { 9, 34, 0.86 }, { 6, 22, 0.8 }, { 3, 9, 0.68 } } do
		k.effect(holder, "Beam", {
			Attachment0 = low,
			Attachment1 = high,
			Width0 = layer[1],
			Width1 = layer[2],
			FaceCamera = true,
			Segments = 1,
			LightEmission = 1,
			LightInfluence = 0,
			Color = r.ColorSequence.new(k.C.fromRGB(226, 232, 170)),
			Transparency = r.NumberSequence.new({
				r.NumberSequenceKeypoint.new(0, layer[3]),
				r.NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
	local lamp = part(
		"Glow",
		"projector lamp",
		{ 0.5, 0.5, 0.5 },
		CF.new(0, 66, 0),
		BEAM,
		{ clear = 1, solid = false, shadow = false }
	)
	k.light(lamp, { 120, 226, 240 }, 30, 1.2)

	Air(k)
	Plaza(k)
end
