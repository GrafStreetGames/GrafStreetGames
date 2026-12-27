--!strict
-- The hardware of the city, in place of planting: lamp, sign and vent pylons, the few potted trees, roof plant, things on
-- balconies and channels in the floor. Worn metal and concrete with thin lines of light; our own marks only.
local Kit = require("./kit")
local Palette = require("./palette")

type Rgb = Palette.Rgb

local Tech = {}

Tech.CONCRETE = { 138, 132, 124 }
Tech.STEEL = { 62, 68, 78 }
Tech.WORN = { 104, 108, 112 }
Tech.RUST = { 138, 98, 74 }
Tech.DARK = { 44, 48, 58 }
Tech.WARM = { 196, 150, 88 }
Tech.TEAL = { 64, 168, 172 }

local SOFT = { solid = false }
local METAL = { material = "Metal", solid = false }
local RUSTY = { material = "CorrodedMetal", solid = false }
local GRATE = { material = "DiamondPlate", solid = false, shadow = false }
local GLOW = Palette.GLOW
Tech.METAL, Tech.GRATE, Tech.RUSTY = METAL, GRATE, RUSTY

-- A seat round a solid block, where a tree once stood, with something slim on it that takes the eye. `w` is half the
-- block's width; the block and seat keep the size the tree planters had, so cover and walking are unchanged.
function Tech.pylon(k: Kit.Kit, x: number, y: number, z: number, w: number, n: number)
	local box = k.box
	box("Green", "plinth", x - w, y, z - w, x + w, y + 1.6, z + w, Tech.CONCRETE)
	box(
		"Green",
		"seat",
		x - w - 0.45,
		y + 1.6,
		z - w - 0.45,
		x + w + 0.45,
		y + 2,
		z + w + 0.45,
		Tech.WORN,
		METAL
	)
	box(
		"Green",
		"deck grate",
		x - w + 0.6,
		y + 2,
		z - w + 0.6,
		x + w - 0.6,
		y + 2.2,
		z + w - 0.6,
		Tech.DARK,
		GRATE
	)
	local kind = n % 3
	-- Signs and lines run along x or z by turns, so that no two neighbours face alike.
	local turn = math.floor(n / 3) % 2 == 0
	local function slab(
		name: string,
		u: number,
		deep: number,
		y0: number,
		y1: number,
		rgb: Rgb,
		o: Kit.Options?
	)
		if turn then
			box("Green", name, x - u, y + y0, z - deep, x + u, y + y1, z + deep, rgb, o)
		else
			box("Green", name, x - deep, y + y0, z - u, x + deep, y + y1, z + u, rgb, o)
		end
	end
	if kind == 0 then -- lamp
		box("Green", "mast", x - 0.35, y + 2.2, z - 0.35, x + 0.35, y + 9.4, z + 0.35, Tech.STEEL, METAL)
		slab("lamp head", 1.5, 0.6, 9.4, 10.1, Tech.WORN, METAL)
		slab("lamp line", 1.2, 0.4, 9.2, 9.4, Tech.WARM, GLOW)
	elseif kind == 1 then -- sign
		slab("sign board", 1.7, 0.25, 3, 9.6, Tech.DARK, METAL)
		slab("sign post", 0.3, 0.3, 2.2, 3, Tech.STEEL, METAL)
		local lit = if n % 2 == 0 then Tech.TEAL else Tech.WARM
		slab("sign stripe", 1.3, 0.32, 8.3, 8.8, lit, GLOW)
		slab("sign stripe", 0.55, 0.335, 5.2, 7.4, lit, GLOW)
		slab("sign stripe", 1.05, 0.35, 3.8, 4.2, { 214, 208, 196 }, SOFT)
	else -- vent stack
		box("Green", "vent", x - 1, y + 2.2, z - 1, x + 1, y + 7.6, z + 1, Tech.WORN, RUSTY)
		for i = 0, 2 do
			box(
				"Green",
				"slot",
				x - 1.15,
				y + 3.4 + i * 1.2,
				z - 1.15,
				x + 1.15,
				y + 3.8 + i * 1.2,
				z + 1.15,
				Tech.DARK,
				METAL
			)
		end
		box("Green", "vent cap", x - 1.35, y + 7.6, z - 1.35, x + 1.35, y + 8.2, z + 1.35, Tech.STEEL, METAL)
	end
