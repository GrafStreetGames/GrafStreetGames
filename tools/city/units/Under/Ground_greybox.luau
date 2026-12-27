--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Streets, gallery, plaza floor, tunnel and the walls of the pits.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local abs = math.abs
	local GALLERY, PLAZA, R_STREET, R_GALLERY, rift, rampHole, dug, X0, Z0, NX, NZ, around, radius =
		Layout.GALLERY,
		Layout.PLAZA,
		Layout.R_STREET,
		Layout.R_GALLERY,
		Layout.rift,
		Layout.rampHole,
		Layout.dug,
		Layout.X0,
		Layout.Z0,
		Layout.NX,
		Layout.NZ,
		Layout.around,
		Layout.radius
	local WET, ROAD, GRIME = Palette.WET, Palette.ROAD, Palette.GRIME
	local part, box, cells, V, CF = k.part, k.box, k.cells, k.V, k.CF
	cells(2, X0, Z0, NX, NZ, function(x, z)
		if radius(x, z) < R_STREET or rift(x, z) or rampHole(x, z) then
			return nil
		end
		-- Wet lanes along the streets.
		return if (x + 440) % 80 < 26 and (z + 480) % 56 < 30 then "wet" else "road"
	end, function(kind, x0, z0, x1, z1)
		box("UnderFloor", kind, x0, -10, z0, x1, 0, z1, if kind == "wet" then WET else ROAD, {
			material = if kind == "wet" then "SmoothPlastic" else "Concrete",
			shine = if kind == "wet" then 0.06 else 0,
		})
	end)
	cells(2, -110, -110, 110, 110, function(x, z)
		local d = radius(x, z)
		return d > R_GALLERY and d < R_STREET and "gallery"
	end, function(kind, x0, z0, x1, z1)
		box("UnderFloor", kind, x0, GALLERY - 2, z0, x1, GALLERY, z1, GRIME, { material = "Concrete" })
	end)
	cells(2, -230, -110, 230, 110, function(x, z)
		return dug(x, z) and not (abs(x) > 186) and "plaza"
	end, function(kind, x0, z0, x1, z1)
		box("UnderFloor", kind, x0, PLAZA - 3, z0, x1, PLAZA, z1, { 46, 46, 54 }, { material = "Concrete" })
	end)
	cells(2, -240, -120, 240, 120, function(x, z)
		if dug(x, z) then
			return nil
		end
		if not rift(x, z) and around(rift, x, z, 3) then
			return "rift wall"
		end
		return not rift(x, z) and around(dug, x, z, 3) and "pit wall"
	end, function(kind, x0, z0, x1, z1)
		box(
			"UnderWalls",
			kind,
			x0,
			if kind == "rift wall" then -70 else PLAZA,
			z0,
			x1,
			-10,
			z1,
			{ 62, 56, 56 }
		)
	end)
	for _, s in { -1, 1 } do
		-- Parapets of the tunnel bridge over the rift, ramp back to the street, walls of the ramp cut.
		box("UnderWalls", "bridge parapet", s * 151, PLAZA, s * 6, s * 179, PLAZA + 3, s * 7, { 78, 70, 66 })
		box(
			"UnderWalls",
			"bridge parapet",
			s * 151,
			PLAZA,
			s * 25,
			s * 179,
			PLAZA + 3,
			s * 26,
			{ 78, 70, 66 }
		)
		local a, b = V.new(s * 186, PLAZA, s * 16), V.new(s * 226, 0, s * 16)
		part(
			"UnderFloor",
			"tunnel ramp",
			{ 20, 2, (b - a).Magnitude },
			CF.lookAt((a + b) / 2, b) * CF.new(0, -1, 0),
			{ 70, 66, 64 },
			{ material = "Concrete" }
		)
		box("UnderWalls", "ramp parapet", s * 193, 0, s * 4.5, s * 226, 3.5, s * 6, { 78, 70, 66 })
		box("UnderWalls", "ramp parapet", s * 193, 0, s * 26, s * 226, 3.5, s * 27.5, { 78, 70, 66 })
		box("UnderWalls", "ramp parapet", s * 191.5, 0, s * 4.5, s * 193, 3.5, s * 27.5, { 78, 70, 66 })
	end
end
