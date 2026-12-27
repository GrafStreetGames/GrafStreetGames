--!strict
-- THE TWIN CITY: a small round world. A cool city grows upward from a dark plate in terraced districts with streets and
-- four towers in miniature; a warm city hangs downward below it. Every block stands upright, so both read as cities from
-- above, from afar and from below through the glass roof. Colour changes are played by src/client/CityHologram.
local Kit = require("../../kit")

local Y = 126 -- the plate between the two cities; all of it stays within y 92 to 172 and radius 46
local BODY = 12
local PLATE = 28

-- Neon glows far brighter than its colour: these stay dark, or the districts melt into one blot.
local UP, UP2, UPEDGE = { 0, 62, 82 }, { 0, 94, 110 }, { 104, 186, 194 }
local DOWN, DOWN2, DOWNEDGE = { 112, 46, 0 }, { 146, 72, 4 }, { 204, 140, 42 }
local WIDE = 1.18 -- the little world and its blocks are this much wider than their plan figures
local DARK = { 8, 24, 34 }

return function(k: Kit.Kit)
	local cos, sin, rad, floor = math.cos, math.sin, math.rad, math.floor
	local V, CF = k.V, k.CF
	-- Upright parts are drawn on a plan and widened here. Tilted ones (roads, meridians, scan) pass as they are.
	local function part(group: string, name: string, size: any, cf: any, rgb: any, options: any): any
		if
			cf.UpVector.Y > 0.999
			and name ~= "car"
			and name ~= "tail"
			and name ~= "road"
			and name ~= "scan"
			and name ~= "level"
			and name ~= "halo"
		then
			local p = cf.Position
			cf += V.new(p.X * (WIDE - 1), 0, p.Z * (WIDE - 1))
			size = { size[1] * WIDE, size[2], size[3] * WIDE }
		end
		return k.part(group, name, size, cf, rgb, options)
	end
	local centre = CF.new(0, Y, 0)
	local neon = { material = "Neon", solid = false, shadow = false, far = true }
	local moving = { material = "Neon", solid = false, shadow = false }
	local dark = { material = "SmoothPlastic", solid = false, shadow = false, far = true }
	local seen = { range = 1400, far = true }

	local function polar(r: number, a: number, y: number): any
		return CF.new(r * cos(rad(a)), y, r * sin(rad(a))) * CF.Angles(0, -rad(a), 0)
	end
	-- A part the client script colours: `role` says how it follows the states, `at` where the light wave finds it (0 to 1).
	local function glow(p: any, role: string, at: number): any
		p:AddTag("CityHologram")
		p:SetAttribute("Glow", role)
		p:SetAttribute("At", at % 1)
		return p
	end

	-- The dark heart and plate: they give the picture its contrast against the day sky.
	part("Hologram", "body", { BODY * 2, BODY * 2, BODY * 2 }, centre, DARK, {
		material = "SmoothPlastic",
		shape = "Ball",
		solid = false,
		shadow = false,
		far = true,
	})
	for i, disc in { { PLATE, 0.9, DARK }, { PLATE - 5, 2.2, { 14, 36, 48 } } } do
		part(
			"Hologram",
			"plate",
			{ disc[2], disc[1] * 2 * WIDE, disc[1] * 2 * WIDE },
			CF.new(0, Y + i * 0.02, 0) * CF.Angles(0, 0, rad(90)),
			disc[3],
			{ material = dark.material, shape = "Cylinder", solid = false, shadow = false, far = true }
		)
	end
	for i = 0, 35 do
		local a = i * 10
		local long = 2 * PLATE * math.tan(rad(5)) - 0.5
		glow(
			part("Hologram", "rim", { 0.5, 0.4, long }, polar(PLATE + 0.2, a, Y + 0.5), UPEDGE, neon),
			"rim",
			a / 360
		)
		glow(
			part("Hologram", "rim", { 0.5, 0.4, long }, polar(PLATE + 0.2, a, Y - 0.5), DOWNEDGE, neon),
			"rimUnder",
			-a / 360
		)
	end

	-- The upper city: two rings of districts round four towers. Avenues run along the axes, lanes between the blocks.
	local upper = k.mover("Upper city", centre, { { "spin", Seconds = 70 } }, seen)
	-- One block of a district: walls, and a pale roof that reads from above.
	local function block(group, r0, r1, a0, a1, y0, high, wall, edge, role)
		local mid, r = (a0 + a1) / 2, (r0 + r1) / 2
		local wide = 2 * r * math.tan(rad(a1 - a0) / 2)
		local sign = if role == "upper" then 1 else -1
		glow(
			part(group, "block", { r1 - r0, high, wide }, polar(r, mid, y0 + sign * high / 2), wall, moving),
			role,
			mid / 360
		)
		glow(
			part(
				group,
				"roof",
				{ r1 - r0 + 0.3, 0.45, wide + 0.3 },
				polar(r, mid, y0 + sign * (high + 0.1)),
				edge,
				moving
			),
			role .. "Edge",
			mid / 360
		)
	end
	for district = 0, 7 do
		local a = district * 45
		local tall = { 15, 19, 13, 17, 14, 20, 12, 16 }
		local high = tall[district + 1]
		-- Inner ring: a tower block and a lower neighbour in each district, standing on the plate.
		block(upper, 11.5, 17, a + 5, a + 24, Y + 0.6, high, UP, UPEDGE, "upper")
		block(upper, 12, 16, a + 9, a + 19, Y + high + 1, 3 + district % 3, UP2, UPEDGE, "upper")
		block(upper, 11.5, 15.5, a + 27, a + 41, Y + 0.6, high - 4 - district % 2 * 2, UP2, UPEDGE, "upper")
		glow(
			part(upper, "windows", { 0.25, 0.35, 2.8 }, polar(15.65, a + 34, Y + high * 0.45), UPEDGE, moving),
			"upperEdge",
			(a + 34) / 360
		)
		-- Lit floors up the outer face.
		for floorAt = 1, 2 do
			glow(
				part(
					upper,
					"windows",
					{ 0.25, 0.35, 3.6 },
					polar(17.15, a + 14.5, Y + floorAt * high / 3),
					UPEDGE,
					moving
				),
				"upperEdge",
				(a + 14.5) / 360
			)
		end
	end
	for i = 0, 15 do
		local a = i * 22.5
		local high = 3 + (i * 7 % 11) * 0.75
		block(
			upper,
			20,
			26 - i % 3,
			a + 3,
			a + 19.5,
			Y + 0.6,
			high,
			if i % 2 == 0 then UP else UP2,
			UPEDGE,
			"upper"
		)
	end
	-- The ring boulevard between the two rings of districts.
	for i = 0, 15 do
		local a = i * 22.5 + 11.25
		glow(
			part(upper, "street", { 0.35, 0.25, 6.4 }, polar(18.6, a, Y + 0.75), UPEDGE, moving),
			"street",
			a / 360
		)
	end
	-- The four towers in miniature, each in its own corner of the little world as in the big one.
	local function at(a: number, y: number, dx: number, dz: number, turn: number?): any
		return CF.new(6.6 * cos(rad(a)) + dx, y, 6.6 * sin(rad(a)) + dz) * CF.Angles(0, rad(turn or 0), 0)
	end
	local foot = Y + 9.2
	local function mini(name, size, cf, rgb, role)
		glow(part(upper, name, size, cf, rgb, moving), role, 0.5)
	end
	for i = 0, 7 do -- ORVANE, north-west: twisted slabs and a broken ring
		mini(
			"orvane",
			{ 4.4 - i * 0.15, 3, 4.4 - i * 0.15 },
			at(225, foot + 1.5 + i * 3.4, 0, 0, i * 13),
			if i % 2 == 0 then UP2 else UPEDGE,
			"tower"
		)
	end
	for _, s in { -1, 1 } do -- TESSUM, north-east: two blades with a gap
		mini("tessum", { 1.5, 27 + s * 4, 4.6 }, at(315, foot + (27 + s * 4) / 2, s * 1.6, 0), UP, "tower")
		mini("tessum", { 1.8, 0.6, 4.9 }, at(315, foot + 27.5 + s * 4, s * 1.6, 0), UPEDGE, "tower")
	end
	for _, x in { -1, 1 } do -- KALLUM, south-east: a lattice cage and a crane
		for _, z in { -1, 1 } do
			mini("kallum", { 0.55, 26, 0.55 }, at(45, foot + 13, x * 2, z * 2), UPEDGE, "tower")
		end
	end
	for level = 1, 3 do
		mini("kallum", { 4.35, 0.45, 4.35 }, at(45, foot + level * 7.5, 0, 0), UP2, "tower")
	end
	mini("kallum", { 9, 0.6, 0.6 }, at(45, foot + 28, 2, 0, -45), UPEDGE, "tower")
	for i = 0, 4 do -- BRISK, south-west: pushed steps
		mini(
			"brisk",
			{ 5.6 - i * 0.6, 3.8, 5.6 - i * 0.6 },
			at(135, foot + 1.9 + i * 3.9, (i % 2) * 1.2 - 0.6, (i % 3) * 0.6 - 0.6),
			if i % 2 == 0 then UP else UP2,
			"tower"
		)
	end
	mini("mast", { 1.6, 30, 1.6 }, CF.new(0, Y + 27, 0), UP2, "tower")
	mini(
		"beacon",
		{ 2.6, 2.6, 2.6 },
		CF.new(0, Y + 43.5, 0) * CF.Angles(rad(45), 0, rad(45)),
		UPEDGE,
		"beacon"
	)

	-- The under city hangs: longer towards the middle, with lit alleys, pipes and lamps.
	local under = k.mover("Under city", centre, { { "spin", Seconds = -95 } }, seen)
	for i = 0, 7 do
		local a = i * 45 + 8
		local long = 16 - (i * 5 % 7)
		block(under, 10, 16.5, a, a + 34, Y - 0.6, long, DOWN, DOWNEDGE, "under")
		block(under, 11.5, 15, a + 10, a + 24, Y - long - 1.1, 3 + i % 3 * 1.5, DOWN2, DOWNEDGE, "under")
	end
	for i = 0, 15 do
		local a = i * 22.5 + 11
		local long = 3 + (i * 5 % 9) * 0.9
		block(
			under,
			19.5,
			26.5 - (i % 4) * 0.8,
			a + 2.5,
			a + 19,
			Y - 0.6,
			long,
			if i % 2 == 0 then DOWN2 else DOWN,
			DOWNEDGE,
			"under"
		)
	end
	for i = 0, 3 do -- lit alleys under the plate
		local a = i * 90 + 4
		glow(
			part(under, "alley", { 9, 0.2, 0.45 }, polar(22.5, a, Y - 0.62), DOWNEDGE, moving),
			"street",
			a / 360
		)
	end
	for i = 0, 7 do
		local a = i * 45 + 27
		glow(
			part(
				under,
				"pipe",
				{ 0.7, 9 + i % 3 * 3, 0.7 },
				polar(18.2, a, Y - 5 - i % 3 * 1.5),
				DOWN2,
				moving
			),
			"under",
			a / 360
		)
		glow(
			part(under, "lamp", { 1.3, 1.3, 1.3 }, polar(18.2, a, Y - 10.5 - i % 3 * 3), DOWNEDGE, moving),
			"lamp",
			i / 8
		)
	end
	for i = 0, 4 do -- the inverted spire under the middle
		local w = 9 - i * 1.7
		glow(
			part(
				under,
				"spire",
				{ w, 3.6, w },
				CF.new(0, Y - BODY - 0.5 - i * 3.7, 0) * CF.Angles(0, rad(i * 18), 0),
				if i % 2 == 0 then DOWN else DOWN2,
				moving
			),
			"under",
			i / 5
		)
	end
	glow(part(under, "lamp", { 0.8, 4, 0.8 }, CF.new(0, Y - 31, 0), DOWNEDGE, moving), "beacon", 0)

	-- Two ring roads with traffic and short tails, tilted against each other.
	for ring, r in { { 39, 9, 40, UPEDGE, "upperEdge" }, { 45.5, -12, -64, DOWNEDGE, "underEdge" } } do
		local radius, tilt, seconds, colour, role = r[1], r[2], r[3], r[4], r[5]
		local frame = centre * CF.Angles(rad(tilt), 0, rad(tilt / 2))
		local road = k.mover(`Road {ring}`, frame, { { "spin", Seconds = seconds * 5 } }, seen)
		for i = 0, 23 do
			if i % 8 ~= 7 then
				local cf = frame * CF.Angles(0, rad(i * 15), 0) * CF.new(radius, 0, 0)
				glow(part(road, "road", { 0.55, 0.3, radius * 0.245 }, cf, colour, moving), role, i / 24)
			end
		end
		local cars = k.mover(`Cars {ring}`, frame, { { "spin", Seconds = seconds } }, seen)
		for i = 0, 5 do
			local turn = i * 60 + i * i * 4
			local back = if seconds > 0 then 1 else -1
			local cf = frame * CF.Angles(0, rad(turn), 0) * CF.new(radius, 0.9, 0)
			part(cars, "car", { 1.3, 1.1, 2.4 }, cf, { 240, 244, 232 }, moving)
			part(cars, "tail", { 0.45, 0.35, 4 }, cf * CF.new(0, 0, back * 3.3), colour, {
				material = "Neon",
				clear = 0.45,
				solid = false,
				shadow = false,
			})
		end
	end

	-- A scan line rises through the whole picture.
	local low = CF.new(0, Y - 29, 0)
	local scan = k.mover("Scan", low, { { "lift", Studs = 58, Seconds = 7, Wait = 1.5 } }, seen)
	for i = 0, 19 do
		part(
			scan,
			"scan",
			{ 0.3, 0.3, 11.2 },
			low * CF.Angles(0, rad(i * 18), 0) * CF.new(30.5, 0, 0),
			UPEDGE,
			moving
		)
	end

	-- State 2, the atlas: meridians like a map.
	local atlas = k.mover(
		"Atlas",
		centre,
		{ { "spin", Seconds = 90 }, { "stage", Cycle = "hologram", Show = "2" } },
		seen
	)
	for _, turn in { 0, 60, 120 } do
		for i = 0, 11 do
			local cf = centre
				* CF.Angles(0, rad(turn), 0)
				* CF.Angles(rad(90), 0, 0)
				* CF.Angles(0, rad(i * 30 + 15), 0)
				* CF.new(33.5, 0, 0)
			part(atlas, "meridian", { 0.35, 0.35, 17.2 }, cf, { 40, 110, 130 }, moving)
		end
	end
	-- State 3, the night: halos under the hanging city while the upper one sleeps.
	local night = k.mover(
		"Night",
		centre,
		{ { "spin", Seconds = -40 }, { "stage", Cycle = "hologram", Show = "3" } },
		seen
	)
	for i = 0, 9 do
		part(night, "halo", { 0.5, 0.4, 8 }, polar(37, i * 36, Y - 15), DOWNEDGE, moving)
	end
	-- State 4, the signal: level rings widen round the towers.
	local signal = k.mover(
		"Signal",
		centre,
		{ { "spin", Seconds = 24 }, { "stage", Cycle = "hologram", Show = "4" } },
		seen
	)
	for level, ring in { { 44, 138 }, { 34, 152 }, { 23, 164 } } do
		local radius, y = ring[1], ring[2]
		for i = 0, 9 do
			part(
				signal,
				"level",
				{ 0.5, 0.4, radius * 0.42 },
				polar(radius, i * 36 + level * 12, y),
				UPEDGE,
				moving
			)
		end
	end

	-- Light on the things around it, and two soft emitters: specks rising in the cone, slow dust round the world.
	local heart = part("Hologram", "heart", { 1, 1, 1 }, CF.new(0, Y + 20, 0), UP, {
		clear = 1,
		solid = false,
		shadow = false,
		far = true,
	})
	k.light(heart, { 90, 220, 235 }, 60, 1.4)
	local ember = part("Hologram", "ember", { 1, 1, 1 }, CF.new(0, Y - 24, 0), DOWN, {
		clear = 1,
		solid = false,
		shadow = false,
		far = true,
	})
	k.light(ember, { 255, 150, 70 }, 60, 1.6)
	local r = k.r
	local function colour(rgb): any
		return r.ColorSequence.new(k.C.fromRGB(rgb[1], rgb[2], rgb[3]))
	end
	local function fade(size: number): any
		return r.NumberSequence.new({
			r.NumberSequenceKeypoint.new(0, 1),
			r.NumberSequenceKeypoint.new(0.2, size),
			r.NumberSequenceKeypoint.new(0.8, size),
			r.NumberSequenceKeypoint.new(1, 1),
		})
	end
	local function cloud(name, y, wide, high, values)
		local p = part("Hologram", name, { wide, high, wide }, CF.new(0, y, 0), DARK, {
			clear = 1,
			solid = false,
			shadow = false,
			far = true,
		})
		k.effect(p, "ParticleEmitter", values)
	end
	cloud("specks", 76, 12, 6, {
		Color = colour(UPEDGE),
		LightEmission = 1,
		LightInfluence = 0,
		Rate = 14,
		Lifetime = r.NumberRange.new(3, 5),
		Speed = r.NumberRange.new(4, 7),
		Size = r.NumberSequence.new(0.45),
		Transparency = fade(0.2),
	})
	cloud("dust", Y, floor(PLATE * 2.4), 30, {
		Color = colour({ 170, 230, 240 }),
		LightEmission = 1,
		LightInfluence = 0,
		Rate = 10,
		Lifetime = r.NumberRange.new(7, 11),
		Speed = r.NumberRange.new(0.2, 0.9),
		SpreadAngle = r.Vector2.new(180, 180),
		Size = r.NumberSequence.new(0.35),
		Transparency = fade(0.35),
	})
end
