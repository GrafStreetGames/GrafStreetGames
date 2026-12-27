--!strict
-- The old street and the sunken plaza: asphalt slabs with wet patches, lane paint, kerbs, gutters and lit channels, the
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

	-- The street: worn asphalt in slabs, with joints, kerbs and gutters along the walls, patches and lane paint. Wet
	-- places are round and uneven; where water stands it is a shallow basin with real terrain water in it. The basin is
	-- a plain rectangle, round discs of wet stone lie over its corners and edges and hide them. The marker carries the
	-- tag that src/server/CityPuddles.server.luau fills with terrain water; it reaches into the floor around the basin.
	local DEEP = 0.6
	type Puddle = { x: number, y: number, z: number, hx: number, hz: number }
	local puddles: { Puddle } = {}
	local function open(x: number, z: number): boolean
		return clear(x, z)
			and clear(x + 7, z + 7)
			and clear(x - 7, z - 7)
			and clear(x + 7, z - 7)
			and clear(x - 7, z + 7)
	end
	local function puddle(x: number, y: number, z: number)
		for _, p in puddles do
			if p.y == y and abs(p.x - x) < 22 and abs(p.z - z) < 22 then
				return
			end
		end
		x, z = math.floor(x / 2 + 0.5) * 2, math.floor(z / 2 + 0.5) * 2
		local h, g = hash(x, z), hash(z, x)
		table.insert(puddles, { x = x, y = y, z = z, hx = 6, hz = 4 })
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
		local x, z = lamp.x + (if way then way[1] * 9 else 5), lamp.z + (if way then way[2] * 9 else 3)
		if #puddles < 13 and open(x, z) then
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
		if not over and i % 2 == 1 then
			puddle(x, GALLERY, z)
		end
		if i % 4 == 0 then
			puddle(46 * math.cos(a + 0.35), PLAZA, 46 * math.sin(a + 0.35))
		end
	end
	local function inBasin(x: number, z: number, y: number): boolean
		for _, p in puddles do
			if p.y == y and abs(x - p.x) < p.hx and abs(z - p.z) < p.hz then
				return true
			end
		end
		return false
	end
	local function stone(x: number, z: number, y: number): string
		return if inBasin(x, z, y) then "bed" else "road"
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
			{
				material = if bed then "SmoothPlastic" else Shared.ROAD_MATERIAL,
				shine = if bed then nil else Shared.ROAD_SHINE,
			}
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

	-- A round, flat film of wet stone. The smooth kind is faint, so that the joints below show through it. The rim kind
	-- is the road's own grain, darker: it soaks the edge of a basin.
	local wetCount = 0
	local function disc(x: number, y: number, z: number, across: number, soaked: boolean?)
		wetCount += 1
		part(
			"UnderFloor",
			"wet",
			{ 0.08, across, across },
			CF.new(x, y + 0.05 + (wetCount % 4) * 0.022, z) * CF.Angles(0, 0, math.rad(90)),
			if soaked then Shared.SOAKED else Shared.WET,
			{
				material = if soaked then Shared.ROAD_MATERIAL else "SmoothPlastic",
				shape = "Cylinder",
				clear = if soaked then nil else 0.25,
				solid = false,
				shadow = false,
			}
		)
	end
	-- Overlapping rounds all the way along the edge of a basin: the water gets a round, uneven outline.
	for _, p in puddles do
		local function rim(dx: number, dz: number, least: number)
			disc(p.x + dx, p.y, p.z + dz, least + hash(p.x + dx, p.z + dz) * 1.2, true)
		end
		for _, s in { -1, 1 } do
			for _, t in { -1, 1 } do
				rim(s * (p.hx - 0.4), t * (p.hz - 0.4), 3.6)
			end
			for t = -1, 1 do
				rim(t * p.hx * 0.45, s * (p.hz + 0.1), if t == 0 then 3 else 3.6)
			end
			rim(s * (p.hx + 0.1), 0, 3.8)
		end
	end

	-- What is open road at a spot of the street: somewhere to draw on.
	local function street(x: number, z: number): boolean
		return radius(x, z) > R_STREET + 1
			and abs(x) < 434
			and not (abs(x) < 72 and abs(z) > 366)
			and not rift(x, z)
			and not around(rift, x, z, 2)
			and not rampHole(x, z)
			and not Layout.hit(Layout.solidLow, x, z, 0)
			and not inBasin(x, z, 0)
	end
	-- Where players walk and fight: fine detail goes only there.
	local function walked(x: number, z: number): boolean
		local ax, az = abs(x), abs(z)
		return radius(x, z) < 225
			or Layout.court(x, z) < 70
			or (ax < 30 and az < 330)
			or (ax > 80 and ax < 110 and az > 120 and az < 270)
			or (ax > 215 and ax < 270 and az < 190)
	end

	-- Puddle films beyond the walls' signs and under the lamps, where their light falls.
	local films = 0
	local function film(x: number, z: number)
		if
			films >= 8 or not (street(x, z) and street(x + 5, z) and street(x - 5, z) and street(x, z + 5))
		then
			return
		end
		films += 1
		local h, g = hash(x, z), hash(z, x)
		disc(x, 0, z, 5 + h * 3)
		disc(x + 2 + g * 2, 0, z + (h - 0.5) * 5, 3 + g * 2)
		disc(x - 2 - h * 2, 0, z - (g - 0.5) * 5, 2 + h * 2)
	end
	for _, sign in Layout.signs do
		local n = Layout.WAY[sign.face]
		film(sign.at[1] + n[1] * 6, sign.at[2] + n[2] * 6 + 4)
	end
	for _, lamp in Shared.lamps() do
		local way = lamp.way
		if walked(lamp.x, lamp.z) then
			film(lamp.x + (if way then way[1] * 5 else -3), lamp.z + (if way then way[2] * 5 else 4))
		end
	end

	-- Slab joints: long dark lines, cut where something else lies.
	local function line(alongX: boolean, at: number, from: number, to: number)
		local start: number? = nil
		for t = from, to + 2, 2 do
			local x, z = if alongX then t + 1 else at, if alongX then at else t + 1
			if t < to and walked(x, z) and street(x, z) then
				start = start or t
			elseif start then
				if t - start >= 4 then
					local x0, x1 =
						if alongX then start + 0.07 else at - 0.09, if alongX then t - 0.07 else at + 0.09
					local z0, z1 =
						if alongX then at - 0.09 else start + 0.07, if alongX then at + 0.09 else t - 0.07
					-- The two directions lie at different heights, so that no two faces share a plane.
					local top = if alongX then 0.19 else 0.22
					box("UnderFloor", "joint", x0, -0.05, z0, x1, top, z1, Shared.JOINT, DECOR)
				end
				start = nil
			end
		end
	end
	for x = -420, 420, 16 do
		line(false, x + 3, -450, 450)
	end
	for z = -444, 444, 14 do
		line(true, z + 1, -434, 434)
	end
	-- And on the round floors: spokes.
	for i = 0, 23 do
		local a = math.rad(i * 15 + 4)
		for _, ring in { { R_GALLERY + 3, R_STREET - 10, GALLERY }, { 36, 50, PLAZA } } do
			local d, y = (ring[1] + ring[2]) / 2, ring[3]
			local x, z = d * math.cos(a), d * math.sin(a)
			if not inBasin(x, z, y) and not (y == GALLERY and Layout.tunnel(x, z)) then
				part(
					"UnderFloor",
					"joint",
					{ ring[2] - ring[1], 0.27, 0.22 },
					CF.new(x, y + 0.085, z) * CF.Angles(0, -a, 0),
					Shared.JOINT,
					DECOR
				)
			end
		end
	end

	-- Repaired squares in three dark tones.
	local patched = 0
	for i = -16, 16 do
		for j = -18, 18 do
			local x = i * 23 + math.floor(hash(i, j) * 9) + 0.04
			local z = j * 21 + math.floor(hash(j, i) * 9) + 0.04
			local wide, long = 3 + math.floor(hash(i + 5, j) * 4), 2.5 + math.floor(hash(i, j + 5) * 4)
			if
				patched < 30
				and hash(i - 3, j + 11) > 0.55
				and walked(x, z)
				and street(x + wide, z + long)
				and street(x - wide, z - long)
				and street(x + wide, z - long)
				and street(x - wide, z + long)
			then
				patched += 1
				local tone = Shared.ROAD_PATCH[patched % 3 + 1]
				box("UnderFloor", "patch", x - wide, -0.05, z - long, x + wide, 0.26, z + long, tone, {
					material = if patched % 3 == 2 then "Slate" else Shared.ROAD_MATERIAL,
					solid = false,
					shadow = false,
				})
			end
		end
	end

	-- Worn lane paint down the streets one walks, the same in both halves.
	for _, lane in { { 2, 120, 360 }, { -94, 130, 262 }, { 250, -186, -44 }, { -150, 6, 6 } } do
		for t = lane[2], lane[3], 11 do
			for _, s in { -1, 1 } do
				local x, z = s * lane[1], s * t
				if hash(x, z) < 0.8 and street(x, z - 3) and street(x, z + 3) then
					local long = 2 + hash(z, x) * 1.2
					box(
						"UnderFloor",
						"paint",
						x - 0.22,
						0,
						z - long,
						x + 0.22,
						0.3,
						z + long,
						Shared.PAINT,
						DECOR
					)
				end
			end
		end
	end

	-- Along every wall a raised kerb of pale stone, and a dark gutter with drain grates before it.
	local _, long = Shared.walls()
	local grates = 0
	for _, run in long do
		local a0, a1 = run.at - run.wide / 2, run.at + run.wide / 2
		if not walked(run.x, run.z) then
			continue
		end
		Shared.slab(
			k,
			"UnderFloor",
			"pavement",
			run,
			a0 + 0.23,
			a1 - 0.23,
			-0.08,
			0.34,
			0,
			2.3,
			Shared.PAVEMENT,
			{
				material = "Slate",
				solid = false,
				shadow = false,
			}
		)
		Shared.slab(
			k,
			"UnderFloor",
			"gutter",
			run,
			a0 + 0.31,
			a1 - 0.31,
			-0.06,
			0.16,
			2.3,
			3.3,
			Shared.JOINT,
			DECOR
		)
		if run.wide >= 14 and grates < 16 then
			grates += 1
			local at = run.at + (hash(run.x, run.z) - 0.5) * (run.wide - 8)
			Shared.slab(
				k,
				"UnderFloor",
				"grate",
				run,
				at - 1.6,
				at + 1.6,
				-0.05,
				0.29,
				2.35,
				3.25,
				Shared.STEEL,
				{
					material = "DiamondPlate",
					solid = false,
					shadow = false,
				}
			)
		end
	end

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

	-- A solid parapet along the straight edges of the rift's holes, with a hazard-yellow top: nobody walks in.
	for _, sx in { -1, 1 } do
		for _, z in { 21, 37.6, -22.4, -39 } do
			local zm = math.abs(z + 0.7)
			local x0, x1 = math.sqrt(152 ^ 2 - zm ^ 2), math.sqrt(177 ^ 2 - zm ^ 2)
			box("Edges", "rift parapet", sx * x0, -1.4, z, sx * x1, 2.8, z + 1.4, Shared.CONCRETE)
			box(
				"Edges",
				"rift coping",
				sx * (x0 + 0.1),
				2.8,
				z - 0.1,
				sx * (x1 - 0.1),
				3.1,
				z + 1.5,
				Shared.STEEL,
				{
					material = "Metal",
				}
			)
			box(
				"Glow",
				"rift hazard",
				sx * (x0 + 1),
				3.1,
				z + 0.5,
				sx * (x1 - 1),
				3.24,
				z + 0.9,
				Shared.AMBER,
				GLOW
			)
		end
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
