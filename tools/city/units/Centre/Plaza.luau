--!strict
-- What the centre adds to the sunken plaza with objective B and to the two flights: inlaid stone, warm slats on the
-- arcade wall behind the fighters, lamps under the gallery edge, and light and rails on the flights. Floors, walls and
-- stairs themselves belong to Under and Play; everything here lies on them.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Rails = require("../../../look/rails")
local Under = require("../Under/shared")

local INLAY = { 112, 112, 124 }
local SLAT = { 176, 112, 64 }
local COOL = { 40, 146, 164 }
local WARM_WAY = { 196, 108, 40 }
local DARK = { 60, 64, 82 }
local FIN, DEEP = { 122, 130, 146 }, { 34, 37, 48 }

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

	-- Inlays: two bands of dark stone round the column, and darker stone under the glass, so that the plaza reads as
	-- the night layer from the bright rim. Stepped stone frames the pools that stand on it, a groove holds the ring
	-- of B, and one set of lines shows the ways: cool to the gates and the tunnels, warm to the stairs.
	curve("PlazaFloor", "inlay", 17, 22, PLAZA - 0.2, PLAZA + 0.12, 0, 360, 11.25, { 34, 36, 46 }, flat, nil)
	curve("PlazaFloor", "inlay edge", 22, 23, PLAZA - 0.2, PLAZA + 0.22, 0, 360, 7.5, INLAY, flat, nil)
	-- The basins that Under/Ground cuts into the plaza floor for its puddles: the same places and the same three
	-- ellipses there, or the dark stone here would lie over the water.
	local blobs: { { number } } = {}
	for i = 0, 6, 2 do
		local turn = rad(i * 45 + 11) + 0.35
		local x, z = math.floor(46 * cos(turn) / 2 + 0.5) * 2, math.floor(46 * sin(turn) / 2 + 0.5) * 2
		local h, g = Under.hash(x, z), Under.hash(z, x)
		table.insert(blobs, { x, z, 3.5 + h * 2, 3 + g * 2 })
		table.insert(blobs, { x + (h - 0.5) * 7, z + 3 + g * 2, 2.5 + g * 1.5, 2.2 + h })
		table.insert(blobs, { x - (g - 0.5) * 7, z - 3 - h * 2, 2 + h, 2.5 + g })
	end
	local function basin(x: number, z: number): boolean
		for _, o in blobs do
			if ((x - o[1]) / o[3]) ^ 2 + ((z - o[2]) / o[4]) ^ 2 < 1 then
				return true
			end
		end
		return false
	end
	-- Whether the 2-stud floor step at this place is cut away.
	local function cut(x: number, z: number): boolean
		return basin(math.floor(x / 2) * 2 + 1, math.floor(z / 2) * 2 + 1)
	end
	k.cells(2, -48, -48, 48, 48, function(x, z)
		local d = Layout.radius(x, z)
		return d > 22.6 and d < 47.6 and not cut(x, z) and "dark"
	end, function(_, x0, z0, x1, z1)
		k.box("PlazaFloor", "dark stone", x0, PLAZA - 0.02, z0, x1, PLAZA + 0.05, z1, DARK, flat)
	end)
	-- A stepped stone edge round every basin, one stone along each open step.
	for x = -59, 59, 2 do
		for z = -59, 59, 2 do
			if not cut(x, z) then
				continue
			end
			for n, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local dx, dz = way[1], way[2]
				local mx, mz = x + dx * 1.15, z + dz * 1.15
				if cut(x + dx * 2, z + dz * 2) or math.abs(Layout.radius(mx, mz) - 48) < 2 then
					continue
				end
				part(
					"PlazaFloor",
					"pool kerb",
					{ if dz == 0 then 0.5 else 2.3, 0.5, if dz == 0 then 2.3 else 0.5 },
					CF.new(mx, PLAZA + 0.02 + n * 0.025, mz),
					INLAY,
					flat
				)
			end
		end
	end
	-- The groove of the capture ring (units/Play/Objectives): a dark bed between two stone lips. Where it meets a basin
	-- it runs on as a low causeway over the water.
	local function groove(name: string, r: number, wide: number, top: number, rgb: { number })
		curve(
			"PlazaFloor",
			name,
			r - wide / 2,
			r + wide / 2,
			-- The bed's underside is not in the plane of the lips' undersides.
			PLAZA - (if name == "ring bed" then 0.17 else 0.2),
			PLAZA + top,
			0,
			360,
			5,
			rgb,
			flat,
			nil
		)
	end
	groove("ring bed", 48, 2.6, 0.1, { 24, 26, 34 })
	groove("ring lip", 47.25, 0.56, 0.28, DARK)
	groove("ring lip", 48.75, 0.56, 0.28, DARK)
	local function out(deg: number): any
		return V.new(cos(rad(deg)), 0, sin(rad(deg)))
	end
	-- An arrow head on the floor, its tip `d` studs from the middle, pointing out (1) or in (-1).
	local function arrow(deg: number, d: number, way: number, size: number, rgb: { number })
		local forward = out(deg) * way
		local side = V.new(-forward.Z, 0, forward.X)
		local tip = out(deg) * d + V.new(0, PLAZA + 0.24, 0)
		for n, s in { -1, 1 } do
			local run = (forward + side * s).Unit
			part(
				"PlazaFloor",
				"arrow",
				{ 0.4, 0.2, size },
				CF.lookAlong(tip - run * (size / 2 - 0.2) + V.new(0, (n - 1) * 0.03, 0), run),
				rgb,
				Palette.GLOW
			)
		end
	end
	-- Cool: from the gates of the column (north and south) and out to the tunnels (east and west).
	for _, deg in { 0, 90, 180, 270 } do
		local gate = deg % 180 == 90
		local from = if gate then 16 else 23.4
		local side = V.new(-out(deg).Z, 0, out(deg).X)
		for _, s in { -1, 1 } do
			local mid = out(deg) * ((from + 45.8) / 2) + side * (s * 2.4) + V.new(0, PLAZA + 0.2, 0)
			lit(
				part(
					"Glow",
					"way line",
					{ 0.3, 0.24, 45.8 - from },
					CF.lookAlong(mid, out(deg)),
					COOL,
					Palette.GLOW
				),
				"line",
				deg / 360
			)
		end
		for n = 0, 2 do
			arrow(deg, if gate then 17 + n * 3 else 42 + n * 1.8, if gate then -1 else 1, 2.6, COOL)
		end
	end
	-- Warm: to the foot of each plaza stair.
	for _, deg in DIAGONALS do
		for n = 0, 2 do
			arrow(deg, 24.4 + n * 1.7, 1, 3.4, WARM_WAY)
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
	-- Lamps hung under the gallery edge throw warm and cool pools between the stairs.
	for i = 0, 5 do
		local a = i * 60 + 75
		if near(a, DIAGONALS, 9) then
			a += 12
		end
		local rgb = if i % 2 == 0 then { 255, 158, 92 } else { 66, 220, 236 }
		local lamp = part(
			"Glow",
			"gallery lamp",
			{ 0.8, 0.5, 3 },
			polar(R_GALLERY + 3.4, a, GALLERY - 2.4),
			{ math.floor(rgb[1] * 0.8), math.floor(rgb[2] * 0.8), math.floor(rgb[3] * 0.8) },
			Palette.GLOW
		)
		k.light(lamp, rgb, 40, if i % 2 == 0 then 1.4 else 1.8, i == 0 or i == 3)
	end

	-- The plaza stairs are solid: a steel coping on each parapet and, on both of its faces, four bays of dark panel
	-- between deep ribs, each with a light slot. Nothing on the inner face stands out more than a hand's width.
	for _, deg in DIAGONALS do
		local a = rad(deg)
		local out, along = V.new(cos(a), 0, sin(a)), V.new(-sin(a), 0, cos(a))
		local low = out * 28 + V.new(0, PLAZA, 0)
		local top = low + out * 25 + V.new(0, 16, 0)
		local run = CF.lookAt((low + top) / 2, top)
		local long = (top - low).Magnitude
		local bay = (long - 1) / 4
		local thin = { material = "Metal", solid = false, shadow = false }
		for _, s in { -1, 1 } do
			part("Stairs", "coping", { 1.5, 0.5, long }, run * CF.new(s * 6.5, 3.65, 0), Palette.STEEL, thin)
			-- Faces of the parapet, as offsets from the middle: outer (7) and inner (6).
			for _, face in { { 7, 1, 0.45 }, { 6, -1, 0.2 } } do
				local at, way, proud = face[1], face[2], face[3]
				local function skin(name, deep, high, wide, y, z, rgb, options)
					local x = s * (at + way * deep / 2)
					part("Stairs", name, { deep, high, wide }, run * CF.new(x, y, z), rgb, options)
				end
				skin("panel rail", proud * 0.7, 0.45, long - 1, -2.1, 0, FIN, thin)
				for n = 0, 3 do
					local z = -long / 2 + 0.5 + bay * (n + 0.5)
					skin("side panel", 0.12, 3.9, bay - 1.3, 0.55, z, DEEP, thin)
					skin("panel lip", proud * 0.6, 0.3, bay - 1.3, 2.65, z, FIN, thin)
					skin(
						"slot",
						0.18,
						0.28,
						bay - 2.8,
						1.55,
						z,
						if n % 2 == 0 then { 190, 122, 62 } else COOL,
						Palette.GLOW
					)
					for m = -1, 1 do
						skin("vent", 0.2, 0.2, bay - 3.4, -0.2 + m * 0.55, z, Palette.STEEL, thin)
					end
				end
				for n = 0, 4 do
					local z = -long / 2 + 0.5 + bay * n
					skin("side rib", proud, 5.4, 0.8, 0.35, z, Palette.STEEL, thin)
				end
			end
			-- Below the parapet, on the solid flank of the steps.
			for _, u in { 9, 13, 17, 21 } do
				local high = u * 16 / 25 - 3
				local at = low + out * u + along * (s * 6.4) + V.new(0, high / 2, 0)
				part(
					"Stairs",
					"side pier",
					{ 0.8, high, 1.2 },
					CF.lookAlong(at, out),
					Palette.STEEL,
					{ material = "Metal", solid = false }
				)
			end
			-- Between the piers, in the face of the steps (6 from the middle, inside the parapet's 7): a dark field set
			-- with ribs, and a light slot under the parapet. Each field is as high as its low end allows.
			local function flank(name, deep, u0, u1, y0, y1, rgb, options)
				local at = low
					+ out * ((u0 + u1) / 2)
					+ along * (s * (6 + deep / 2))
					+ V.new(0, (y0 + y1) / 2, 0)
				part("Stairs", name, { deep, y1 - y0, u1 - u0 }, CF.lookAlong(at, out), rgb, options)
			end
			for n, span in { { 6.2, 8.6 }, { 9.4, 12.6 }, { 13.4, 16.6 }, { 17.4, 20.6 }, { 21.4, 24.6 } } do
				local u0, u1 = span[1], span[2]
				local high = u0 * 16 / 25 - 3.3
				if high < 0.6 then
					continue
				end
				flank("flank field", 0.12, u0, u1, 0.4, high, DEEP, thin)
				for y = 1.3, high - 0.5, 1.6 do
					flank("flank rib", 0.4, u0 + 0.2, u1 - 0.2, y, y + 0.4, Palette.STEEL, thin)
				end
				flank("flank sill", 0.55, u0, u1, 0, 0.4, FIN, thin)
				flank("flank cap", 0.55, u0, u1, high, high + 0.35, FIN, thin)
				flank(
					"flank slot",
					0.18,
					u0 + 0.5,
					u1 - 0.5,
					high - 0.55,
					high - 0.3,
					if n % 2 == 0 then { 190, 122, 62 } else COOL,
					Palette.GLOW
				)
			end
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
		-- The landing runs on in line with the flight until it meets the rim of the promenade, so that nobody stops dead
		-- at the top: strips from the end of Play's landing to under the rim's lip.
		for radial = 66, 70, 2 do
			local reach = math.sqrt((Layout.R_RIM - 0.4) ^ 2 - radial ^ 2) + 0.6
			local mid = out * (radial + 1) + along * ((44.5 + reach) / 2) + V.new(0, UP - 0.73, 0)
			part(
				"Stairs",
				"flight head",
				{ 2, 1.5, reach - 44.5 },
				CF.lookAlong(mid, along),
				{ 157, 153, 145 },
				{}
			)
		end
		local function spot(radial: number, offset: number): { number }
			local p = out * radial + along * offset
			return { p.X, UP + 0.05, p.Z }
		end
		Rails.run(rails, { spot(66.4, 36.2), spot(66.4, 51) })
		Rails.run(rails, { spot(76.4, 35.9), spot(83, 35.9) })
	end
end
