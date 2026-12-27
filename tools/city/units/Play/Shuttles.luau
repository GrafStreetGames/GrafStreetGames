--!strict
-- Shuttles stand still here (the server will fly them). The thin lines show their routes.
local Kit = require("../../kit")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local EDGE, GLOW = Palette.EDGE, Palette.GLOW
	local part, box, CF = k.part, k.box, k.CF
	local TEAL = { 36, 150, 150 }
	local LOOP, LOOP_Y, CROSS_Y = 70, 58, 74
	for i = 0, 35 do
		local a = rad(i * 10)
		part(
			"ShuttleRoutes",
			"loop",
			{ 0.4, 0.4, 7 },
			CF.new(LOOP * cos(a), LOOP_Y + 3, LOOP * sin(a)) * CF.Angles(0, -a, 0),
			TEAL,
			GLOW
		)
	end
	for _, z in { -30, 30 } do
		box("ShuttleRoutes", "cross", -312, CROSS_Y + 3, z - 0.2, 312, CROSS_Y + 3.4, z + 0.2, TEAL, GLOW)
	end
	local function shuttle(name, x, y, z, alongX)
		local long, wide = 26, 16
		local hx, hz = if alongX then long / 2 else wide / 2, if alongX then wide / 2 else long / 2
		box(
			"Shuttles",
			name,
			x - hx,
			y,
			z - hz,
			x + hx,
			y + 5,
			z + hz,
			{ 226, 120, 60 },
			{ material = "Metal" }
		)
		box(
			"Shuttles",
			name,
			x - hx + 3,
			y + 5,
			z - hz + 3,
			x + hx - 3,
			y + 7,
			z + hz - 3,
			{ 60, 66, 80 },
			{ material = "Metal" }
		)
		box("Shuttles", name .. " frame", x - 8, y - 0.6, z - 8, x + 8, y, z + 8, EDGE, {})
		local p = box(
			"Shuttles",
			"Panel under " .. name,
			x - 7,
			y - 0.9,
			z - 7,
			x + 7,
			y - 0.6,
			z + 7,
			{ 126, 142, 152 },
			{ material = "SmoothPlastic", solid = false, shadow = false }
		)
		p.CanQuery = true
		p:AddTag("PortalSurface")
		p:SetAttribute("Width", 14)
		p:SetAttribute("Height", 14)
		p:SetAttribute("Facing", "down")
		p:SetAttribute("Moving", true)
	end
	shuttle("loop east", LOOP, LOOP_Y, 0, false)
	shuttle("loop west", -LOOP, LOOP_Y, 0, false)
	shuttle("cross north", -200, CROSS_Y, -30, true)
	shuttle("cross south", 200, CROSS_Y, 30, true)
end
