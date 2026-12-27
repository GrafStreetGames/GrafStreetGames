--!strict
-- GREYBOX massing of the four towers: outline, colour of light and the one large movement of each. A file with the name of
-- a tower (ORVANE.luau) replaces its massing. The lobby below y 54 comes from lobby.luau for all of them.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local FOOT = 54
local METAL = { material = "Metal", far = true }
local CLAD = { material = "Concrete", far = true }
local LINE = { material = "Neon", solid = false, shadow = false, far = true }
local THIN = { material = "Metal", solid = false, far = true }
local LIVE = { material = "Metal", solid = false }
local LIVE_LINE = { material = "Neon", solid = false, shadow = false }
local SEEN = { range = 1600, far = true }

type Plan = { k: Kit.Kit, t: Layout.Tower, c: Palette.Tower, cx: number, cz: number }

-- The twist: thirty slabs, each turned a little further, round a dark core. One line of light winds up its corner.
local function orvane(p: Plan)
	local k, c = p.k, p.c
	k.box("ORVANE", "podium", p.t.box[1], FOOT, p.t.box[2], p.t.box[3], 62, p.t.box[4], c.trim, CLAD)
	k.box("ORVANE", "core", p.cx - 19, 62, p.cz - 19, p.cx + 19, 306, p.cz + 19, c.deep, METAL)
	for i = 0, 29 do
		local wide = 64 - i * 0.5
		local cf = k.CF.new(p.cx, 66 + i * 8, p.cz) * k.CF.Angles(0, math.rad(i * 4), 0)
		k.part("ORVANE", "slab", { wide, 6.6, wide }, cf, c.wall, CLAD)
		k.part(
			"ORVANE",
			"light line",
			{ 5, 6.2, 5 },
			cf * k.CF.new(wide / 2 - 2, 0, wide / 2 - 2),
			c.glow,
			LINE
		)
	end
	k.box("ORVANE", "mast", p.cx - 2, 306, p.cz - 2, p.cx + 2, 352, p.cz + 2, c.trim, THIN)
	local pivot = k.CF.new(p.cx, 330, p.cz)
	local halo =
		k.mover("Orvane halo", pivot * k.CF.Angles(math.rad(14), 0, 0), { { "spin", Seconds = 36 } }, SEEN)
	for i = 0, 17 do
		local cf = pivot
			* k.CF.Angles(math.rad(14), 0, 0)
			* k.CF.Angles(0, math.rad(i * 20), 0)
			* k.CF.new(30, 0, 0)
		if i % 6 ~= 5 then
			k.part(halo, "halo", { 4, 5, 11 }, cf, c.wall, LIVE)
			k.part(halo, "halo light", { 0.6, 2, 10.4 }, cf * k.CF.new(2.3, 0, 0), c.glow, LIVE_LINE)
		end
	end
end

-- The split: two black blades of different height with a burning gap, bridges across it and a lift that rides in it.
local function tessum(p: Plan)
	local k, c, b = p.k, p.c, p.t.box
	local x0, x1 = p.cx - 8, p.cx + 8
	for _, blade in
		{
			{ b[1], b[2], x0, b[4] - 24, 282 },
			{ b[1] + 24, b[4] - 24, x0, b[4], 262 },
			{ x1, b[2] + 14, b[3], b[4], 226 },
		}
	do
		k.box("TESSUM", "blade", blade[1], FOOT, blade[2], blade[3], blade[5], blade[4], c.wall, METAL)
		k.box(
			"TESSUM",
			"cap",
			blade[1] + 6,
			blade[5],
			blade[2] + 6,
			blade[3],
			blade[5] + 12,
			blade[4] - 6,
			c.deep,
			METAL
		)
		for z = blade[2] + 6, blade[4] - 6, 14 do
			local outer = if blade[1] < p.cx then blade[1] - 1.2 else blade[3]
			k.box("TESSUM", "fin", outer, FOOT + 8, z, outer + 1.2, blade[5] - 10, z + 2, c.trim, THIN)
		end
	end
	for _, side in { x0, x1 - 0.5 } do
		k.box("TESSUM", "gap light", side, FOOT + 2, p.cz - 2, side + 0.5, 222, p.cz + 2, c.glow, LINE)
	end
	for _, y in { 104, 152, 200 } do
		k.box("TESSUM", "bridge", x0, y, p.cz - 30, x1, y + 5, p.cz - 18, c.trim, METAL)
		k.box("TESSUM", "bridge", x0, y + 18, p.cz + 20, x1, y + 23, p.cz + 32, c.trim, METAL)
	end
	local lift = k.mover(
		"Tessum lift",
		k.CF.new(p.cx, 62, p.cz),
		{ { "lift", Studs = 146, Seconds = 16, Wait = 5 } },
		SEEN
	)
	k.box(lift, "cabin", x0 + 1.5, 57, p.cz - 8, x1 - 1.5, 71, p.cz + 8, c.trim, LIVE)
	k.box(lift, "cabin light", x0 + 2.5, 59, p.cz - 8.4, x1 - 2.5, 69, p.cz + 8.4, c.glow, LIVE_LINE)
end

