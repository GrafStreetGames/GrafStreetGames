--!strict
-- The underside of the upper city: dark slab, heavy beams over the piers, cross ribs, ducts hung on straps, and steel
-- bars in the grates through which daylight falls.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local floorKind, GRATE, UP, UNDER, X0, Z0, NX, NZ, radius, hit =
		Layout.floorKind,
		Layout.GRATE,
		Layout.UP,
		Layout.UNDER,
		Layout.X0,
		Layout.Z0,
		Layout.NX,
		Layout.NZ,
		Layout.radius,
		Layout.hit
	local box, cells, V = k.box, k.cells, k.V
	local hash, DECOR = Shared.hash, Shared.DECOR

	cells(2, X0, Z0, NX, NZ, floorKind, function(kind, x0, z0, x1, z1)
		if kind ~= GRATE then
			box(
				"UnderCeiling",
				"ceiling",
				x0,
				UNDER,
				z0,
				x1,
				UP - 1,
				z1,
				{ 128, 130, 150 },
				{ shadow = false }
			)
		end
	end)

	local function under(x: number, z: number): boolean
		local kind = floorKind(x, z)
		return kind ~= nil and kind ~= GRATE and radius(x, z) > 110 and not hit(Layout.solidLow, x, z, 0)
	end
	-- Long beams in line with the piers.
	for i = -10, 10 do
		local x = i * 42
		cells(2, x - 1, Z0, 1, NZ, function(_, z)
			return under(x, z) and "beam"
		end, function(_, _, z0, _, z1)
			if z1 - z0 > 4 then
				box(
					"UnderCeiling",
					"beam",
					x - 0.93,
					UNDER - 1.6,
					z0 + 0.04,
					x + 0.93,
					UNDER + 0.3,
					z1 - 0.04,
					Shared.TRIM,
					{
						material = "Metal",
						solid = false,
						shadow = false,
					}
				)
			end
		end)
	end
	-- Thinner ribs across, only near the middle where one walks under them.
	for j = -4, 3 do
		local z = j * 42 + 21
		cells(2, -260, z - 1, 260, 1, function(x)
			return under(x, z) and "rib"
		end, function(_, x0, _, x1)
			if x1 - x0 > 4 then
				box(
					"UnderCeiling",
					"rib",
					x0 + 0.04,
					UNDER - 0.9,
					z - 0.5,
					x1 - 0.04,
					UNDER + 0.2,
					z + 0.5,
					Shared.STEEL,
					{
						material = "Metal",
						solid = false,
						shadow = false,
					}
				)
			end
		end)
	end
	-- Cable trays and pipe bundles along the long streets, just under the slab.
	for n, line in { -94, 0, 94, -250, 250, -300, 300, -360, 360, -402, 402 } do
		for j, offset in { -4.2, 4.6 } do
			local x = line + offset
			local y = if j == 2 then UNDER - 2.3 else UNDER - 2
			local thick = if j == 2 then 0.9 else 0.45
			cells(2, x - 1, Z0, 1, NZ, function(_, z)
				return under(x, z) and "run"
			end, function(_, _, z0, _, z1)
				if z1 - z0 > 6 then
					box(
						"UnderCeiling",
						"cable run",
						x - thick / 2,
						y,
						z0 + 0.3,
						x + thick / 2,
						y + thick,
						z1 - 0.3,
						if j == 2 then (if n % 2 == 0 then Shared.PIPE2 else Shared.PIPE) else { 12, 12, 16 },
						{ material = "Metal", solid = false, shadow = false }
					)
				end
			end)
		end
	end
	-- Square ducts with flanges, each piece hung from two straps.
	local ducts = 0
	for _, x in { -173, -131, -47, 47, 131, 173 } do
		for z = -336, 320, 24 do
			if ducts < 22 and under(x, z) and under(x, z + 20) and under(x, z + 10) and hash(x, z) > 0.3 then
				ducts += 1
				box(
					"UnderCeiling",
					"duct",
					x + 3.04,
					UNDER - 3,
					z,
					x + 6.04,
					UNDER - 1.2,
					z + 21,
					{ 62, 66, 76 },
					{
						material = "Metal",
						solid = false,
						shadow = false,
					}
				)
				for _, at in { 3, 17 } do
					box(
						"UnderCeiling",
						"flange",
						x + 2.75,
						UNDER - 3.2,
						z + at,
						x + 6.25,
						UNDER - 1.1,
						z + at + 0.6,
						Shared.STEEL,
						DECOR
					)
					box(
						"UnderCeiling",
						"strap",
						x + 4.3,
						UNDER - 1.2,
						z + at + 0.15,
						x + 4.7,
						UNDER + 0.15,
						z + at + 0.45,
						Shared.TRIM,
						DECOR
					)
				end
			end
		end
	end

	-- Bars in the grates: the sky of the upper city shows between them.
	cells(1, -440, -370, 880, 740, function(x, z)
		if floorKind(x, z) ~= GRATE or hit(Layout.solidLow, x, z, 0) then
			return nil
		end
		return math.floor(z) % 11 == 0 and "bar"
	end, function(_, x0, z0, x1, z1)
		box(
			"UnderCeiling",
			"grate bar",
			x0 + 0.2,
			UNDER + 0.2,
			z0 + 0.2,
			x1 - 0.2,
			UNDER + 1,
			z1 - 0.2,
			Shared.STEEL,
			{
				material = "Metal",
				solid = false,
				shadow = true,
			}
		)
	end)
	-- Daylight falls through some of them, and through the courts of A and C.
	local shafts = 0
	for i = -10, 10 do
		for j = -5, 5 do
			local x, z = i * 72 + 34, j * 64 + 32
			if
				shafts < 16
				and floorKind(x, z) == GRATE
				and radius(x, z) < 340
				and not hit(Layout.solidLow, x, z, 3)
			then
				shafts += 1
				local mouth = box(
					"Daylight",
					"shaft",
					x - 0.2,
					UNDER - 0.2,
					z - 0.2,
					x + 0.2,
					UNDER,
					z + 0.2,
					{ 0, 0, 0 },
					{
						clear = 1,
						solid = false,
						shadow = false,
					}
				)
				Shared.shaft(
					k,
					mouth,
					V.new(x, UNDER, z),
					V.new(x - 7, 0, z + 5),
					7,
					13,
					{ 190, 214, 255 },
					0.86
				)
				if shafts % 4 ~= 1 then
					continue
				end
				local spot = k.effect(mouth, "SpotLight", {
					Face = k.r.Enum.NormalId.Bottom,
					Angle = 75,
					Range = 40,
					Brightness = 1.4,
					Color = k.C.fromRGB(196, 216, 255),
					Shadows = false,
				})
				spot.Name = "daylight"
				k.count.lights += 1
			end
		end
	end
	-- The great opening in the middle: soft slanted shafts from the rim down to the gallery and the plaza.
	for i = 0, 6 do
		local a = math.rad(i * 51 + 20)
		local x, z = 80 * math.cos(a), 80 * math.sin(a)
		local mouth = box(
			"Daylight",
			"shaft",
			x - 0.2,
			UNDER - 0.6,
			z - 0.2,
			x + 0.2,
			UNDER - 0.4,
			z + 0.2,
			{ 0, 0, 0 },
			{
				clear = 1,
				solid = false,
				shadow = false,
			}
		)
		local down = if i % 2 == 0 then Layout.GALLERY else Layout.PLAZA
		local reach = if i % 2 == 0 then 66 else 42
		Shared.shaft(
			k,
			mouth,
			V.new(x, UNDER, z),
			V.new(reach * math.cos(a + 0.12), down, reach * math.sin(a + 0.12)),
			6,
			15,
			{ 202, 222, 255 },
			0.88
		)
	end
	for _, s in { -1, 1 } do
		local mouth = box(
			"Daylight",
			"shaft",
			s * 384 - 0.2,
			UP - 1.4,
			-0.2,
			s * 384 + 0.2,
			UP - 1.2,
			0.2,
			{ 0, 0, 0 },
			{
				clear = 1,
				solid = false,
				shadow = false,
			}
		)
		Shared.shaft(
			k,
			mouth,
			V.new(s * 384, UP - 1, 0),
			V.new(s * 384 - 6, 0, 4),
			18,
			24,
			{ 202, 222, 255 },
			0.84
		)
		local spot = k.effect(mouth, "SpotLight", {
			Face = k.r.Enum.NormalId.Bottom,
			Angle = 70,
			Range = 48,
			Brightness = 3,
			Color = k.C.fromRGB(206, 222, 255),
			Shadows = true,
		})
		spot.Name = "daylight"
		k.count.lights += 1
		k.count.shadows += 1
	end
	-- Four shadow lamps at the great opening.
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		local x, z = 86 * math.cos(a), 86 * math.sin(a)
		local mouth = box(
			"Daylight",
			"opening lamp",
			x - 0.5,
			UNDER - 0.5,
			z - 0.5,
			x + 0.5,
			UNDER,
			z + 0.5,
			{ 90, 100, 120 },
			{
				solid = false,
				shadow = false,
			}
		)
		local spot = k.effect(mouth, "SpotLight", {
			Face = k.r.Enum.NormalId.Bottom,
			Angle = 100,
			Range = 56,
			Brightness = 2.2,
			Color = k.C.fromRGB(196, 214, 255),
			Shadows = true,
		})
		spot.Name = "daylight"
		k.count.lights += 1
		k.count.shadows += 1
	end
end
