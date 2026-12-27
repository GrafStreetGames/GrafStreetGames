--!strict
-- Everything flat: paving with real joints, wet edges, puddles, kerbs, sidewalks, the podium and the lower city floor.
local Kit = require("../../kit")
local Plan = require("../../plan")
local Shapes = require("./Shapes")
local Types = require("../../types")
local Water = require("../../ground")
local merge = require("../../merge")

type Kit = Kit.Kit

-- Dry stone is rough, so a lamp makes a wide soft pool on it. Wet stone is smooth and mirrors the lamp.
local DRY = "Plaster"
-- Cooler and paler than the palette: the lamps turn it brown, and it carries the middle tones of the picture.
local STONE = { 84, 92, 118 }
local WET = { 46, 50, 66 }
local JOINT = 0.07 -- half of the gap between two paving slabs
local THICK = 0.2
local KERB = { x = -45, north = -105, high = 0.5 }
local ROWS = { 6, 4, 7, 5, 8, 5 }
local WIDTHS = { 7, 5, 9, 6, 11, 4, 8 }
local LOOSE = 26
-- Worn painted lines, in 1-stud cells: x, z, width, depth.
local LINES = {
	{ -30, 44, 1, 22 },
	{ -29, 44, 22, 1 },
	{ 2, -25, 24, 1 },
	{ 2, -24, 1, 14 },
	{ 25, -24, 1, 14 },
	{ -30, -100, 1, 26 },
}

local function painted(x: number, z: number): boolean
	for _, line in LINES do
		if x >= line[1] and x < line[1] + line[3] and z >= line[2] and z < line[2] + line[4] then
			return Shapes.hash(x, 3, z) > 0.16
		end
	end
	return false
end

local function wetAt(x: number, z: number): boolean
	for reach = 1, 2 do
		if
			Water.isWater(x + reach, z)
			or Water.isWater(x - reach, z)
			or Water.isWater(x, z + reach)
			or Water.isWater(x, z - reach)
		then
			return reach == 1 or Shapes.hash(x, 1, z) > 0.4
		end
	end
	return math.sin(x * 0.31 + z * 0.12) + math.sin(z * 0.27 - x * 0.09) > 1.52
end

-- One slab: cut into pieces around puddles, damp stains and paint, with a joint along its outer edges.
local function slab(kit: Kit, x: number, z: number, w: number, d: number, tone: number)
	for _, piece in
		merge(w, 1, d, function(cx, _, cz)
			local px, pz = x + cx, z + cz
			if Water.isWater(px, pz) then
				return nil
			elseif painted(px, pz) then
				return "paint"
			end
			return if wetAt(px, pz) then "wet" else "dry"
		end)
	do
		local west = if piece.x == 0 then JOINT else 0
		local north = if piece.z == 0 then JOINT else 0
		local east = if piece.x + piece.sx == w then JOINT else 0
		local south = if piece.z + piece.sz == d then JOINT else 0
		local colour = if piece.key == "paint"
			then Shapes.shade("paint", 0.85 + tone * 0.1)
			elseif piece.key == "wet" then { WET[1] * tone, WET[2] * tone, WET[3] * tone }
			else { STONE[1] * tone, STONE[2] * tone, STONE[3] * tone }
		kit:box(
			x + piece.x + west,
			-THICK,
			z + piece.z + north,
			piece.sx - west - east,
			THICK,
			piece.sz - north - south,
			colour,
			{ material = if piece.key == "wet" then nil else DRY }
		)
	end
end