-- The lattice: rust-red steel round a slim glass core, a crane on top that turns, a hoist on the outside.
local function kallum(p: Plan)
	local k, c = p.k, p.c
	local half, tier, tiers = 41, 48, 5
	k.box("KALLUM", "core", p.cx - 21, FOOT, p.cz - 21, p.cx + 21, 276, p.cz + 21, c.deep, METAL)
	for y = 66, 264, 12 do
		k.box(
			"KALLUM",
			"floor light",
			p.cx - 21.3,
			y,
			p.cz - 21.3,
			p.cx + 21.3,
			y + 1.4,
			p.cz + 21.3,
			c.glow,
			LINE
		)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = p.cx + sx * half, p.cz + sz * half
			k.box("KALLUM", "leg", x - 4, FOOT, z - 4, x + 4, FOOT + tier * tiers, z + 4, c.wall, METAL)
		end
	end
	for level = 0, tiers do
		local y = FOOT + level * tier - (if level == 0 then -3 else 3)
		for side = 0, 3 do
			local cf = k.CF.new(p.cx, y, p.cz) * k.CF.Angles(0, math.rad(side * 90), 0) * k.CF.new(0, 0, half)
			k.part("KALLUM", "ring", { half * 2 - 8, 5, 5 }, cf, c.wall, METAL)
			if level < tiers then
				local up = cf * k.CF.new(0, tier / 2, 0)
				local lean = if (level + side) % 2 == 0 then 1 else -1
				local long = math.sqrt((half * 2 - 6) ^ 2 + (tier - 6) ^ 2)
				k.part(
					"KALLUM",
					"brace",
					{ long, 3.4, 3.4 },
					up * k.CF.Angles(0, 0, lean * math.atan2(tier - 6, half * 2 - 6)),
					c.wall,
					THIN
				)
			end
		end
	end
	k.box("KALLUM", "crane mast", p.cx - 4, 276, p.cz - 4, p.cx + 4, 316, p.cz + 4, c.trim, METAL)
	local crane = k.mover("Kallum crane", k.CF.new(p.cx, 318, p.cz), { { "spin", Seconds = 110 } }, SEEN)
	k.box(crane, "jib", p.cx - 26, 316, p.cz - 3, p.cx + 74, 322, p.cz + 3, c.wall, LIVE)
	k.box(crane, "counterweight", p.cx - 36, 308, p.cz - 7, p.cx - 24, 324, p.cz + 7, c.deep, LIVE)
	k.box(crane, "jib light", p.cx + 72, 313, p.cz - 2, p.cx + 76, 316, p.cz + 2, c.glow, LIVE_LINE)
	k.box(crane, "cable", p.cx + 59.6, 276, p.cz - 0.4, p.cx + 60.4, 316, p.cz + 0.4, c.deep, LIVE)
	k.box(crane, "load", p.cx + 55, 268, p.cz - 5, p.cx + 65, 276, p.cz + 5, c.trim, LIVE)
end

-- The steps: pale stone boxes pushed over each other, gardens on every roof, sails on top that lean with the wind.
local function brisk(p: Plan)
	local k, c, b = p.k, p.c, p.t.box
	local cx, cz = p.cx, p.cz
	for index, s in
		{
			{ b[1], b[2] + 24, b[3], b[4], FOOT, 88 },
			{ cx - 56, cz - 34, cx + 32, cz + 50, 88, 126 },
			{ cx - 28, cz - 48, cx + 50, cz + 26, 126, 164 },
			{ cx - 48, cz - 30, cx + 18, cz + 36, 164, 198 },
			{ cx - 20, cz - 26, cx + 30, cz + 20, 198, 226 },
		}
	do
		local x0, z0, x1, z1, y0, y1 = s[1], s[2], s[3], s[4], s[5], s[6]
		k.box("BRISK", "step", x0, y0, z0, x1, y1, z1, c.wall, CLAD)
		k.box("BRISK", "parapet", x0 - 1, y1 - 3, z0 - 1, x1 + 1, y1 + 1.5, z1 + 1, c.trim, CLAD)
		k.box("BRISK", "roof garden", x0 + 2, y1 + 1.5, z0 + 2, x1 - 2, y1 + 5, z1 - 2, Palette.GREEN, {
			material = "Grass",
			far = true,
			solid = false,
		})
		k.box("BRISK", "windows", x0 - 0.5, y0 + 10, z0 - 0.5, x1 + 0.5, y0 + 20, z1 + 0.5, c.deep, THIN)
		if index > 1 then
			k.box("BRISK", "under light", x0 + 1.3, y0 - 0.6, z0 + 1.3, x1 - 1.3, y0, z1 - 1.3, c.glow, LINE)
		end
	end
	for i = 0, 4 do
		local x = cx - 15 + i * 10
		local foot = k.CF.new(x, 231, cz - 3)
		local sail = k.mover(
			`Brisk sail {i + 1}`,
			foot,
			{ { "sway", Degrees = 9, Seconds = 11 } },
			{ range = 1600, far = true, phase = i * 1.1 }
		)
		k.part(sail, "sail", { 1.4, 34 + i * 5, 30 }, foot * k.CF.new(0, (34 + i * 5) / 2, 0), c.trim, LIVE)
		k.part(sail, "sail light", { 1.8, 1.4, 30.4 }, foot * k.CF.new(0, 34 + i * 5, 0), c.glow, LIVE_LINE)
	end
end

local BUILD = { ORVANE = orvane, TESSUM = tessum, KALLUM = kallum, BRISK = brisk }

return function(k: Kit.Kit, t: Layout.Tower)
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local c = Palette.towers[t.name]
	k.box(
		"Towers",
		"foot light",
		t.box[1] - 0.4,
		FOOT - 1.6,
		t.box[2] - 0.4,
		t.box[3] + 0.4,
		FOOT - 0.2,
		t.box[4] + 0.4,
		c.glow,
		LINE
	)
	BUILD[t.name]({ k = k, t = t, c = c, cx = cx, cz = cz })
	k.label(t.name, cx, 380, cz, 24, { 250, 250, 255 }, 1800)
end
