--!strict
-- The column in the middle: a dark ribbed core with light climbing it, clear in front of its four gates, and on top the
-- projector of the holographic fish (src/client/HoloFish). It also dresses the sunken plaza and the two flights (Plaza.luau).
local Kit = require("../../kit")
local Layout = require("../../layout")
local Machine = require("./Machine")
local Palette = require("../../palette")
local Plaza = require("./Plaza")

local CORE = { 58, 62, 74 }
local RIB = { 92, 98, 112 }
local TEAL = { 40, 150, 170 }

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local PLAZA, RING, UNDER = Layout.PLAZA, Layout.RING, Layout.UNDER
	local box, part, CF, V, I, r = k.box, k.part, k.CF, k.V, k.I, k.r
	local metal = { material = "Metal" }
	local thin = { material = "Metal", solid = false, shadow = false }
	local function lit(p: any, role: string, at: number)
		p:AddTag("CityHologram")
		p:SetAttribute("Glow", role)
		p:SetAttribute("At", at % 1)
	end

	box("Column", "column", -12, PLAZA, -12, 12, 58, 12, CORE, metal)
	-- Ribs. On the faces with gates (north and south) they stop short of the frames.
	local free = { { PLAZA, 58 } }
	local gated = { { PLAZA + 17, RING - 1 }, { RING + 17, 58 } }
	for _, side in { -1, 1 } do
		for _, z in { -10.6, 10.6 } do
			for _, span in free do
				box("Column", "rib", side * 12, span[1], z - 0.7, side * 12.6, span[2], z + 0.7, RIB, thin)
			end
		end
		for _, x in { -10.6, -6, 0, 6, 10.6 } do
			for _, span in gated do
				box("Column", "rib", x - 0.7, span[1], side * 12, x + 0.7, span[2], side * 12.6, RIB, thin)
			end
		end
	end
	-- Light bands climb the column between the ribs: the client sends a wave up them.
	local bands = { -20, -13, -6, 1, 8, 15, 22, 55 }
	for n, y in bands do
		for _, side in { -1, 1 } do
			for _, z in { -8.6, 8.6 } do
				lit(
					box(
						"Glow",
						"band",
						side * 12,
						y,
						z - 1.5,
						side * 12.2,
						y + 0.45,
						z + 1.5,
						TEAL,
						Palette.GLOW
					),
					"band",
					-n / 9
				)
				if y > PLAZA + 17 or y < PLAZA then
					lit(
						box(
							"Glow",
							"band",
							z - 1.5,
							y,
							side * 12,
							z + 1.5,
							y + 0.45,
							side * 12.2,
							TEAL,
							Palette.GLOW
						),
						"band",
						-n / 9
					)
				end
			end
		end
	end
	-- A smooth steel collar where the column passes the underside of the upper city.
	for _, y in { UNDER - 4, 56.3 } do
		for _, side in { -1, 1 } do
			box("Column", "collar", side * 12, y, -13.4, side * 13.4, y + 1.4, 13.4, Palette.STEEL, thin)
			box("Column", "collar", -12, y + 0.02, side * 12, 12, y + 1.42, side * 13.4, Palette.STEEL, thin)
		end
	end

	-- The projector: a stepped crown, four lens arms and the iris under its turning ring.
	box("Column", "projector", -10.5, 58, -10.5, 10.5, 60, 10.5, Palette.DARK2, metal)
	box("Column", "projector", -8, 60, -8, 8, 61.6, 8, Palette.STEEL, metal)
	box("Column", "projector", -5.5, 61.6, -5.5, 5.5, 63, 5.5, Palette.DARK2, metal)
	for i = 0, 3 do
		local a = rad(i * 90 + 45)
		local out = V.new(cos(a), 0, sin(a))
		local foot, tip = V.new(0, 60.5, 0) + out * 10, V.new(0, 67.5, 0) + out * 11.5
		part(
			"Column",
			"lens arm",
			{ 1.2, 1.2, (tip - foot).Magnitude },
			CF.lookAt((foot + tip) / 2, tip),
			RIB,
			thin
		)
		local head = CF.lookAt(tip, V.new(0, 108, 0))
		part("Column", "lens head", { 2.8, 2.8, 2.6 }, head, Palette.DARK2, thin)
		lit(
			part("Glow", "lens", { 1.7, 1.7, 0.4 }, head * CF.new(0, 0, -1.5), { 90, 214, 230 }, Palette.GLOW),
			"iris",
			i / 4
		)
	end
	for i, d in { 8.4, 5.4, 2.6 } do
		local disc = part(
			"Glow",
			"iris",
			{ 0.3, d, d },
			CF.new(0, 63 + i * 0.2, 0) * CF.Angles(0, 0, rad(90)),
			if i == 2 then Palette.DARK2 else { 110, 224, 236 },
			{
				material = if i == 2 then "Metal" else "Neon",
				shape = "Cylinder",
				solid = false,
				shadow = false,
			}
		)
		if i ~= 2 then
			lit(disc, "iris", 0)
		end
	end
	local ring = k.mover(
		"Iris ring",
		CF.new(0, 64.6, 0),
		{ { "spin", Seconds = 18, Step = 30 } },
		{ far = true, range = 700 }
	)
	for i = 0, 11 do
		local cf = CF.new(0, 64.6, 0) * CF.Angles(0, rad(i * 30), 0) * CF.new(6.4, 0, 0)
		part(
			ring,
			"iris tooth",
			{ 0.7, 0.7, 2.2 },
			cf,
			if i % 3 == 0 then { 150, 232, 242 } else RIB,
			{ material = if i % 3 == 0 then "Neon" else "Metal", solid = false, shadow = false }
		)
	end
	-- The cone of light from the iris up towards the little world.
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
		TEAL,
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
		TEAL,
		{ clear = 1, solid = false, shadow = false }
	)
	k.light(lamp, { 120, 226, 240 }, 30, 1.2)

	Machine(k)
	Plaza(k)
end
