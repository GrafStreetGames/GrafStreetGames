--!strict
-- The old street and the sunken plaza: dark road with wet patches, lane paint, drains, gutters and lit channels, the
-- service tunnel and the walls of the rift with the city that goes on below. Ground that carries players is the same as
-- in the scaffold; everything on top of it lies flat and lets them pass.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local abs = math.abs
	local GALLERY, PLAZA, R_STREET, R_GALLERY, rift, rampHole, dug, radius, around =
		Layout.GALLERY,
		Layout.PLAZA,
		Layout.R_STREET,
		Layout.R_GALLERY,
		Layout.rift,
		Layout.rampHole,
		Layout.dug,
		Layout.radius,
		Layout.around
	local part, box, cells, curve, V, CF = k.part, k.box, k.cells, k.curve, k.V, k.CF
	local hash, DECOR, GLOW = Shared.hash, Shared.DECOR, Shared.GLOW

	local function piers(x: number, z: number, m: number): boolean
		for _, g in Layout.grid do
			if abs(x - g[1]) < g[3] + m and abs(z - g[2]) < g[4] + m then
				return true
			end
		end
		return false
	end
	local function cores(x: number, z: number, m: number): boolean
		local d = radius(x, z)
		if d < Layout.R_T0 - m or d > Layout.R_T1 + m then
			return false
		end
		return Layout.near(math.deg(math.atan2(z, x)) % 360, Layout.BRIDGES, 17 + m / 2)
	end
	local function clear(x: number, z: number): boolean
		return radius(x, z) > R_STREET + 8
			and not around(rift, x, z, 5)
			and not around(rampHole, x, z, 5)
			and not Layout.hit(Layout.solidLow, x, z, 3)
			and not Layout.hit(Layout.wells, x, z, 3)
			and not piers(x, z, 2)
			and not cores(x, z, 3)
	end

	-- Wet road, smooth and dark, with puddles of real water. A puddle is a shallow basin cut out of the floor in 2-stud
	-- steps, so that its outline is irregular and no edge of the water block shows. The marker carries the tag that
	-- src/server/CityPuddles.server.luau fills with terrain water; it reaches into the floor around the basin.
	local DEEP = 0.6
	type Puddle = { x: number, y: number, z: number, blobs: { { number } } }
	local puddles: { Puddle } = {}
	local function open(x: number, z: number): boolean
		return clear(x, z)
			and clear(x + 9, z + 9)
			and clear(x - 9, z - 9)
			and clear(x + 9, z - 9)
			and clear(x - 9, z + 9)
	end
	local function puddle(x: number, y: number, z: number): boolean
		for _, p in puddles do
			if p.y == y and abs(p.x - x) < 20 and abs(p.z - z) < 20 then
				return false
			end
		end
		x, z = math.floor(x / 2 + 0.5) * 2, math.floor(z / 2 + 0.5) * 2
		local h, g = hash(x, z), hash(z, x)
		table.insert(puddles, {
			x = x,
			y = y,
			z = z,
			blobs = {
				{ x, z, 3.5 + h * 2, 3 + g * 2 },
				{ x + (h - 0.5) * 7, z + 3 + g * 2, 2.5 + g * 1.5, 2.2 + h },
				{ x - (g - 0.5) * 7, z - 3 - h * 2, 2 + h, 2.5 + g },
			},
		})
		return true
	end
	-- In front of the signs first, then beyond the lamps: a light stands behind the water as one walks up.
	for _, sign in Layout.signs do
		local n = Layout.WAY[sign.face]
		local x, z = sign.at[1] + n[1] * 11, sign.at[2] + n[2] * 11
		if open(x, z) then
			puddle(x, 0, z)
		end
	end
	for _, lamp in Shared.lamps() do
		local way = lamp.way
		local x, z = lamp.x + (if way then way[1] * 8 else 5), lamp.z + (if way then way[2] * 8 else 3)
		if #puddles < 26 and open(x, z) then
			puddle(x, 0, z)
		end
	end
	for i = 0, 7 do
		local a = math.rad(i * 45 + 11)
		-- A water block is one terrain voxel deep, more than the gallery slab: none over the service tunnel.
		local x, z = 91 * math.cos(a), 91 * math.sin(a)
		local over = false
		for dx = -12, 12, 4 do
			for dz = -12, 12, 4 do
				over = over or Layout.tunnel(x + dx, z + dz)
			end
		end
		if not over then
			puddle(x, GALLERY, z)
		end
		if i % 2 == 0 then
			puddle(46 * math.cos(a + 0.35), PLAZA, 46 * math.sin(a + 0.35))
		end
	end
	local function stone(x: number, z: number, y: number): string
		for _, p in puddles do
			if p.y ~= y or abs(x - p.x) > 12 or abs(z - p.z) > 12 then
				continue
			end
			for _, b in p.blobs do
				if ((x - b[1]) / b[3]) ^ 2 + ((z - b[2]) / b[4]) ^ 2 < 1 then
					return "bed"
				end
			end
		end
		return "road"
	end
	local function floor(kind: string, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
		local bed = kind == "bed"
		box(
			"UnderFloor",
			if bed then "puddle bed" else "road",
			x0,
			y0,
			z0,
			x1,
			if bed then y1 - DEEP else y1,
			z1,
			if bed then Shared.BED else Shared.ROAD,
			{ material = "SmoothPlastic" }
		)
	end
	for _, p in puddles do
		local marker = box(
			"UnderFloor",
			"puddle",
			p.x - 10,
			p.y - DEEP,
			p.z - 10,
			p.x + 10,
			p.y - DEEP + 0.3,
			p.z + 10,
			Shared.BED,
			{ clear = 1, solid = false, shadow = false }
		)
		marker:AddTag("CityPuddle")
	end
	cells(2, Layout.X0, Layout.Z0, Layout.NX, Layout.NZ, function(x, z)
		if radius(x, z) < R_STREET or rift(x, z) or rampHole(x, z) then
			return nil
		end
		return stone(x, z, 0)
	end, function(kind, x0, z0, x1, z1)
		floor(kind, x0, -10, z0, x1, 0, z1)
	end)
	cells(2, -110, -110, 110, 110, function(x, z)
		local d = radius(x, z)
		return d > R_GALLERY and d < R_STREET and stone(x, z, GALLERY)
	end, function(kind, x0, z0, x1, z1)
		floor(kind, x0, GALLERY - 2, z0, x1, GALLERY, z1)
	end)
	cells(2, -230, -110, 230, 110, function(x, z)
		return dug(x, z) and not (abs(x) > 186) and stone(x, z, PLAZA)
	end, function(kind, x0, z0, x1, z1)
		floor(kind, x0, PLAZA - 3, z0, x1, PLAZA, z1)
	end)

	-- Blue air across the long streets, at their ends and two thirds along: the end of every long view is pale.
	for i, at in
		{
			{ 0, -350 },
			{ 0, -255 },
			{ 0, 255 },
			{ 0, 350 },
			{ -94, -335 },
			{ -94, -240 },
			{ 94, 240 },
			{ 94, 335 },
			{ 250, -95 },
			{ -250, 95 },
			{ 300, 245 },
			{ -300, -245 },
		}
	do
		local x, z = at[1], at[2]
		local root = box(
			"Daylight",
			"haze root",
			x - 0.2,
			21,
			z - 0.2,
			x + 0.2,
			21.4,
			z + 0.2,
			{ 0, 0, 0 },
			{ clear = 1, solid = false, shadow = false }
		)
		Shared.haze(k, root, V.new(x - 17, 6, z), V.new(x + 17, 6, z), 13, if i % 3 == 0 then 0.84 else 0.8)
	end
	-- And one along the ring street, which looks east and west.
	for _, at in { { -20, -150 }, { 20, 150 }, { -340, -50 }, { 340, 50 }, { -404, 0 }, { 404, 0 } } do
		local x, z = at[1], at[2]
		local root = box(
			"Daylight",
			"haze root",
			x - 0.2,
			21,
			z - 0.2,
			x + 0.2,
			21.4,
			z + 0.2,
			{ 0, 0, 0 },
			{ clear = 1, solid = false, shadow = false }
		)
		Shared.haze(k, root, V.new(x, 6, z - 17), V.new(x, 6, z + 17), 13, 0.82)
	end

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
			if kind == "rift wall" then { 60, 56, 74 } else { 86, 58, 56 },
			{ material = "Concrete" }
		)
	end)
	for _, s in { -1, 1 } do
		-- Parapets of the tunnel bridge over the rift, ramp back to the street, walls of the ramp cut.
		for _, q in { { 6, 7 }, { 25, 26 } } do
			box(
				"UnderWalls",
				"bridge parapet",
				s * 151,
				PLAZA,
				s * q[1],
				s * 179,
				PLAZA + 3,
				s * q[2],
				Shared.CONCRETE
			)
			box(
				"Glow",
				"bridge line",
				s * 152,
				PLAZA + 3,
				s * (q[1] + 0.3),
				s * 178,
				PLAZA + 3.2,
				s * (q[2] - 0.3),
				Shared.PALE,
				GLOW
			)
		end
		local a, b = V.new(s * 186, PLAZA, s * 16), V.new(s * 226, 0, s * 16)
		part(
			"UnderFloor",
			"tunnel ramp",
			{ 20, 2, (b - a).Magnitude },
			CF.lookAt((a + b) / 2, b) * CF.new(0, -1, 0),
			Shared.CONCRETE,
			{ material = "DiamondPlate" }
		)
		box("UnderWalls", "ramp parapet", s * 193, 0, s * 4.5, s * 226, 3.5, s * 6, Shared.CONCRETE)
		box("UnderWalls", "ramp parapet", s * 193, 0, s * 26, s * 226, 3.5, s * 27.5, Shared.CONCRETE)
		box("UnderWalls", "ramp parapet", s * 191.5, 0, s * 4.5, s * 193, 3.5, s * 27.5, Shared.CONCRETE)
		for _, z in { 5.25, 26.75 } do
			box("Edges", "coping", s * 193.1, 3.5, s * (z - 1), s * 226.3, 3.9, s * (z + 1), Shared.STEEL, {
				material = "Metal",
			})
		end
		-- Guide lights in the floor of the service tunnel and ribs on its walls.
		for x = 78, 182, 8 do
			local z = if x < 124 then 0 else 16
			box(
				"Glow",
				"tunnel stripe",
				s * x,
				PLAZA,
				s * (z - 0.25),
				s * (x + 3),
				PLAZA + 0.12,
				s * (z + 0.25),
				Shared.AMBER,
				GLOW
			)
		end
	end

	-- Drains and covers: dark slotted steel, so that the road has a scale.
	local drains = 0
	for i = -12, 12 do
		for j = -12, 12 do
			local x = i * 29 + math.floor(hash(i, j) * 13) - 6
			local z = j * 31 + math.floor(hash(j, i) * 11) - 5
			if drains < 20 and hash(i + 3, j - 7) > 0.45 and radius(x, z) < 300 and clear(x, z) then
				drains += 1
				box("UnderFloor", "drain", x - 2, 0, z - 1.4, x + 2, 0.08, z + 1.4, Shared.TRIM, {
					material = "Metal",
					solid = false,
				})
				local slot = box(
					"UnderFloor",
					"slot",
					x - 0.3,
					0.08,
					z - 1.1,
					x + 0.3,
					0.14,
					z + 1.1,
					{ 6, 6, 8 },
					DECOR
				)
				if drains % 5 == 1 then
					Shared.steam(k, slot, 1.8)
				end
			end
		end
	end

	-- Water channels as rings of smooth wet stone with a thin light on the inner lip. Real water needs the terrain.
	for _, c in { { 33, PLAZA }, { 68, PLAZA }, { 59, GALLERY }, { 101, GALLERY } } do
		local d, y = c[1], c[2]
		local function skip(mid: number): boolean
			if d == 33 then
				return Layout.near(mid, Layout.DIAGONALS, 16) or Layout.near(mid, Layout.STAIRS8, 3)
			elseif d == 68 then
				return Layout.near(mid, { 0, 180 }, 9)
			end
			return Layout.near(mid, Layout.STAIRS8, if d > 80 then 6 else 8)
				or Layout.near(mid, { 135, 315 }, 24)
		end
		curve("UnderFloor", "channel", d - 1.6, d + 1.6, y - 0.2, y + 0.11, 0, 360, 10, { 10, 16, 24 }, {
			material = "SmoothPlastic",
			solid = false,
			shadow = false,
		}, skip)
		for _, e in { -1, 1 } do
			curve(
				"UnderFloor",
				"kerb",
				d + e * 1.6 - 0.35,
				d + e * 1.6 + 0.35,
				y - 0.25,
				y + 0.24,
				0,
				360,
				10,
				Shared.STEEL,
				{
					material = "Metal",
					solid = false,
					shadow = false,
				},
				skip
			)
		end
		curve(
			"Glow",
			"channel light",
			d - 1.3,
			d - 1.12,
			y,
			y + 0.16,
			0,
			360,
			10,
			if y == PLAZA then Shared.CYAN else Shared.ORANGE,
			GLOW,
			function(mid)
				return skip(mid) or math.floor(mid / 10) % 4 == 3
			end
		)
	end

	-- The rift: the sides of the tunnel bridge carry the windows of the city below, with a dim glow far down.
	for _, sx in { -1, 1 } do
		for _, zs in { { 20, -1 }, { -20, 1 }, { 40, 1 }, { -40, -1 } } do
			local z, out = zs[1], zs[2]
			-- The sides at z = 20 and 40 face into the holes of the rift.
			for row = 0, 1 do
				local y = -16 - row * 7
				for i = 0, 6 do
					if hash(sx * 40 + z + i, row) > 0.62 then
						local x = 154 + i * 3.6
						box(
							"Glow",
							"deep window",
							sx * x,
							y,
							z,
							sx * (x + 1.6),
							y + 2.4,
							z + out * 0.2,
							if row == 2 then Shared.RED else Shared.AMBER,
							GLOW
						)
					end
				end
			end
		end
		for i = 0, 3 do
			local a = math.rad((if sx > 0 then 0 else 180) + ({ -22, -5, 5, 22 })[i + 1])
			local x, z = 165 * math.cos(a), 165 * math.sin(a)
			local root = box(
				"Daylight",
				"deep glow",
				x - 0.3,
				-60,
				z - 0.3,
				x + 0.3,
				-59.4,
				z + 0.3,
				{ 0, 0, 0 },
				{
					clear = 1,
					solid = false,
					shadow = false,
				}
			)
			local rgb = if i % 2 == 0 then Shared.TEAL else Shared.FIRE
			Shared.shaft(k, root, V.new(x, -58, z), V.new(x, -6, z), 30, 20, rgb, 0.45)
		end
		for i = 0, 5 do
			local a = math.rad((if sx > 0 then 0 else 180) - 25 + i * 10)
			part(
				"Glow",
				"deep lane",
				{ 0.8, 0.5, 18 },
				CF.new(165 * math.cos(a), -66 + (i % 2) * 3, 165 * math.sin(a)) * CF.Angles(0, -a, 0),
				if i % 3 == 0 then Shared.CYAN else Shared.ORANGE,
				GLOW
			)
		end
	end
end
