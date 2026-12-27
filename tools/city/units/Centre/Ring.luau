--!strict
-- The inner ring round the glass roof: pale stone with a planted rim, benches built into the rim, a thin warm line,
-- rails along the drop, and below it ribs with lamps behind a smooth ring beam.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Rails = require("../../../look/rails")

local WOOD = { 150, 106, 70 }
local WARM_LINE = { 190, 138, 82 }
-- The paving of the ring: darker than the pale rims round it, lighter than any wall.
local PAVE, PAVE_FAN = { 164, 156, 142 }, { 146, 140, 130 }

return function(k: Kit.Kit)
	local cos, sin, rad, abs = math.cos, math.sin, math.rad, math.abs
	local RING, R_GLASS, R_RING, BRIDGES, DIAGONALS, radius, near =
		Layout.RING,
		Layout.R_GLASS,
		Layout.R_RING,
		Layout.BRIDGES,
		Layout.DIAGONALS,
		Layout.radius,
		Layout.near
	local EDGE, STEEL = Palette.EDGE, Palette.STEEL
	local box, cells, curve, part, CF = k.box, k.cells, k.curve, k.part, k.CF
	local decor = { solid = false, shadow = false }

	local function polar(r: number, a: number, y: number): any
		return CF.new(r * cos(rad(a)), y, r * sin(rad(a))) * CF.Angles(0, -rad(a), 0)
	end
	local function open(mid: number): boolean
		return near(mid, BRIDGES, 12) or near(mid, DIAGONALS, 8)
	end

	-- Paving in two stones: fans that point at the column.
	cells(2, -64, -64, 64, 64, function(x, z)
		local d = radius(x, z)
		if d <= R_GLASS - 2 or d >= R_RING then
			return nil
		end
		local a = math.deg(math.atan2(z, x)) % 45
		return if a < 6 or a > 39 then "fan" else "paving"
	end, function(kind, x0, z0, x1, z1)
		box(
			"UpperFloor",
			"inner ring",
			x0,
			RING - 2,
			z0,
			x1,
			RING,
			z1,
			if kind == "fan" then PAVE_FAN else PAVE,
			{}
		)
	end)
	curve(
		"Edges",
		"ring outside",
		R_RING - 3,
		R_RING + 1,
		RING - 2.4,
		RING + 0.6,
		0,
		360,
		7.5,
		EDGE,
		nil,
		nil
	)
	-- The raised rim, open where bridges and diagonals arrive: a grille on top and a rail of dark metal.
	curve(
		"Edges",
		"ring rim",
		R_GLASS + 0.5,
		R_GLASS + 4,
		RING - 2.4,
		RING + 1.8,
		0,
		360,
		7.5,
		EDGE,
		nil,
		open
	)
	curve(
		"Edges",
		"rim grille",
		R_GLASS + 1.2,
		R_GLASS + 3.3,
		RING + 1.8,
		RING + 2.1,
		0,
		360,
		7.5,
		STEEL,
		{ material = "DiamondPlate", solid = false, shadow = false },
		open
	)
	curve(
		"Edges",
		"rim duct",
		R_GLASS + 1.7,
		R_GLASS + 2.8,
		RING + 2.1,
		RING + 2.8,
		0,
		360,
		7.5,
		{ 104, 108, 112 },
		{ material = "Metal", solid = false, shadow = false },
		function(mid)
			return open(mid) or math.floor(mid / 7.5) % 3 == 1
		end
	)
	for i = 0, 47 do
		local a = i * 7.5 + 3.75
		if not open(a) then
			-- A timber bench against the outer side of the rim, and the light line under its coping.
			part(
				"Edges",
				"bench",
				{ 1.5, 0.4, 5.2 },
				polar(R_GLASS + 4.8, a, RING + 1.15),
				WOOD,
				{ material = "WoodPlanks" }
			)
			part(
				"Edges",
				"bench foot",
				{ 1.1, 0.95, 0.6 },
				polar(R_GLASS + 4.7, a, RING + 0.47),
				STEEL,
				decor
			)
			local line = part(
				"Glow",
				"rim light",
				{ 0.2, 0.25, 6 },
				polar(R_GLASS + 4.12, a, RING + 0.45),
				WARM_LINE,
				Palette.GLOW
			)
			line:AddTag("CityHologram")
			line:SetAttribute("Glow", "line")
			line:SetAttribute("At", a / 360)
		end
	end
	-- Rails along the drop, open at the four bridges.
	local rails = k.look("Rails")
	for _, bridge in BRIDGES do
		local points = {}
		for i = 0, 6 do
			local a = rad(bridge + 7.6 + i * (90 - 15.2) / 6)
			table.insert(points, { (R_RING + 0.4) * cos(a), RING + 0.6, (R_RING + 0.4) * sin(a) })
		end
		Rails.run(rails, points)
	end
	-- Below: a smooth beam that hides the stepped edge at the glass, ribs outwards, a lamp at each joint.
	curve(
		"Edges",
		"ring beam",
		R_GLASS - 2.5,
		R_GLASS + 2.5,
		RING - 3.6,
		RING - 2.45,
		0,
		360,
		7.5,
		STEEL,
		{ material = "Metal" },
		nil
	)
	curve(
		"Edges",
		"outer beam",
		R_RING - 3.4,
		R_RING - 1,
		RING - 3.4,
		RING - 2.45,
		0,
		360,
		7.5,
		STEEL,
		{ material = "Metal" },
		nil
	)
	for i = 0, 23 do
		local a = i * 15 + 7.5
		part(
			"Edges",
			"ring rib",
			{ R_RING - R_GLASS - 6, 0.9, 0.8 },
			polar((R_GLASS + R_RING) / 2 - 0.5, a, RING - 2.5),
			STEEL,
			{ material = "Metal", solid = false }
		)
		if abs(((a + 45) % 90) - 45) > 4 then
			part(
				"Glow",
				"rib lamp",
				{ 0.9, 0.3, 0.9 },
				polar(R_RING - 4.2, a, RING - 3.05),
				Palette.WARM,
				Palette.GLOW
			)
		end
	end
	for i = 0, 3 do
		local lamp = part(
			"Glow",
			"ring lamp",
			{ 1.2, 0.4, 1.2 },
			polar(R_RING - 2.2, i * 90 + 22.5, RING - 3.6),
			Palette.WARM,
			Palette.GLOW
		)
		k.light(lamp, Palette.WARM, 34, 0.9)
	end
end
