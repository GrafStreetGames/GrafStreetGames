--!strict
-- The air round the column under the roof: shafts of light falling in through the glass, and steam at the foot.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local COOL, WARM = { 110, 220, 240 }, { 255, 160, 86 }

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local PLAZA, RING, UNDER = Layout.PLAZA, Layout.RING, Layout.UNDER
	local part, CF, V, I, r = k.part, k.CF, k.V, k.I, k.r
	local thin = { material = "Metal", solid = false, shadow = false }

	-- Shafts of light through the glass, cyan and orange in turn, each with a soft pool where it lands.
	local holder = part("Glow", "shaft holder", { 1, 1, 1 }, CF.new(0, PLAZA, 0), COOL, {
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