local function paving(kit: Kit)
	kit:group("Paving")
	local plaza = Plan.plaza
	local random = Kit.random(41)
	local x1, z1 = KERB.x, plaza.z
	local x2, z2 = plaza.x + plaza.w, plaza.z + plaza.d
	local row, z = 0, z1
	while z < z2 do
		row += 1
		local d = math.min(ROWS[row % #ROWS + 1], z2 - z)
		local x, index = x1, row * 3
		while x < x2 do
			index += 1
			local w = math.min(WIDTHS[index % #WIDTHS + 1], x2 - x)
			local odd = random()
			local tone = if odd < 0.12 then 0.72 elseif odd > 0.9 then 1.2 else 0.9 + random() * 0.18
			slab(kit, x, z, w, d, tone)
			x += w
		end
		z += d
	end

	-- Dark bed seen in the joints. It leaves out the puddle rectangles, where the water pane lies.
	local bed = merge(plaza.w, 1, plaza.d, function(cx, _, cz)
		local px, pz = plaza.x + cx, plaza.z + cz
		for _, puddle in Plan.puddles do
			if
				px >= puddle.x
				and px < puddle.x + puddle.w
				and pz >= puddle.z
				and pz < puddle.z + puddle.d
			then
				return nil
			end
		end
		return "groundDark"
	end)
	for _, piece in bed do
		kit:box(
			plaza.x + piece.x,
			-0.5,
			plaza.z + piece.z,
			piece.sx,
			0.5 - THICK,
			piece.sz,
			Shapes.shade("groundDark", 0.7)
		)
	end
	for _, puddle in Plan.puddles do
		kit:box(
			puddle.x,
			-0.45,
			puddle.z,
			puddle.w,
			0.25,
			puddle.d,
			"water",
			{ transparency = 0.35, shadow = false }
		)
	end
end

-- Grime, chips and cracks at pixel size, drawn flat on the stone.
local function grime(kit: Kit)
	kit:group("Grime")
	local random = Kit.random(23)
	local plaza = Plan.plaza
	for _, tile in { { -45, -104, 77, 85 }, { -45, -19, 77, 85 } } do
		local panes: { Types.Pane } = {}
		local south = tile[2] + tile[4]
		local function mark(x: number, z: number, w: number, d: number, dark: boolean)
			local inside = x > tile[1] and x + w < plaza.x + plaza.w - 3 and z > tile[2] and z + d < south
			if
				inside
				and not wetAt(math.floor(x), math.floor(z))
				and not Water.isWater(math.floor(x), math.floor(z))
			then
				table.insert(panes, {
					u = x - tile[1],
					v = south - z - d,
					w = w,
					h = d,
					colour = if dark then { 14, 11, 14 } else { 178, 158, 150 },
					alpha = if dark then 0.62 + random() * 0.2 else 0.86 + random() * 0.07,
				})
			end
		end
		for _ = 1, 62 do
			-- A cluster of pixels, thinning out from its middle.
			local x, z = tile[1] + random() * tile[3], tile[2] + random() * tile[4]
			local dark = random() < 0.62
			for _ = 1, 4 + math.floor(random() * 8) do
				local size = 0.5 + math.floor(random() * 3) * 0.5
				mark(
					math.floor((x + (random() - 0.5) * 6) * 2) / 2,
					math.floor((z + (random() - 0.5) * 5) * 2) / 2,
					size,
					if random() > 0.5 then 0.5 else size,
					dark
				)
			end
		end
		for _ = 1, 9 do
			-- A crack that walks in quarter-stud steps.
			local x, z = tile[1] + random() * tile[3], tile[2] + random() * tile[4]
			local turn = if random() > 0.5 then 1 else -1
			for _ = 1, 9 do
				local long = 0.4 + random() * 0.8
				mark(x, z, long, 0.18, true)
				x += long
				z += turn * (if random() > 0.25 then 0.2 else 0.6)
			end
		end
		kit:panel("+y", tile[1], -0.04, tile[2], tile[3], tile[4], panes, { pixels = 20 })
	end
end

local function sidewalks(kit: Kit)
	kit:group("Sidewalk")
	local plaza = Plan.plaza
	local random = Kit.random(77)
	local south = plaza.z + plaza.d
	-- West, in front of the shops and under the viaduct.
	local z = KERB.north
	while z < south do
		local d = math.min(4 + math.floor(random() * 5), south - z)
		local cut = -60 + 5 + math.floor(random() * 5)
		for _, part in { { -60, cut }, { cut, KERB.x - 1 } } do
			local tone = 0.92 + random() * 0.3
			kit:box(
				part[1] + JOINT,
				0,
				z + JOINT,
				part[2] - part[1] - JOINT * 2,
				KERB.high,
				d - JOINT * 2,
				Shapes.shade("groundPatch", 1.35 * tone),
				{ material = DRY }
			)
		end
		z += d
	end
	-- North, in front of the corner block and the landmark.
	local x = -42
	while x < 32 do
		local w = math.min(4 + math.floor(random() * 6), 32 - x)
		kit:box(
			x + JOINT,
			0,
			-112 + JOINT,
			w - JOINT * 2,
			KERB.high,
			6 - JOINT,
			Shapes.shade("groundPatch", 1.25 + random() * 0.4),
			{ material = DRY }
		)
		x += w
	end
	-- Kerb stones, some of them replaced or chipped.
	z = KERB.north
	while z < south do
		local d = math.min(3 + math.floor(random() * 3), south - z)
		local chipped = random() < 0.14
		kit:box(
			KERB.x - 1,
			0,
			z + 0.04,
			if chipped then 0.6 else 1,
			if chipped then 0.35 else KERB.high + 0.1,
			d - 0.08,
			Shapes.shade("kerb", 1.15 + random() * 0.4)
		)
		z += d
	end
	x = -44
	while x < 32 do
		local w = math.min(3 + math.floor(random() * 4), 32 - x)
		kit:box(x + 0.04, 0, -106, w - 0.08, KERB.high + 0.1, 1, Shapes.shade("kerb", 1.15 + random() * 0.4))
		x += w
	end
	-- Drain grates in the gutter.
	for _, at in { -88, -46, -29, 13, 41 } do
		kit:box(KERB.x + 0.3, 0, at, 1.6, 0.16, 4, "trim", Shapes.detail)
		for bar = 0, 4 do
			kit:box(KERB.x + 0.5, 0.16, at + 0.35 + bar * 0.7, 1.2, 0.16, 0.35, "steel", Shapes.detail)
		end
	end
end

local function loose(kit: Kit)
	kit:group("Loose")
	local random = Kit.random(12)
	for _ = 1, LOOSE do
		local x, z = -42 + random() * 70, -96 + random() * 156
		if not Water.isWater(math.floor(x), math.floor(z)) then
			local size = 0.3 + math.floor(random() * 3) * 0.15
			kit:box(
				x,
				0,
				z,
				size * 1.8,
				size * 0.7,
				size,
				Shapes.shade("groundPatch", 0.8 + random() * 0.5),
				Shapes.detail
			)
		end
	end
	-- Wet litter: flat sheets, never two on one spot.
	for index, spot in
		{ { -19, 40 }, { 1, 27 }, { -34, 13 }, { 10, 12 }, { -4, -41 }, { 18, -46 }, { -37, -40 } }
	do
		kit:box(
			spot[1],
			0,
			spot[2],
			1.4 + index % 3 * 0.3,
			0.16,
			1.1,
			Shapes.shade("wallPale", 1.1 + index % 3 * 0.3),
			Shapes.soft
		)
	end
end

local function podium(kit: Kit)
	kit:group("Podium")
	local plaza, p = Plan.plaza, Plan.podium
	local high = -p.bottom - 0.5
	local east, south = p.x + p.w, p.z + p.d
	kit:box(p.x, p.bottom, p.z, 1, high, p.d, "black")
	kit:box(east - 1, p.bottom, p.z, 1, high, p.d, "black")
	kit:box(p.x + 1, p.bottom, p.z, p.w - 2, high, 1, "black")
	kit:box(p.x + 1, p.bottom, south - 1, p.w - 2, high, 1, "black")
	kit:box(p.x + 1, p.bottom, p.z + 1, p.w - 2, 1, p.d - 2, "black")
	-- Beds that carry the plates of the yard and of the sidewalks, set back a little from every edge.
	local west, inner = plaza.x + 0.1, KERB.x - 0.1
	kit:box(west, -0.9, p.z + 0.1, plaza.w - 0.2, 0.42, plaza.z - p.z - 0.2, "groundDark")
	kit:box(west, -0.4, KERB.north, inner - west, 0.45, south - KERB.north - 0.15, "groundDark")
	-- North yard in front of the landmark: plates of three sizes and two inlaid light lines to the door.
	local rowZ = p.z
	local line = 0
	while rowZ < plaza.z do
		line += 1
		local d = math.min(({ 7, 11, 5, 9 })[line % 4 + 1], plaza.z - rowZ)
		local x, index = plaza.x, line * 2
		while x < plaza.x + plaza.w do
			index += 1
			local w = math.min(({ 10, 6, 13, 8 })[index % 4 + 1], plaza.x + plaza.w - x)
			kit:box(
				x + JOINT,
				-0.5,
				rowZ + JOINT,
				w - JOINT * 2,
				0.5,
				d - JOINT * 2,
				Shapes.shade("groundPatch", 1.05 + Shapes.hash(x, 4, rowZ) * 0.55),
				{ material = DRY }
			)
			x += w
		end
		rowZ += d
	end
	kit:box(plaza.x, -0.9, p.z, plaza.w, 0.3, plaza.z - p.z, "black")
	for _, x in { 6.5, 23 } do
		for _, piece in { { -135, 6 }, { -128, 3 }, { -124, 8 }, { -115, 2.4 } } do
			kit:glow(x, 0, piece[1], 0.4, 0.16, piece[2], "orange", { detail = true })
		end
	end
	-- West yard: big plates with drains between them.
	for z = p.z, south - 1, 41 do
		for x = p.x, plaza.x - 1, 28 do
			kit:box(
				x,
				-0.5,
				z,
				27.6,
				0.5,
				40.6,
				Shapes.shade("ground", 1 + Shapes.hash(x, 0, z) * 0.5),
				{ material = DRY }
			)
		end
	end
	-- Retaining wall towards the drop: ribs, ledges, pipes and a row of service lamps.
	for index, z in { 60, 47, 38, 21, 9, -6, -17, -34, -45, -62, -78, -89, -101 } do
		kit:box(east, -60, z, if index % 3 == 0 then 2 else 1, 58, 3, "wallSlate", Shapes.detail)
	end
	for index, y in { -2, -17, -29, -46 } do
		kit:box(east, y, p.z, 1.5, 1 + index % 2, p.d, "trim", Shapes.detail)
	end
	kit:box(east + 1.5, -9, -100, 1, 1, 160, "steelRed", Shapes.detail)
	for _, z in { 52, 30, 2, -26, -54, -70, -95 } do
		kit:glow(east, -13, z, 1.4, 0.5, 3, "lampSoft", { detail = true })
	end
end

local function lowerCity(kit: Kit)
	kit:group("LowerCity")
	local floor = Plan.floor.lower
	kit:box(-720, floor - 1, -760, 1440, 1, 1440, "groundDark")
	-- Two streets in the canyon with lane marks and small lamps, for the views down.
	for _, street in { { 66, 14 }, { 158, 8 } } do
		local x, wide = street[1], street[2]
		kit:box(x, floor, -240, wide, 0.3, 380, "ground")
		for z = -230, 130, 18 do
			kit:box(x + wide / 2, floor + 0.3, z, 0.5, 0.2, 7, "paint", Shapes.soft)
		end
	end
	for index = 0, 15 do
		local z = -210 + index * 21 + index % 3 * 4
		local x = if index % 2 == 0 then 65 else 81
		kit:box(x, floor, z, 0.7, 11, 0.7, "steel", Shapes.detail)
		kit:glow(
			x - (if index % 2 == 0 then 0 else 2),
			floor + 11,
			z,
			2.7,
			0.5,
			0.7,
			"lampSoft",
			{ detail = true }
		)
	end
end

return function(kit: Kit)
	paving(kit)
	grime(kit)
	sidewalks(kit)
	loose(kit)
	podium(kit)
	lowerCity(kit)
end
