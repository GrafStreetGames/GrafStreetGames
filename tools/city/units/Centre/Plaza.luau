--!strict
-- What the centre adds to the sunken plaza with objective B and to the two flights: inlaid stone, warm slats on the
-- arcade wall behind the fighters, lamps under the gallery edge, and light and rails on the flights. Floors, walls and
-- stairs themselves belong to Under and Play; everything here lies on them.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Rails = require("../../../look/rails")

local INLAY = { 112, 112, 124 }
local SLAT = { 176, 112, 64 }
local COOL = { 46, 146, 158 }

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local PLAZA, GALLERY, UP, R_GALLERY, R_ARCADE, near, DIAGONALS =
		Layout.PLAZA,
		Layout.GALLERY,
		Layout.UP,
		Layout.R_GALLERY,
		Layout.R_ARCADE,
		Layout.near,
		Layout.DIAGONALS
	local part, curve, V, CF = k.part, k.curve, k.V, k.CF
	local flat = { material = "SmoothPlastic", solid = false, shadow = false }
	local function polar(r: number, a: number, y: number): any
		return CF.new(r * cos(rad(a)), y, r * sin(rad(a))) * CF.Angles(0, -rad(a), 0)
	end
	local function lit(p: any, role: string, at: number)
		p:AddTag("CityHologram")
		p:SetAttribute("Glow", role)
		p:SetAttribute("At", at % 1)
	end

	-- Inlays: two bands of wet dark stone round the column, spokes of pale stone, and a cool line round B that runs.
	curve("PlazaFloor", "inlay", 17, 22, PLAZA - 0.2, PLAZA + 0.12, 0, 360, 11.25, { 34, 36, 46 }, flat, nil)
	curve("PlazaFloor", "inlay edge", 22, 23, PLAZA - 0.2, PLAZA + 0.22, 0, 360, 7.5, INLAY, flat, nil)
	for i = 0, 7 do
		local a = i * 45 + 22.5
		part("PlazaFloor", "spoke", { 46, 0.3, 1.2 }, polar(46.5, a, PLAZA + 0.02), INLAY, flat)
		for _, e in { -1, 1 } do
			part(
				"PlazaFloor",
				"chevron",
				{ 5, 0.3, 0.8 },
				polar(43, a + e * 2.6, PLAZA + 0.06) * CF.Angles(0, rad(e * 35), 0),
				{ 190, 150, 80 },
				flat
			)
		end
	end
	for i = 0, 47 do
		local a = i * 7.5 + 3.75
		if i % 3 ~= 2 then
			lit(
				part("Glow", "plaza line", { 0.4, 0.2, 4.4 }, polar(37, a, PLAZA + 0.16), COOL, Palette.GLOW),
				"line",
				a / 360
			)
		end
	end
	-- Warm slats on the arcade wall, in bays of three: the lit wall behind whoever stands on the plaza.
	for bay = 0, 23 do
		local a = bay * 15 + 7.5
		if not near(a, { 0, 180 }, 15) and not near(a, DIAGONALS, 6) then
			for n = -1, 1 do
				part(
					"PlazaWall",
					"slat",
					{ 0.2, 9, 0.5 },
					polar(R_ARCADE - 1.15, a + n * 1.5, PLAZA + 7),
					SLAT,
					Palette.GLOW
				)
			end
			part(
				"PlazaWall",
				"slat frame",
				{ 0.5, 0.6, 7 },
				polar(R_ARCADE - 1.2, a, PLAZA + 11.9),
				Palette.STEEL,
				{ material = "Metal", solid = false }
			)
			part(
				"PlazaWall",
				"slat frame",
				{ 0.5, 0.6, 7 },
				polar(R_ARCADE - 1.2, a, PLAZA + 2.1),
				Palette.STEEL,
				{ material = "Metal", solid = false }
			)
		end
	end
	-- Lamps hung under the gallery edge light the floor between the stairs.
	for i = 0, 5 do
		local a = i * 60 + 75
		if near(a, DIAGONALS, 9) then
			a += 12
		end
		local lamp = part(
			"Glow",
			"gallery lamp",
			{ 0.8, 0.5, 3 },
			polar(R_GALLERY + 3.4, a, GALLERY - 2.4),
			Palette.WARM,
			Palette.GLOW
		)
		k.light(lamp, Palette.WARM, 44, 1.3, i == 0 or i == 3)
	end

	-- The plaza stairs are solid: panel ribs and a low light line break up their tall sides.
	for _, deg in DIAGONALS do
		local a = rad(deg)
		local out, along = V.new(cos(a), 0, sin(a)), V.new(-sin(a), 0, cos(a))
		local low = out * 28 + V.new(0, PLAZA, 0)
		local top = low + out * 25 + V.new(0, 16, 0)
		local run = CF.lookAt((low + top) / 2, top)
		for _, s in { -1, 1 } do
			part(
				"Stairs",
				"side light",
				{ 0.15, 0.3, (top - low).Magnitude - 2 },
				run * CF.new(s * 7.08, 1.2, 0),
				{ 150, 104, 62 },
				Palette.GLOW
			)
			for _, u in { 9, 13, 17, 21 } do
				local high = u * 16 / 25 - 3
				local at = low + out * u + along * (s * 6.2) + V.new(0, high / 2, 0)
				part(
					"Stairs",
					"side rib",
					{ 0.4, high, 1 },
					CF.lookAlong(at, out),
					Palette.STEEL,
					{ material = "Metal", solid = false }
				)
			end
			local at = low + out * 17 + along * (s * 6.12) + V.new(0, 3, 0)
			part("Stairs", "side band", { 0.2, 0.3, 14 }, CF.lookAlong(at, out), COOL, Palette.GLOW)
		end
	end

	-- The two long flights: a light line along each side, a steel spine below, rails round the landing.
	local rails = k.look("Rails")
	for _, deg in { 135, 315 } do
		local a = rad(deg)
		local out, along = V.new(cos(a), 0, sin(a)), V.new(-sin(a), 0, cos(a))
		local base = out * 71 - along * 36 + V.new(0, GALLERY, 0)
		local top = base + along * 72 + V.new(0, 36, 0)
		local run = CF.lookAt((base + top) / 2, top)
		local long = (top - base).Magnitude
		for _, s in { -1, 1 } do
			part(
				"Stairs",
				"flight light",
				{ 0.15, 0.3, long - 1 },
				run * CF.new(s * 5.08, 2.4, 0),
				{ 176, 122, 70 },
				Palette.GLOW
			)
			part(
				"Stairs",
				"flight coping",
				{ 1.3, 0.3, long },
				run * CF.new(s * 4.5, 3.55, 0),
				Palette.STEEL,
				{ material = "Metal", solid = false }
			)
		end
		part(
			"Stairs",
			"flight spine",
			{ 3, 1, long - 8 },
			run * CF.new(0, -3.4, 2),
			Palette.STEEL,
			{ material = "Metal", solid = false }
		)
		local function spot(radial: number, offset: number): { number }
			local p = out * radial + along * offset
			return { p.X, UP + 0.05, p.Z }
		end
		Rails.run(rails, { spot(66.4, 36.2), spot(66.4, 44.1), spot(83, 44.1) }, { to = "wall" })
		Rails.run(rails, { spot(76.4, 35.9), spot(83, 35.9) }, { to = "wall" })
	end
end
