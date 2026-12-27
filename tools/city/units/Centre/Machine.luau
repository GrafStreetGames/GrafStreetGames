--!strict
-- The column as the machine that projects the little world: on its two faces without gates a glowing core behind
-- louvres, deep cheeks with cooling fins and lenses; cable trunks in the corners; a stepped foot at the plaza and at
-- the ring. Also the dusk the gates of the plaza have taken on, the light that falls in through the glass roof and the
-- steam at the foot. The fronts of the four gates stay untouched and clear.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local FIN = { 122, 130, 146 }
local CHEEK = { 76, 82, 98 }
local CORE = { 70, 200, 222 }
local STAIN = { 38, 40, 48 }
local WASH = { 62, 128, 146 }
local COOL, WARM = { 110, 220, 240 }, { 255, 160, 86 }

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

	-- One module on the face at x = side * 12, from `y0` to `y1`. `u` is out from the face, z along it.
	local function slab(side: number, name: string, u0, u1, y0, y1, z0, z1, rgb, options)
		return box("Column", name, side * (12 + u0), y0, z0, side * (12 + u1), y1, z1, rgb, options)
	end
	local function lens(side: number, y: number, at: number)
		local turn = CF.new(side * 14.95, y, 0)
		local function disc(d: number, deep: number, out: number, rgb, material: string)
			return part(
				"Glow",
				"lens",
				{ deep, d, d },
				turn * CF.new(side * out, 0, 0),
				rgb,
				{ material = material, shape = "Cylinder", solid = false, shadow = false }
			)
		end
		disc(7.4, 0.9, 0, FIN, "Metal")
		disc(5.8, 0.5, 0.55, Palette.DARK2, "Metal")
		lit(disc(4.2, 0.3, 0.9, CORE, "Neon"), "iris", at)
		disc(2.4, 0.25, 1.15, Palette.DARK2, "Metal")
		lit(disc(1.1, 0.25, 1.35, { 214, 250, 255 }, "Neon"), "iris", at + 0.5)
	end
	-- The middle of a free face: core, louvres over it, cheeks and fins, a hood and a sill.
	local function module(side: number, y0: number, y1: number)
		lit(slab(side, "core", 0, 0.2, y0, y1, -3, 3, CORE, Palette.GLOW), "iris", y0 / 40)
		for y = y0 + 1, y1 - 0.8, 1.7 do
			slab(side, "louvre", 0.2, 1.3, y, y + 0.75, -3.2, 3.2, Palette.DARK2, thin)
		end
		for _, s in { -1, 1 } do
			slab(side, "cheek", 0, 1.9, y0 - 0.5, y1 + 0.5, s * 3.2, s * 7, CHEEK, thin)
			for n = 0, 2 do
				local z = s * (3.7 + n * 1.3)
				slab(
					side,
					"fin",
					1.9,
					3 - n * 0.35,
					y0 + 0.6 + n,
					y1 - 0.6 - n,
					z - 0.22,
					z + 0.22,
					FIN,
					thin
				)
			end
		end
		slab(side, "hood", 0, 3.4, y1 + 0.5, y1 + 1.8, -7.6, 7.6, Palette.STEEL, thin)
		slab(side, "hood edge", 0, 2.4, y1 + 1.8, y1 + 2.6, -6.4, 6.4, FIN, thin)
		slab(side, "sill", 0, 3.4, y0 - 1.6, y0 - 0.5, -7.6, 7.6, Palette.STEEL, thin)
		lit(slab(side, "sill light", 3.4, 3.55, y0 - 1.2, y0 - 0.9, -6.8, 6.8, CORE, Palette.GLOW), "line", 0)
	end
	for _, side in { -1, 1 } do
		module(side, PLAZA + 11.5, PLAZA + 27)
		-- A broad soft wash of light at head height behind a row of mullions: whoever stands before the column shows
		-- dark against it.
		lit(
			slab(side, "wash", 0, 0.25, PLAZA + 2.6, PLAZA + 9.4, -10.8, 10.8, WASH, Palette.GLOW),
			"line",
			0.5
		)
		for n = -4, 4 do
			slab(
				side,
				"mullion",
				0.25,
				0.7,
				PLAZA + 2.6,
				PLAZA + 9.4,
				n * 2.6 - 0.14,
				n * 2.6 + 0.14,
				CHEEK,
				thin
			)
		end
		module(side, RING + 4.4, 53)
		lens(side, PLAZA + 34, 0.25)
		lens(side, RING + 11, 0)
		-- Feet in steps.
		for _, base in { PLAZA, RING } do
			slab(side, "foot", 0, 3.3, base - 0.12, base + 0.6, -12.4, 12.4, Palette.DARK2, thin)
			slab(side, "foot", 0, 2.4, base + 0.6, base + 1.7, -11.6, 11.6, Palette.STEEL, thin)
			slab(side, "foot", 0, 1.4, base + 1.7, base + 3, -10.8, 10.8, CHEEK, thin)
			lit(
				slab(side, "foot light", 2.4, 2.55, base + 1, base + 1.3, -10, 10, CORE, Palette.GLOW),
				"line",
				0.5
			)
		end
	end
	-- Corners: a stepped buttress and a pair of cable trunks running from the plaza to the crown, held by clamps.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local function corner(name, out0, out1, y0, y1, rgb, options)
				return box(
					"Column",
					name,
					sx * (11.2 + out0),
					y0,
					sz * (11.2 + out0),
					sx * (11.2 + out1),
					y1,
					sz * (11.2 + out1),
					rgb,
					options
				)
			end
			for _, base in { PLAZA, RING } do
				corner("buttress", 0, 4.2, base - 0.2, base + 2.4, Palette.STEEL, metal)
				corner("buttress", 0, 3.2, base + 2.4, base + 6.5, CHEEK, metal)
				corner("buttress", 0, 2.2, base + 6.5, base + 10, FIN, thin)
				lit(
					corner("buttress light", 3.2, 3.35, base + 3.4, base + 3.7, CORE, Palette.GLOW),
					"line",
					0.25
				)
			end
			for n, spot in { { 13.6, 12.7 }, { 12.7, 13.6 } } do
				local x, z = sx * spot[1], sz * spot[2]
				part(
					"Column",
					"trunk",
					{ 58 - PLAZA, 0.9, 0.9 },
					CF.new(x, (58 + PLAZA) / 2, z) * CF.Angles(0, 0, rad(90)),
					if n == 1 then Palette.DARK2 else Palette.STEEL,
					{ material = "Metal", shape = "Cylinder", solid = false, shadow = false }
				)
			end
			for _, y in { PLAZA + 14, PLAZA + 26, PLAZA + 40, RING + 13 } do
				corner("clamp", 0, 3, y, y + 0.9, FIN, thin)
			end
			-- Cables from the buttresses up into the crown.
			local from, to = V.new(sx * 13.4, 52, sz * 13.4), V.new(sx * 7.5, 60.8, sz * 7.5)
			part(
				"Column",
				"cable",
				{ 0.6, 0.6, (to - from).Magnitude },
				CF.lookAt((from + to) / 2, to),
				Palette.DARK2,
				thin
			)
		end
	end

	local stain = { material = "SmoothPlastic", solid = false, shadow = false, shine = 0.12, clear = 0.3 }
	-- The gates at the foot are stained and wet: a dark skin with a ragged top over the lower half of each frame.
	for _, gate in Layout.gates do
		if gate.lower ~= PLAZA then
			continue
		end
		local face = Layout.WAY[gate.face][2]
		local front = gate.z + face * 3
		for _, s in { -1, 1 } do
			local heights = { 7.6, 5.8, 8.8, 6.4 }
			for n, high in heights do
				local x = s * (8.05 + (n - 1) * 0.74)
				box(
					"PlazaWall",
					"stain",
					gate.x + x,
					PLAZA,
					front,
					gate.x + x + s * 0.74,
					PLAZA + high + (s + 1) * 0.35,
					front + face * 0.16,
					STAIN,
					stain
				)
			end
			box(
				"PlazaWall",
				"stain",
				gate.x + s * 11,
				PLAZA,
				gate.z,
				gate.x + s * 11.16,
				PLAZA + 7,
				front,
				STAIN,
				stain
			)
		end
	end

	-- Shafts of light through the glass, cyan and orange in turn, each with a soft pool where it lands.
	local holder = part("Glow", "shaft holder", { 1, 1, 1 }, CF.new(0, PLAZA, 0), CORE, {
		clear = 1,
		solid = false,
		shadow = false,
	})
	local function attach(p: any): any
		local a = I.new("Attachment")
		a.CFrame = CF.new(p - V.new(0, PLAZA, 0))
		a.Parent = holder
		return a
	end
	for i, angle in { 25, 115, 205, 295 } do
		local rgb = if i % 2 == 1 then COOL else WARM
		local out = V.new(cos(rad(angle)), 0, sin(rad(angle)))
		local low = out * 36 + V.new(0, PLAZA + 0.5, 0)
		local high = out * 27 + V.new(0, RING - 2.2, 0)
		for _, layer in { { 5, 11, 0.86 }, { 2.4, 5, 0.86 } } do
			k.effect(holder, "Beam", {
				Attachment0 = attach(high),
				Attachment1 = attach(low),
				Width0 = layer[1],
				Width1 = layer[2],
				FaceCamera = true,
				Segments = 1,
				LightEmission = 1,
				LightInfluence = 0,
				Color = r.ColorSequence.new(k.C.fromRGB(rgb[1], rgb[2], rgb[3])),
				Transparency = r.NumberSequence.new({
					r.NumberSequenceKeypoint.new(0, layer[3]),
					r.NumberSequenceKeypoint.new(0.75, 0.93),
					r.NumberSequenceKeypoint.new(1, 1),
				}),
			})
		end
		if i <= 2 then
			local lamp = part("Glow", "shaft pool", { 1, 1, 1 }, CF.new(low + V.new(0, 6, 0)), rgb, {
				clear = 1,
				solid = false,
				shadow = false,
			})
			k.light(lamp, rgb, math.min(18, UNDER - PLAZA), 1.1)
		end
	end
	-- Steam from the foot of the column.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local vent = part(
				"Column",
				"steam vent",
				{ 2.2, 0.3, 2.2 },
				CF.new(sx * 16, PLAZA + 0.3, sz * 16),
				Palette.DARK2,
				thin
			)
			k.effect(vent, "ParticleEmitter", {
				Texture = "rbxasset://textures/particles/smoke_main.dds",
				Color = r.ColorSequence.new(k.C.fromRGB(150, 176, 196)),
				LightEmission = 0.1,
				LightInfluence = 0.4,
				Rate = 2,
				Lifetime = r.NumberRange.new(3, 4.5),
				Speed = r.NumberRange.new(1.5, 3),
				SpreadAngle = r.Vector2.new(12, 12),
				Size = r.NumberSequence.new({
					r.NumberSequenceKeypoint.new(0, 1.2),
					r.NumberSequenceKeypoint.new(1, 5),
				}),
				Transparency = r.NumberSequence.new({
					r.NumberSequenceKeypoint.new(0, 1),
					r.NumberSequenceKeypoint.new(0.25, 0.82),
					r.NumberSequenceKeypoint.new(1, 1),
				}),
			})
		end
	end
end
