--!strict
-- Trees with layered crowns in stone planters with timber seats, moving in the wind; shrubs along the rift; flags.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

local UP, RING, TERRACE = Layout.UP, Layout.RING, Layout.TERRACE

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box, CF = k.box, k.CF
	local leaf = { material = "Grass", solid = false }
	local greens = { Lib.LEAF, Lib.LEAF2, Lib.LEAF3 }
	local trees = 0

	local function tree(x: number, y: number, z: number, small: boolean)
		trees += 1
		local w = if small then 2 else 3.5
		box("Green", "planter", x - w, y, z - w, x + w, y + 1.6, z + w, Lib.STONE)
		if y == UP then
			box(
				"Green",
				"tree grate",
				x - w - 1.7,
				y - 0.26,
				z - w - 1.7,
				x + w + 1.7,
				y + 0.27,
				z + w + 1.7,
				{ 104, 92, 78 },
				{ material = "DiamondPlate", solid = false, shadow = false }
			)
		end
		box(
			"Green",
			"seat",
			x - w - 0.45,
			y + 1.6,
			z - w - 0.45,
			x + w + 0.45,
			y + 2,
			z + w + 0.45,
			Lib.TIMBER,
			{ material = "WoodPlanks", solid = false }
		)
		box(
			"Green",
			"soil",
			x - w + 0.6,
			y + 2,
			z - w + 0.6,
			x + w - 0.6,
			y + 2.35,
			z + w - 0.6,
			Lib.SOIL,
			Lib.SOFT
		)
		local high = 7.5 + trees % 3 * 0.8
		box(
			"Green",
			"trunk",
			x - 0.5,
			y + 2.35,
			z - 0.5,
			x + 0.5,
			y + high,
			z + 0.5,
			{ 110, 82, 60 },
			{ material = "Wood", solid = false }
		)
		local group = k.mover(
			"tree",
			CF.new(x, y + high - 2, z),
			{ { "sway", Degrees = 1.6, Seconds = 5 + trees % 4 * 0.6 } },
			{ range = 240, phase = trees * 0.73 }
		)
		local g = (if small then 2.6 else 3.6 + trees % 3 * 0.35) + (trees * 0.0217) % 0.41
		local sx, sz = (Lib.noise(trees, 1) - 0.5) * 2.4 + 0.013, (Lib.noise(trees, 2) - 0.5) * 2.4 + 0.019
		local base = y + high - 0.6
		local c = trees % 3
		box(group, "leaves", x - g, base, z - g * 0.8, x + g, base + 2.6, z + g * 0.8, greens[c + 1], leaf)
		box(
			group,
			"leaves",
			x - g * 0.7 + sx,
			base + 1.8,
			z - g + sz,
			x + g * 0.7 + sx,
			base + 4.6,
			z + g + sz,
			greens[(c + 1) % 3 + 1],
			leaf
		)
		box(
			group,
			"leaves",
			x - g * 0.55 - sx,
			base + 3.9,
			z - g * 0.5 - sz,
			x + g * 0.55 - sx,
			base + 6,
			z + g * 0.5 - sz,
			greens[(c + 2) % 3 + 1],
			leaf
		)
	end

	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		tree(102 * cos(a), UP, 102 * sin(a), false)
		if i % 2 == 1 then
			tree(55 * cos(a), RING, 55 * sin(a), true)
		end
	end
	for _, a in Layout.BRIDGES do
		for _, o in { -17, -8, 8, 17 } do
			tree(122 * cos(rad(a + o)), TERRACE, 122 * sin(rad(a + o)), true)
		end
	end
	for n, g in Layout.grid do
		-- Every second spot, and the same for a spot and its twin in the other half.
		local twin = (math.abs(g[1]) + math.abs(g[2])) % 84 < 42
		if n > 0 and twin and Layout.upperFree(g[1], g[2], 7) and Layout.radius(g[1], g[2]) > 190 then
			tree(g[1], UP, g[2], false)
		end
	end

	-- A pair of trees marks the foot of each terrace stair.
	for _, a in Layout.BRIDGES do
		for _, o in { -7.5, 7.5 } do
			local x, z = 170 * cos(rad(a + o)), 170 * sin(rad(a + o))
			if Layout.upperFree(x, z, 4) and not Layout.rift(x, z) then
				tree(x, UP, z, true)
			end
		end
	end

	-- Low planting outside the rift, a soft green edge to the glass.
	for _, a in { 0, 180 } do
		for i = 0, 11 do
			local q = rad(a - 30 + i * 5.45)
			local x, z = 183.5 * cos(q), 183.5 * sin(q)
			if Layout.upperFree(x, z, 2) then
				local at = CF.new(x, 0, z) * CF.Angles(0, -q, 0)
				k.part("Green", "bed", { 3, 0.9, 11 }, at * CF.new(0, UP + 0.45, 0), Lib.PLINTH, Lib.SOFT)
				k.part(
					"Green",
					"shrub",
					{ 2.4, 1 + i % 3 * 0.35, 9 },
					at * CF.new(0, UP + 1.4 + i % 3 * 0.17, 0),
					greens[i % 3 + 1],
					leaf
				)
			end
		end
	end

	-- Flags: at the foot of each bridge, round the courts and in front of the bases.
	local flags = 0
	local function flag(x: number, y: number, z: number, yaw: number, rgb: Lib.Rgb)
		flags += 1
		box("Green", "flag pole", x - 0.3, y, z - 0.3, x + 0.3, y + 17, z + 0.3, Lib.STEEL, Lib.METAL)
		local at = CF.new(x, y + 13, z) * CF.Angles(0, yaw, 0)
		-- The pivot's Y is the pole: spinning it a little to and fro would need a swing, so the cloth waves with sway
		-- about the line where it is tied.
		local group = k.mover(
			"flag",
			at * CF.Angles(0, math.pi / 2, 0),
			{ { "sway", Degrees = 5, Seconds = 2.6 + flags % 4 * 0.3 } },
			{ range = 220, phase = flags * 1.3 }
		)
		k.part(
			group,
			"flag",
			{ 4.2, 6.6, 0.2 },
			at * CF.new(2.4, 0, 0),
			rgb,
			{ material = "Fabric", solid = false }
		)
		k.part(
			group,
			"flag band",
			{ 4.3, 1.1, 0.3 },
			at * CF.new(2.4, 1.4, 0),
			{ 236, 232, 222 },
			{ material = "Fabric", solid = false }
		)
	end
	for _, a in Layout.BRIDGES do
		for _, side in { -9, 9 } do
			local q = rad(a)
			local x, z = 87.4 * cos(q) - side * sin(q), 87.4 * sin(q) + side * cos(q)
			flag(x, UP, z, -q, if a % 180 == 0 then { 224, 168, 88 } else { 70, 140, 150 })
		end
	end
	for _, s in { -1, 1 } do
		for _, z in { -26, 26 } do
			flag(s * 384 + s * 30, UP, z, if s < 0 then math.pi else 0, { 224, 168, 88 })
		end
		for _, x in { -76, 76 } do
			flag(x, UP, s * 366, if x < 0 then math.pi else 0, { 70, 140, 150 })
		end
	end
end
