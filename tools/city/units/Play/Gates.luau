--!strict
-- Portal gate: heavy pale frame, stepped recess, clean panel, thin light line, number with the way to its twin.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local abs = math.abs
	local gates, WAY, FACE = Layout.gates, Layout.WAY, Layout.FACE
	local EDGE, WORK, GLOW = Palette.EDGE, Palette.WORK, Palette.GLOW
	local part, light, text, I, C, CF, r = k.part, k.light, k.text, k.I, k.C, k.CF, k.r
	local function gate(g, y, upper)
		local n = WAY[g.face]
		local function at(along, height, depth)
			return CF.new(
				g.x + n[1] * depth + abs(n[2]) * along,
				y + height,
				g.z + n[2] * depth + abs(n[1]) * along
			)
		end
		local function piece(name, along, height, depth0, depth1, w, h, rgb, o)
			local size = if n[1] ~= 0 then { depth1 - depth0, h, w } else { w, h, depth1 - depth0 }
			return part("PortalGates", name, size, at(along, height, (depth0 + depth1) / 2), rgb, o)
		end
		for _, s in { -1, 1 } do
			piece("frame", s * 9.5, 8, 0, 3, 3, 16, EDGE, {})
			piece("step", s * 7.5, 6.5, 0, 1.6, 1, 13, { 150, 152, 158 }, { material = "Metal" })
			piece("light line", s * 7.9, 6.4, 1.6, 1.8, 0.25, 12.4, { 190, 220, 224 }, GLOW)
		end
		local head = piece("frame", 0, 14.5, 0, 3, 16, 3, EDGE, {})
		piece("step", 0, 12.75, 0, 1.6, 14, 0.5, { 150, 152, 158 }, { material = "Metal" })
		piece("light line", 0, 12.8, 1.6, 1.8, 15.6, 0.25, { 190, 220, 224 }, GLOW)
		local p = piece(
			"Panel " .. g.number .. (if upper then " upper" else " lower"),
			0,
			6.25,
			0,
			0.4,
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
		local gui = I.new("SurfaceGui")
		gui.Face = r.Enum.NormalId[FACE[g.face]]
		gui.CanvasSize = r.Vector2.new(640, 120)
		gui.LightInfluence = if upper then 1 else 0
		text(
			gui,
			g.number .. (if upper then " ▼" else " ▲"),
			if upper then { 40, 44, 52 } else { 240, 236, 226 }
		)
		gui.Parent = head
		if not upper then
			head.Color = C.fromRGB(150, 148, 144)
			-- Short enough not to stain the floor above (check/Bleed).
			light(p, WORK, 20, 1.3)
		end
	end
	for _, g in gates do
		gate(g, g.upper, true)
		gate(g, g.lower, false)
	end
end
