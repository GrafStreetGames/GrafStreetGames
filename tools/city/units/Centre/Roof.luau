--!strict
-- The round glass roof, closed: one clean pane for every field of the dark steel web, cut to its frame with a narrow
-- gap under the bars, and a smooth steel collar round the rim. A triangular field is two right-angled panes with a
-- mullion between them, so that every pane is one part and breaks by itself. Panes are not Glass material, which would
-- hide the holographic fish seen from below.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Version = require("./Version")

local HUB = 19 -- the round steel floor about the column, permanent footing for the gates on it
local OUT, MID = 41, 29
local GAP = 0.15 -- from the middle of a bar to the edge of a pane
local TINT = { 104, 184, 204 }

return function(k: Kit.Kit)
	local cos, sin, rad, abs = math.cos, math.sin, math.rad, math.abs
	local RING, R_GLASS, radius = Layout.RING, Layout.R_GLASS, Layout.radius
	local STEEL = Palette.STEEL
	local part, box, cells, curve, V, CF = k.part, k.box, k.cells, k.curve, k.V, k.CF
	local metal = { material = "Metal", solid = false }
	-- Always loaded and outside the SLIM cells: destruction hides a broken pane.
	local glass = { material = "SmoothPlastic", clear = 0.8, shine = 0.1, shadow = false, far = true }
	local glassWedge = table.clone(glass) :: any
	glassWedge.class = "WedgePart"
	local PANE = RING - 0.3

	local function pane(p: any)
		p:AddTag("BreakablePane")
	end
	-- A flat right-angled triangle with the right angle at `c`.
	local function wedge(name: string, c: any, p: any, q: any, thick: number, rgb: any, options: any): any
		local toP, toQ = p - c, q - c
		return part(
			"GlassRoof",
			name,
			{ thick, toQ.Magnitude, toP.Magnitude },
			CF.lookAlong((p + q) / 2, toP.Unit, toQ.Unit),
			rgb,
			options
		)
	end

	-- Solid steel: the hub round the column.
	cells(2, -22, -22, 22, 22, function(x, z)
		local whole = Version ~= "C" and not (abs(x) < 12 and abs(z) < 12)
		return radius(x, z) < HUB - 0.3 and whole and "hub"
	end, function(_, x0, z0, x1, z1)
		box("GlassRoof", "steel", x0, RING - 1.25, z0, x1, RING - 0.25, z1, STEEL, { material = "Metal" })
	end)
	if Version == "C" then
		-- Glass right through the middle, over two strong girders that cross on the column.
		cells(12, -24, -24, 4, 4, function(x, z)
			return radius(x, z) < HUB and `{x} {z}`
		end, function(_, x0, z0, x1, z1)
			local w, d = x1 - x0 - GAP * 2, z1 - z0 - GAP * 2
			local at = CF.new((x0 + x1) / 2, PANE, (z0 + z1) / 2)
			pane(part("GlassRoof", "pane", { w, 0.1, d }, at, TINT, glass))
		end)
		for _, v in { -12, 0, 12 } do
			local wide = if v == 0 then 1.6 else 0.9
			local far = if v == 0 then HUB else 16
			box(
				"GlassRoof",
				"girder",
				-far,
				RING - 1.3,
				v - wide / 2,
				far,
				RING - 0.15,
				v + wide / 2,
				STEEL,
				metal
			)
			box(
				"GlassRoof",
				"girder",
				v - wide / 2,
				RING - 1.32,
				-far,
				v + wide / 2,
				RING - 0.17,
				far,
				STEEL,
				metal
			)
		end
	end

	-- The web. Its bars cover the gaps between the panes, from above and from below.
	local function bar(
		name: string,
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		wide: number,
		high: number
	)
		local a, b = V.new(x0, RING - 0.58, z0), V.new(x1, RING - 0.58, z1)
		local made = part(
			"GlassRoof",
			name,
			{ wide, high * 0.55, (b - a).Magnitude + wide * 0.6 },
			CF.lookAt((a + b) / 2, b),
			STEEL,
			metal
		)
		made.CanQuery = true -- players pass over it, shots do not slip through the gap it covers
	end
	-- One triangular field: cut along its height into two right-angled panes, each shrunk away from the bars.
	local function field(a: any, b: any, c: any)
		-- The longest side is the base.
		local p, q, top = a, b, c
		if (b - c).Magnitude > (p - q).Magnitude then
			p, q, top = b, c, a
		end
		if (c - a).Magnitude > (p - q).Magnitude then
			p, q, top = c, a, b
		end
		local along = (q - p).Unit
		local foot = p + along * (top - p):Dot(along)
		bar("mullion", top.X, top.Z, foot.X, foot.Z, 0.32, 1.3)
		for _, corner in { p, q } do
			-- Sides: a opposite the foot, b opposite the top, c opposite the corner.
			local sa = (top - corner).Magnitude
			local sb = (corner - foot).Magnitude
			local sc = (foot - top).Magnitude
			local round = sa + sb + sc
			local middle = (foot * sa + top * sb + corner * sc) / round
			local inner = sb * sc / round
			local shrink = (inner - GAP) / inner
			local function into(v: any): any
				return middle + (v - middle) * shrink
			end
			pane(wedge("pane", into(foot), into(corner), into(top), 0.1, TINT, glassWedge))
		end
	end

	local function at(r: number, a: number): (number, number)
		return r * cos(rad(a)), r * sin(rad(a))
	end
	local function spot(r: number, a: number): any
		local x, z = at(r, a)
		return V.new(x, PANE, z)
	end
	for i = 0, 15 do
		local a = i * 22.5
		local hx, hz = at(HUB, a)
		local hbx, hbz = at(HUB, a + 22.5)
		local ax, az = at(MID, a)
		local bx, bz = at(MID, a + 22.5)
		local x1, z1 = at(OUT, a)
		local ox, oz = at(OUT, a + 11.25)
		bar("hub ring", hx, hz, hbx, hbz, 1.2, 1.6)
		bar("spoke", hx, hz, x1, z1, 0.6, 1.55)
		bar("web ring", ax, az, bx, bz, 0.55, 1.5)
		bar("diagonal", ax, az, ox, oz, 0.45, 1.45)
		bar("diagonal", bx, bz, ox, oz, 0.45, 1.4)
		-- Inside the web ring: one square pane, the spokes broadening beside it.
		local m = a + 11.25
		local half, far = HUB * sin(rad(11.25)), MID * sin(rad(11.25))
		local near, away = HUB * cos(rad(11.25)), MID * cos(rad(11.25))
		local out, side = V.new(cos(rad(m)), 0, sin(rad(m))), V.new(-sin(rad(m)), 0, cos(rad(m)))
		local middle = out * ((near + away) / 2) + V.new(0, PANE, 0)
		pane(
			part(
				"GlassRoof",
				"pane",
				{ half * 2, 0.1, away - near - GAP * 2 },
				CF.lookAlong(middle, out),
				TINT,
				glass
			)
		)
		for _, s in { -1, 1 } do
			local function on(u: number, v: number): any
				return out * u + side * (s * v) + V.new(0, RING - 0.5, 0)
			end
			wedge(
				"gusset",
				on(away, half),
				on(near, half),
				on(away, far),
				0.5,
				STEEL,
				{ material = "Metal", class = "WedgePart" }
			)
		end
		-- Outside it: three triangles.
		local m0, m1 = spot(MID, a), spot(MID, a + 22.5)
		local o0, om, o1 = spot(OUT, a), spot(OUT, m), spot(OUT, a + 22.5)
		field(m0, o0, om)
		field(m0, om, m1)
		field(om, o1, m1)
		-- Lamps under the joints, and a pale stud on top of them.
		local lx, lz = at(MID, a)
		part(
			"GlassRoof",
			"joint",
			{ 1.3, 1.8, 1.3 },
			CF.new(lx, RING - 0.85, lz) * CF.Angles(0, -rad(a), 0),
			STEEL,
			metal
		)
		local lamp = part(
			"Glow",
			"roof lamp",
			{ 0.7, 0.25, 0.7 },
			CF.new(lx, RING - 1.85, lz),
			Palette.WARM,
			Palette.GLOW
		)
		lamp:AddTag("CityHologram")
		lamp:SetAttribute("Glow", "lamp")
		lamp:SetAttribute("At", i / 16)
	end
	-- The collar: flat on top, a little step, with a thin light line along its inner edge.
	curve(
		"GlassRoof",
		"roof collar",
		OUT - 1.5,
		R_GLASS + 0.7,
		RING - 0.6,
		RING + 0.15,
		0,
		360,
		7.5,
		STEEL,
		{ material = "Metal" },
		nil
	)
	for i = 0, 47 do
		local a = i * 7.5 + 3.75
		local line = part(
			"Glow",
			"collar line",
			{ 0.35, 0.2, 4.4 },
			CF.new((OUT - 0.7) * cos(rad(a)), RING + 0.25, (OUT - 0.7) * sin(rad(a)))
				* CF.Angles(0, -rad(a), 0),
			{ 190, 148, 96 },
			Palette.GLOW
		)
		line:AddTag("CityHologram")
		line:SetAttribute("Glow", "line")
		line:SetAttribute("At", a / 360)
	end
end
