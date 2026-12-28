--!strict
-- Portal spot: a panel lying flat on the face of its wall, with its number on the wall above. No frame and no recess,
-- so a wall run carries straight over its edge. The client draws the liquid sheet, the thin edge line and the corner
-- marks on every part tagged PortalWall (src/client/Effects/PortalSheets).
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

-- How far the panel stands off the wall face.
local THICK = 0.15

return function(k: Kit.Kit)
	local gates, WAY, FACE = Layout.gates, Layout.WAY, Layout.FACE
	local WORK = Palette.WORK
	local part, light, text, I, C, CF, r = k.part, k.light, k.text, k.I, k.C, k.CF, k.r
	local function gate(g, y, upper)
		local n = WAY[g.face]
		local function piece(name, height, depth0, depth1, w, h, rgb, o)
			local size = if n[1] ~= 0 then { depth1 - depth0, h, w } else { w, h, depth1 - depth0 }
			local depth = (depth0 + depth1) / 2
			local at = CF.new(g.x + n[1] * depth, y + height, g.z + n[2] * depth)
			return part("PortalGates", name, size, at, rgb, o)
		end
		local p = piece(
			"Panel " .. g.number .. (if upper then " upper" else " lower"),
			6.25,
			0,
			THICK,
			14,
			12.5,
			{ 126, 142, 152 },
			{ material = "SmoothPlastic", shadow = false }
		)
		p:AddTag("PortalSurface")
		-- The tag the portal code reads. Its rays ignore parts without collision, so the panel collides.
		p:AddTag("PortalWall")
		p:SetAttribute("Width", 14)
		p:SetAttribute("Height", 12.5)
		p:SetAttribute("Front", k.V.new(n[1], 0, n[2]))
		p:SetAttribute("Pair", g.number)
		p:SetAttribute("Moving", false)
		p:SetAttribute("Facing", g.face)
		p:SetAttribute("Gate", g.number)
		p:SetAttribute("Level", if upper then "upper" else "under")
		-- Only the lettering shows: the plate it is written on is invisible.
		local plate = piece("number", 14.4, 0, 0.1, 10, 2.6, { 234, 231, 223 }, {
			clear = 1,
			solid = false,
			shadow = false,
		})
		local gui = I.new("SurfaceGui")
		gui.Face = r.Enum.NormalId[FACE[g.face]]
		gui.CanvasSize = r.Vector2.new(500, 130)
		gui.LightInfluence = if upper then 0.4 else 0
		local label = text(gui, g.number .. (if upper then " ▼" else " ▲"), { 236, 238, 236 })
		label.TextStrokeColor3 = C.fromRGB(24, 26, 34)
		label.TextStrokeTransparency = 0.15
		gui.Parent = plate
		if not upper then
			-- Short enough not to stain the floor above (check/Bleed).
			local lamp = piece("lamp", 11, 2.4, 2.6, 0.2, 0.2, WORK, {
				clear = 1,
				solid = false,
				shadow = false,
			})
			light(lamp, WORK, 16, 1.4)
		end
	end
	for _, g in gates do
		gate(g, g.upper, true)
		gate(g, g.lower, false)
	end
end
