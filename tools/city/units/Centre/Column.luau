--!strict
-- The column in the middle: one big dark block with a plain stepped foot, a cap, and on top two steps and the square
-- emitter of the holographic fish (src/client/HoloFish). Its two gate faces stay flat. Version.luau picks its shape.
-- It also calls the dressing of the sunken plaza and the two flights (Plaza.luau) and the light and steam under the
-- roof (Air.luau).
local Air = require("./Air")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Plaza = require("./Plaza")
local Version = require("./Version")

local BODY = { 70, 78, 96 }
local BACK = { 27, 31, 42 }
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

	-- A: the block is whole and flat; a deep groove under each cap holds one light that runs all round it.
	local function banded()
		local from = PLAZA
		for _, groove in
			{ { low = UNDER - 8.4, high = UNDER - 4 }, { low = RING + 16.8, high = RING + 21.2 } }
		do
			local mid = (groove.low + groove.high) / 2
			solid("column", 12, from, groove.low, BODY)
			solid("groove", 9.2, groove.low, groove.high, BACK)
			lit(box("Column", "light rim", -9.4, mid - 1.3, -9.4, 9.4, mid + 1.3, 9.4, RIM, rim), "band", 0)
			local core =
				box("Glow", "light", -9.55, mid - 0.1, -9.45, 9.45, mid + 0.1, 9.55, CORE, Palette.GLOW)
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
			from = groove.high
			solid("cap", 13.8, groove.high, groove.high + 3.2, CAP)
			from += 3.2
		end
		-- Feet in two deep steps on the faces without gates.
		for _, side in { -1, 1 } do
			for _, base in { PLAZA, RING } do
				box("Column", "foot", side * 12, base - 0.1, -12, side * 14.6, base + 2, 12, CAP, metal)
				box("Column", "foot", side * 12, base + 2, -12, side * 13.3, base + 4.4, 12, BODY, metal)
			end
		end
		return RING + 24.4
	end

	-- B: each face without gates is one thick frame round a deep recess with a few lights climbing it.
	local function framed()
		local recesses = {
			{ low = PLAZA + 4, high = UNDER - 7, lights = 4 },
			{ low = RING + 4, high = RING + 16, lights = 3 },
		}
		local top = RING + 19 -- the cap sits from here
		box("Column", "column", -9, PLAZA, -12, 9, top, 12, BODY, metal)
		for _, side in { -1, 1 } do
			local function slab(name: string, u0: number, u1: number, y0, y1, z0, z1, rgb, options)
				return box("Column", name, side * u0, y0, z0, side * u1, y1, z1, rgb, options)
			end
			for _, s in { -1, 1 } do
				slab("post", 9, 12, PLAZA, top, s * 8.5, s * 12, BODY, metal)
			end
			local from = PLAZA
			for _, recess in recesses do
				slab("frame", 9, 12, from, recess.low, -8.5, 8.5, BODY, metal)
				from = recess.high
				slab("recess", 9, 9.2, recess.low, recess.high, -8.5, 8.5, BACK, metal)
				-- A thin tube traces the mouth of the recess.
				for _, z in { -8.4, 8.4 } do
					slab("tube", 11.65, 11.85, recess.low, recess.high, z - 0.1, z + 0.1, CORE, Palette.GLOW)
				end
				for _, y in { recess.low + 0.08, recess.high - 0.08 } do
					slab("tube", 11.67, 11.87, y - 0.1, y + 0.1, -8.3, 8.3, CORE, Palette.GLOW)
				end
				local step = (recess.high - recess.low) / recess.lights
				local tall = math.min(step * 0.6, 4.6)
				for n = 1, recess.lights do
					local y = recess.low + (n - 0.5) * step
					local at = n / 5
					lit(slab("light rim", 9.2, 9.9, y - tall / 2, y + tall / 2, -5, 5, RIM, rim), "band", at)
					local core = slab("light", 9.9, 10.05, y - 0.1, y + 0.1, -3.4, 3.4, CORE, Palette.GLOW)
					lit(core, "band", at)
					if n == 2 then
						k.light(core, CAST, 11, 1.4)
					end
				end
			end
			slab("frame", 9, 12, from, top, -8.5, 8.5, BODY, metal)
			for _, base in { PLAZA, RING } do
				slab("foot", 12, 14.2, base - 0.1, base + 2, -12, 12, CAP, metal)
			end
		end
		solid("cap", 13.8, UNDER - 4, UNDER - 1, CAP)
		solid("cap", 13.8, top, top + 3, CAP)
		return top + 3
	end

	-- C: the block ends under the glass roof, which runs through the middle in a plain frame.
	local function open()
		local top = RING - 1.3
		solid("column", 12, PLAZA, top - 1.6, BODY)
		solid("cap", 13.8, top - 1.6, top, CAP)
		solid("cap", 13.8, UNDER - 4, UNDER - 1, CAP)
		for _, side in { -1, 1 } do
			for _, base in { PLAZA } do
				box("Column", "foot", side * 12, base - 0.1, -12, side * 14.2, base + 2, 12, CAP, metal)
			end
		end
		return top
	end

	local crown: number
	if Version == "C" then
		crown = open()
		-- The emitter, flat on the roof.
		solid("projector", 6, crown, RING + 1, BACK)
		solid("projector", 4.5, RING + 1, RING + 1.7, BODY)
		lit(box("Column", "emitter rim", -3, RING + 1.7, -3, 3, RING + 1.9, 3, RIM, rim), "emitter", 0)
		lit(
			box("Glow", "emitter", -1.4, RING + 1.9, -1.4, 1.4, RING + 2, 1.4, CORE, Palette.GLOW),
			"emitter",
			0
		)
	else
		crown = if Version == "A" then banded() else framed()
		solid("projector", 9.5, crown, crown + 2.4, BODY)
		solid("projector", 6, crown + 2.4, 63.2, BACK)
		lit(box("Column", "emitter rim", -3.8, 63.2, -3.8, 3.8, 63.5, 3.8, RIM, rim), "emitter", 0)
		lit(box("Glow", "emitter", -1.8, 63.5, -1.8, 1.8, 63.8, 1.8, CORE, Palette.GLOW), "emitter", 0)
	end
	-- Where the beam starts, how far it reaches and how wide its three layers are at the foot.
	local low_y = if Version == "C" then RING + 2 else 64
	local reach = 104 - low_y
	local thick = if Version == "C" then 0.5 else 1

	-- The cone of light from the emitter up towards the little world.
	local beam = k.mover(
		"Beam",
		CF.new(0, low_y, 0),
		{ { "pulse", Seconds = 6, Dim = 0.65 } },
		{ far = true, range = 700 }
	)
	local holder = part(
		beam,
		"beam holder",
		{ 1, 1, 1 },
		CF.new(0, low_y, 0),
		BEAM,
		{ clear = 1, solid = false, shadow = false }
	)
	local function attach(y: number): any
		local a = I.new("Attachment")
		a.CFrame = CF.new(0, y, 0) * CF.Angles(0, 0, rad(90))
		a.Parent = holder
		return a
	end
	local low, high = attach(0), attach(reach)
	for _, layer in { { 9, 34, 0.86 }, { 6, 22, 0.8 }, { 3, 9, 0.68 } } do
		k.effect(holder, "Beam", {
			Attachment0 = low,
			Attachment1 = high,
			Width0 = layer[1] * thick,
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
		CF.new(0, low_y + 2, 0),
		BEAM,
		{ clear = 1, solid = false, shadow = false }
	)
	k.light(lamp, { 120, 226, 240 }, 30, 1.2)

	Air(k)
	Plaza(k)
end
