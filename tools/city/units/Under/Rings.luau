--!strict
-- The round walls of the gallery and the sunken plaza: the arcade with its shuttered shops and stalls, the gallery edge,
-- the foot of the street above and the edges of the rift. The solid rings are the scaffold's.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local GALLERY, PLAZA, R_STREET, R_GALLERY, R_ARCADE, rift, STAIRS8, near =
		Layout.GALLERY,
		Layout.PLAZA,
		Layout.R_STREET,
		Layout.R_GALLERY,
		Layout.R_ARCADE,
		Layout.rift,
		Layout.STAIRS8,
		Layout.near
	local part, box, curve, CF = k.part, k.box, k.curve, k.CF
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash

	-- A piece on a round wall that faces the middle: `side` studs along the wall, `out` studs in front of radius d.
	local function on(where, name, d, mid, side, y0, y1, out, deep, wide, rgb, options: Kit.Options?)
		local a = rad(mid)
		local r = d - out - deep / 2
		return part(
			where,
			name,
			{ deep, y1 - y0, wide },
			CF.new(r * cos(a) - side * sin(a), (y0 + y1) / 2, r * sin(a) + side * cos(a))
				* CF.Angles(0, -a, 0),
			rgb,
			options or DECOR
		)
	end

	curve(
		"Edges",
		"gallery edge",
		R_GALLERY - 1,
		R_GALLERY + 2.5,
		GALLERY - 2.4,
		GALLERY + 0.4,
		0,
		360,
		7.5,
		Shared.CONCRETE,
		nil,
		nil
	)
	curve(
		"UnderWalls",
		"arcade wall",
		R_ARCADE - 1,
		R_ARCADE + 2.5,
		PLAZA - 0.1, -- below the pit wall's underside, so the two do not share a plane
		GALLERY - 2,
		0,
		360,
		7.5,
		Shared.BRICK,
		{ material = "Concrete" },
		function(mid)
			return near(mid, { 0, 180 }, 11)
		end
	)
	curve(
		"UnderWalls",
		"street edge",
		R_STREET - 1.5,
		R_STREET + 2.5,
		GALLERY,
		0.4,
		0,
		360,
		5,
		Shared.CONCRETE,
		nil,
		function(mid)
			return near(mid, STAIRS8, 4)
		end
	)
	curve(
		"Glow",
		"gallery light",
		R_GALLERY - 1.25,
		R_GALLERY - 1,
		GALLERY - 1.5,
		GALLERY - 1.3,
		0,
		360,
		7.5,
		Shared.PALE,
		GLOW,
		nil
	)

	-- Arcade: shops, shutters and old plates, at every 15 degrees. The warm slats of the centre hang between them.
	local front = R_ARCADE - 1
	for i = 0, 23 do
		local mid = i * 15
		if near(mid, { 0, 180 }, 16) then
			continue
		end
		on("UnderWalls", "arcade sill", front, mid, 0, GALLERY - 4.2, GALLERY - 3.5, 0, 1.1, 9.4, Shared.TRIM)
		local kind = math.floor(hash(i, 4) * 4)
		if kind == 0 then
			-- A lit stall with depth: jambs, shelves of goods, a lamp and a counter under an awning.
			local cloth = Shared.CLOTH[i % 4 + 1]
			on(
				"Glow",
				"shop window",
				front,
				mid,
				0,
				PLAZA + 3,
				PLAZA + 7.8,
				0,
				0.2,
				6.8,
				Shared.BACKLIT[2],
				GLOW
			)
			for _, s in { -3.7, 3.7 } do
				on("UnderWalls", "jamb", front, mid, s, PLAZA, PLAZA + 7.8, 0, 1.7, 0.6, Shared.TRIM)
			end
			on("UnderWalls", "head", front, mid, 0, PLAZA + 7.8, PLAZA + 8.5, 0, 1.9, 8.2, Shared.FOOT)
			on(
				"UnderWalls",
				"counter",
				front,
				mid,
				0,
				PLAZA,
				PLAZA + 2.7,
				0,
				1.6,
				6.8,
				Shared.RUST,
				{ material = "Metal", solid = false }
			)
			on(
				"UnderWalls",
				"counter top",
				front,
				mid,
				0,
				PLAZA + 2.7,
				PLAZA + 3.05,
				0,
				1.85,
				6.8,
				Shared.TRIM
			)
			on("UnderWalls", "shelf", front, mid, 0, PLAZA + 5.4, PLAZA + 5.65, 0.2, 0.5, 6.8, Shared.TRIM)
			for g = -1, 1 do
				local high = 0.7 + hash(i, g) * 0.8
				local patch = Shared.CLOTH[(i + g) % 4 + 1]
				on(
					"UnderWalls",
					"goods",
					front,
					mid,
					g * 2.2,
					PLAZA + 5.65,
					PLAZA + 5.65 + high,
					0.2,
					0.45,
					1.1,
					patch
				)
			end
			on(
				"UnderWalls",
				"lamp cord",
				front,
				mid,
				1.9,
				PLAZA + 7,
				PLAZA + 7.8,
				1.1,
				0.15,
				0.15,
				Shared.TRIM
			)
			on(
				"Glow",
				"hanging lamp",
				front,
				mid,
				1.9,
				PLAZA + 6.4,
				PLAZA + 7,
				0.75,
				0.85,
				0.85,
				Shared.PALE,
				GLOW
			)
			on("UnderWalls", "half blind", front, mid, 1.8, PLAZA + 6.9, PLAZA + 7.8, 1.45, 0.15, 3, cloth)
			on("UnderWalls", "awning", front, mid, 0, PLAZA + 8.6, PLAZA + 9, 0, 2.4, 8.4, cloth)
			on("UnderWalls", "awning flap", front, mid, 0, PLAZA + 8, PLAZA + 8.6, 2.2, 0.2, 8.2, cloth)
		elseif kind == 1 then
			on(
				"UnderWalls",
				"shutter",
				front,
				mid,
				0,
				PLAZA + 0.4,
				PLAZA + 8,
				0,
				0.3,
				7,
				Shared.SHUTTER,
				{ material = "Metal", solid = false }
			)
			for r = 0, 4 do
				on(
					"UnderWalls",
					"slat",
					front,
					mid,
					0,
					PLAZA + 1.4 + r * 1.35,
					PLAZA + 1.65 + r * 1.35,
					0.3,
					0.14,
					7,
					Shared.TRIM
				)
			end
			on(
				"Glow",
				"open line",
				front,
				mid,
				0,
				PLAZA + 8.4,
				PLAZA + 8.65,
				0,
				0.3,
				5,
				if i % 2 == 0 then Shared.CYAN else Shared.RED,
				GLOW
			)
		elseif kind == 2 then
			for p = 0, 2 do
				on(
					"UnderWalls",
					"plate",
					front,
					mid,
					(p - 1) * 2.3,
					PLAZA + 1 + hash(i, p) * 3,
					PLAZA + 6 + hash(p, i) * 4,
					0,
					0.25 + p * 0.12,
					3,
					Shared.PATCH[(i + p) % 4 + 1],
					{ material = "Metal", solid = false }
				)
			end
		else
			on("UnderWalls", "door", front, mid, -1.5, PLAZA, PLAZA + 7, 0, 0.25, 3.6, { 16, 15, 20 })
			on("Glow", "transom", front, mid, -1.5, PLAZA + 7.4, PLAZA + 8.4, 0, 0.3, 3, Shared.AMBER, GLOW)
			on(
				"Pipes",
				"riser",
				front,
				mid,
				2.6,
				PLAZA,
				GALLERY - 4.2,
				0,
				0.7,
				0.7,
				Shared.PIPE,
				{ material = "Metal", solid = false }
			)
		end
	end
	-- The foot of the street, seen across the gallery: panels, vents and a thin line under the kerb.
	for i = 0, 71 do
		local mid = (i + 0.5) * 5
		if near(mid, STAIRS8, 6) then
			continue
		end
		local front2 = R_STREET - 1.5
		if i % 3 == 0 then
			on("UnderWalls", "foot post", front2, mid, 0, GALLERY, -0.6, 0, 0.6, 1, Shared.TRIM)
		elseif hash(i, 9) > 0.55 then
			on(
				"UnderWalls",
				"vent",
				front2,
				mid,
				0,
				GALLERY + 2,
				GALLERY + 4.6,
				0,
				0.3,
				5,
				Shared.SHUTTER,
				{ material = "DiamondPlate", solid = false }
			)
		else
			on(
				"UnderWalls",
				"plate",
				front2,
				mid,
				0,
				GALLERY + 0.4,
				GALLERY + 5.4,
				0,
				0.2,
				7,
				Shared.PATCH[i % 4 + 1],
				{ material = "Metal", solid = false }
			)
		end
		on("Glow", "kerb line", front2, mid, 0, -0.9, -0.7, 0, 0.2, 6.6, Shared.ORANGE, GLOW)
	end

	-- A low stone kerb round the street: it gives the ground its scale and lets everyone pass.
	for _, d in { 118 } do
		curve("Edges", "street kerb", d, d + 0.9, -0.2, 0.3, 0, 360, 8, Shared.CONCRETE, DECOR, function(mid)
			return d < Layout.R_T1 and near(mid, Layout.BRIDGES, 20)
		end)
	end

	-- The rift is a deadly drop beside the running routes: a solid parapet 3 studs high all round it, lit on top.
	for _, d in { 150, 177 } do
		curve("Edges", "rift edge", d, d + 2, -1.4, 3, 0, 360, 3, Shared.CONCRETE, nil, function(mid)
			return not rift(165 * cos(rad(mid)), 165 * sin(rad(mid)))
		end)
		-- A long unbroken light rail shows where one can fall.
		curve("Glow", "rift line", d + 0.8, d + 1.2, 3.05, 3.22, 0, 360, 3, Shared.PALE, GLOW, function(mid)
			return not rift(165 * cos(rad(mid)), 165 * sin(rad(mid)))
		end)
	end
	for _, a in { 34, 146, 214, 326 } do
		part(
			"Edges",
			"rift edge",
			{ 30, 4.34, 2 },
			CF.new(165 * cos(rad(a)), 0.8, 165 * sin(rad(a))) * CF.Angles(0, -rad(a), 0),
			Shared.CONCRETE,
			{}
		)
	end
	-- The same parapet along both sides of the four street crossings over the rift.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			-- Its inner face, and which way the street lies from it.
			-- The rings stop short of the crossings and leave a hole in the road at their ends: blocks close them.
			-- Their sides stand a little off the road's, so that no two faces share a plane.
			for _, c in { { 149.9, 152.05, 16, 20 }, { 171.95, 174.05, 40, 46 } } do
				box(
					"Edges",
					"rift edge",
					sx * c[1],
					-9.9,
					sz * c[3],
					sx * c[2],
					2.95,
					sz * c[4],
					Shared.CONCRETE,
					{}
				)
			end
			for _, side in { { 20, 1 }, { 40, -1 } } do
				local z, way = side[1], side[2]
				local x0, x1 = math.sqrt(151 ^ 2 - z ^ 2), math.sqrt(178 ^ 2 - z ^ 2)
				local far, mid = z + way * 1.6, z + way * 0.8
				box(
					"Edges",
					"rift edge",
					sx * x0,
					-1.4,
					sz * (z - way * 0.1),
					sx * x1,
					3,
					sz * far,
					Shared.CONCRETE,
					{}
				)
				box(
					"Glow",
					"rift line",
					sx * x0,
					3.05,
					sz * (mid - 0.2),
					sx * x1,
					3.22,
					sz * (mid + 0.2),
					Shared.PALE,
					GLOW
				)
			end
		end
	end
end
