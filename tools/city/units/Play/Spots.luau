--!strict
-- Portal spot, the one structure of the whole map: a solid panel flat on the face of its wall, one plain closed field
-- of wall behind it and its code painted beside the top corner. No frame and no recess, so a wall run carries over its
-- edge. The client draws the liquid sheet, the edge line and the corner marks on every part tagged PortalWall.
-- tools/city/spots.luau finishes each one once the whole city stands.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local FRONT, THICK = 0.1, 0.3 -- the panel's front stands this far off the wall, so that no runner catches on it
local FIELD_FRONT, FIELD_DEEP = 0.05, 0.55

return function(k: Kit.Kit)
	local WAY, FACE, SHEET = Layout.WAY, Layout.FACE, Layout.SHEET
	local part, light, text, I, C, CF, r = k.part, k.light, k.text, k.I, k.C, k.CF, k.r
	for _, p in Layout.spots do
		local n = WAY[p.face]
		-- To the right of whoever looks at the sheet.
		local rx, rz = n[2], -n[1]
		-- `across` runs to the viewer's right, `out` away from the wall.
		local function piece(name, across, height, out0, out1, w, h, rgb, o)
			local size = if n[1] ~= 0 then { out1 - out0, h, w } else { w, h, out1 - out0 }
			local out = (out0 + out1) / 2
			local at = CF.new(p.x + n[1] * out + rx * across, p.y + height, p.z + n[2] * out + rz * across)
			local made = part("PortalSpots", name, size, at, rgb, o)
			made:SetAttribute("Spot", p.code)
			return made
		end
		local panel = piece(
			"Panel " .. p.code,
			0,
			SHEET / 2 + 0.06,
			FRONT - THICK,
			FRONT,
			p.width,
			SHEET,
			{ 126, 142, 152 },
			{ material = "SmoothPlastic", shadow = false }
		)
		panel:AddTag("PortalSurface")
		-- The tag the portal code reads. Its rays ignore parts without collision, so the panel collides.
		panel:AddTag("PortalWall")
		panel:SetAttribute("Width", p.width)
		panel:SetAttribute("Height", SHEET)
		panel:SetAttribute("Front", k.V.new(n[1], 0, n[2]))
		panel:SetAttribute("Pair", p.pair)
		panel:SetAttribute("Twin", p.twin)
		panel:SetAttribute("Moving", false)
		panel:SetAttribute("Facing", p.face)
		panel:SetAttribute("Level", p.level)
		-- 1 larger all round, 4 on the side of the code. A sheet on the floor has no field under it. The odd hundredths
		-- keep its sides out of the planes of the walls about it.
		local foot = if p.level == "high" then -1.07 else 0.13
		piece(
			"Field",
			-1.5,
			(SHEET + 1.07 + foot) / 2,
			FIELD_FRONT - FIELD_DEEP,
			FIELD_FRONT,
			p.width + 5.14,
			SHEET + 1.07 - foot,
			{ 110, 112, 120 },
			{ material = "SmoothPlastic", shadow = false }
		)
		-- Only the lettering shows: the plate it is written on is invisible.
		local plate = piece(
			"Code",
			-(p.width / 2 + 2),
			SHEET - 1.25,
			FIELD_FRONT,
			FRONT,
			3.4,
			2.5,
			{ 234, 231, 223 },
			{ clear = 1, solid = false, shadow = false }
		)
		local gui = I.new("SurfaceGui")
		gui.Face = r.Enum.NormalId[FACE[p.face]]
		gui.CanvasSize = r.Vector2.new(170, 125)
		gui.LightInfluence = if p.y >= Layout.UP then 0.4 else 0
		local label = text(gui, p.code, { 236, 238, 236 })
		label.TextStrokeColor3 = C.fromRGB(24, 26, 34)
		label.TextStrokeTransparency = 0.15
		gui.Parent = plate
		-- Down below, a little light falls on the spot from in front. Short, so as not to stain the floor above.
		if p.y < Layout.UP - 3 then
			local lamp = piece("lamp", 0, 11, 2.4, 2.6, 0.2, 0.2, Palette.WORK, {
				clear = 1,
				solid = false,
				shadow = false,
			})
			light(lamp, Palette.WORK, 14, 1.2)
		end
	end
end