end

-- One of the few trees of the map: a small dark crown in a sealed planter of metal and glass with a thin light line.
function Tech.tree(k: Kit.Kit, x: number, y: number, z: number)
	local box = k.box
	local leaf = { material = "Grass", solid = false }
	box("Green", "planter", x - 2, y, z - 2, x + 2, y + 1.6, z + 2, Tech.STEEL, { material = "Metal" })
	box("Green", "planter line", x - 2.15, y + 1.05, z - 2.15, x + 2.15, y + 1.25, z + 2.15, Tech.WARM, GLOW)
	box("Green", "planter glass", x - 1.8, y + 1.6, z - 1.8, x + 1.8, y + 3.6, z + 1.8, { 150, 186, 196 }, {
		material = "Glass",
		clear = 0.7,
		solid = false,
		shadow = false,
	})
	box(
		"Green",
		"trunk",
		x - 0.3,
		y + 1.6,
		z - 0.3,
		x + 0.3,
		y + 5.6,
		z + 0.3,
		{ 92, 70, 56 },
		{ material = "Wood", solid = false }
	)
	box("Green", "leaves", x - 1.8, y + 5.2, z - 1.6, x + 1.8, y + 6.8, z + 1.6, { 46, 86, 62 }, leaf)
	box("Green", "leaves", x - 1.2, y + 6.8, z - 1.3, x + 1.4, y + 8, z + 1.1, { 58, 100, 70 }, leaf)
end

-- Plant on a flat roof, in the box given: a water tank on legs, a duct, two coolers and a cable tray.
function Tech.roof(k: Kit.Kit, x0: number, y: number, z0: number, x1: number, z1: number, n: number)
	local box = k.box
	local w, d = x1 - x0, z1 - z0
	local r = math.min(3, w * 0.16, d * 0.16)
	local tx, tz = x0 + 2 + r, z0 + 2 + r
	for _, s in { -1, 1 } do
		box(
			"UpperRoofs",
			"tank leg",
			tx + s * r * 0.7 - 0.25,
			y,
			tz - 0.25,
			tx + s * r * 0.7 + 0.25,
			y + 1.6,
			tz + 0.25,
			Tech.STEEL,
			METAL
		)
	end
	box(
		"UpperRoofs",
		"water tank",
		tx - r,
		y + 1.6,
		tz - r,
		tx + r,
		y + 5.6 + n % 2,
		tz + r,
		Tech.RUST,
		RUSTY
	)
	box(
		"UpperRoofs",
		"tank cap",
		tx - r - 0.3,
		y + 5.6 + n % 2,
		tz - r - 0.3,
		tx + r + 0.3,
		y + 6.1 + n % 2,
		tz + r + 0.3,
		Tech.DARK,
		METAL
	)
	local mid = z0 + d * 0.6
	box("UpperRoofs", "duct", x0 + 2, y + 0.5, mid - 0.7, x1 - 2, y + 1.7, mid + 0.7, Tech.WORN, METAL)
	box("UpperRoofs", "duct riser", x1 - 3.4, y, mid - 0.9, x1 - 1.8, y + 2.6, mid + 0.9, Tech.STEEL, METAL)
	for i = 0, 1 do
		local cx = x0 + w * (0.48 + i * 0.27)
		box("UpperRoofs", "cooler", cx - 1.6, y, z0 + 2.12, cx + 1.6, y + 2.2, z0 + 5.4, Tech.CONCRETE, METAL)
		box("UpperRoofs", "fan", cx - 1.1, y + 2.2, z0 + 2.6, cx + 1.1, y + 2.5, z0 + 4.8, Tech.DARK, GRATE)
	end
	box(
		"UpperRoofs",
		"cable tray",
		x0 + 2.5,
		y - 0.12,
		z1 - 3,
		x1 - 2.5,
		y + 0.33,
		z1 - 2.2,
		Tech.DARK,
		METAL
	)
end

return Tech
