--!strict
-- Five hover vehicles that stand still, for places a player or a camera gets close to. Finer than the flying
-- ones in AirVehicles: the hull follows an outline in small steps, then trims, lights and gear are laid over it.
local Kit = require("../kit")

type Kit = Kit.Kit
export type Heading = "+x" | "-x" | "+z" | "-z"

-- One point of an outline: distance from the tail and the value there, in cells. Between points it runs straight.
type Curve = { { number } }
-- {x0, y0, s0, x1, y1, s1, colour}: s is the distance from the middle line, so every piece is mirrored.
-- "" cuts away. Later pieces paint over earlier ones.
type Piece = { any }
type Design = {
	long: number,
	high: number,
	half: number,
	floor: Curve,
	belt: Curve,
	side: Curve,
	roof: Curve?,
	paint: string,
	band: string,
	pieces: { Piece },
}

local CELL = 0.35

local Vehicles = {}

local DESIGNS: { [string]: Design } = {
	-- Long night saloon: low nose, fastback, two swept tail blades.
	saloon = {
		long = 58,
		high = 18,
		half = 11,
		floor = { { 0, 5 }, { 6, 3 }, { 46, 3 }, { 57, 5 } },
		belt = { { 0, 10 }, { 12, 10 }, { 36, 9 }, { 57, 7 } },
		side = { { 0, 8 }, { 5, 10 }, { 44, 10 }, { 57, 6 } },
		roof = { { 9, 10 }, { 18, 14 }, { 28, 14 }, { 39, 9 } },
		paint = "steelRed",
		band = "trim",
		pieces = {
			{ 8, 2, 3, 48, 2, 8, "trim" },
			{ 14, 4, 10, 40, 4, 10, "!orange" },
			{ 0, 11, 8, 10, 13, 8, "steelRed" },
			{ 0, 14, 8, 5, 15, 8, "steelRed" },
			{ 0, 8, 3, 0, 8, 8, "!red" },
			{ 56, 6, 3, 57, 6, 6, "!lampSoft" },
			{ 55, 5, 0, 57, 5, 4, "steel" },
			{ 27, 10, 0, 27, 14, 9, "trimLight" },
			{ 1, 6, 9, 9, 7, 10, "trim" },
			{ 44, 9, 0, 50, 9, 2, "trimLight" },
			{ 30, 6, 11, 31, 6, 11, "brass" },
		},
	},
	-- Round little two-seater with four fat lift pods.
	bubble = {
		long = 34,
		high = 18,
		half = 11,
		floor = { { 0, 6 }, { 5, 4 }, { 28, 4 }, { 33, 7 } },
		belt = { { 0, 9 }, { 6, 10 }, { 26, 10 }, { 33, 8 } },
		side = { { 0, 5 }, { 5, 8 }, { 27, 8 }, { 33, 5 } },
		roof = { { 5, 11 }, { 10, 16 }, { 19, 16 }, { 28, 10 } },
		paint = "wallPale",
		band = "steel",
		pieces = {
			{ 3, 3, 8, 9, 7, 10, "steel" },
			{ 23, 3, 8, 29, 7, 10, "steel" },
			{ 4, 2, 8, 8, 2, 10, "!teal" },
			{ 24, 2, 8, 28, 2, 10, "!teal" },
			{ 14, 10, 0, 14, 16, 8, "wallPale" },
			{ 32, 8, 2, 33, 8, 4, "!white" },
			{ 0, 8, 2, 0, 8, 4, "!red" },
			{ 11, 17, 0, 15, 17, 2, "!amber" },
			{ 11, 5, 8, 21, 5, 8, "trim" },
		},
	},
	-- Parcel van: tall ribbed box, short nose, glowing side board.
	parcel = {
		long = 48,
		high = 24,
		half = 11,
		floor = { { 0, 3 }, { 40, 3 }, { 47, 5 } },
		belt = { { 0, 20 }, { 33, 20 }, { 34, 9 }, { 47, 8 } },
		side = { { 0, 9 }, { 34, 9 }, { 40, 9 }, { 47, 7 } },
		roof = { { 33, 18 }, { 36, 17 }, { 43, 9 } },
		paint = "wallBlue",
		band = "trim",
		pieces = {
			{ 2, 2, 3, 40, 2, 8, "trim" },
			{ 3, 5, 10, 30, 5, 10, "steel" },
			{ 3, 17, 10, 30, 17, 10, "steel" },
			{ 3, 6, 10, 3, 16, 10, "steel" },
			{ 30, 6, 10, 30, 16, 10, "steel" },
			{ 7, 8, 10, 11, 14, 10, "!amber" },
			{ 13, 8, 10, 14, 11, 10, "!amber" },
			{ 13, 13, 10, 18, 14, 10, "!amber" },
			{ 17, 8, 10, 24, 9, 10, "!amber" },
			{ 21, 11, 10, 22, 14, 10, "!amber" },
			{ 5, 21, 2, 12, 22, 6, "steel" },
			{ 17, 21, 0, 27, 21, 7, "trimLight" },
			{ 33, 21, 0, 33, 21, 7, "!orange" },
			{ 46, 6, 4, 47, 7, 6, "!lampSoft" },
			{ 0, 4, 7, 0, 7, 8, "!red" },
			{ 0, 8, 0, 0, 18, 0, "trim" },
			{ 38, 9, 9, 38, 16, 9, "wallBlue" },
			{ 6, 1, 6, 14, 1, 8, "!cyanHot" },
			{ 28, 1, 6, 36, 1, 8, "!cyanHot" },
		},
	},
	-- Flatbed with a crew cab, a folded lifting arm and strapped crates.
	flatbed = {
		long = 56,
		high = 22,
		half = 11,
		floor = { { 0, 4 }, { 48, 4 }, { 55, 6 } },
		belt = { { 0, 7 }, { 34, 7 }, { 35, 11 }, { 55, 9 } },
		side = { { 0, 9 }, { 48, 9 }, { 55, 7 } },
		roof = { { 35, 17 }, { 45, 17 }, { 51, 10 } },
		paint = "brass",
		band = "steel",
		pieces = {
			{ 0, 7, 0, 33, 7, 8, "wood" },
			{ 0, 8, 9, 33, 8, 9, "steel" },
			{ 2, 8, 1, 10, 13, 7, "crate" },
			{ 5, 8, 1, 6, 14, 7, "trim" },
			{ 13, 8, 3, 19, 11, 8, "crate" },
			{ 13, 12, 4, 17, 14, 7, "wallGrey" },
			{ 27, 8, 0, 31, 16, 1, "steelRed" },
			{ 10, 16, 0, 31, 18, 0, "steelRed" },
			{ 10, 13, 0, 11, 16, 0, "steel" },
			{ 35, 18, 0, 38, 18, 6, "!orange" },
			{ 35, 11, 9, 35, 17, 9, "brass" },
			{ 43, 11, 0, 43, 17, 9, "brass" },
			{ 53, 6, 0, 55, 7, 3, "black" },
			{ 54, 7, 4, 55, 8, 7, "!white" },
			{ 0, 5, 6, 0, 6, 8, "!red" },
			{ 4, 2, 5, 14, 3, 9, "steel" },
			{ 36, 2, 5, 46, 3, 9, "steel" },
			{ 5, 1, 6, 13, 1, 8, "!orangeHot" },
			{ 37, 1, 6, 45, 1, 8, "!orangeHot" },
		},
	},
	-- Split racer: a narrow pod between two long booms.
	racer = {
		long = 50,
		high = 14,
		half = 12,
		floor = { { 0, 5 }, { 10, 3 }, { 40, 3 }, { 49, 5 } },
		belt = { { 0, 6 }, { 14, 8 }, { 38, 7 }, { 49, 6 } },
		side = { { 0, 2 }, { 14, 4 }, { 38, 4 }, { 49, 1 } },
		roof = { { 14, 9 }, { 20, 12 }, { 27, 12 }, { 36, 8 } },
		paint = "wallGrey",
		band = "trim",
		pieces = {
			{ 2, 3, 8, 38, 6, 11, "wallSlate" },
			{ 39, 3, 8, 42, 5, 10, "wallSlate" },
			{ 2, 7, 9, 20, 7, 10, "trimLight" },
			{ 6, 5, 12, 34, 5, 12, "!teal" },
			{ 10, 4, 5, 13, 5, 7, "steel" },
			{ 30, 4, 5, 33, 5, 7, "steel" },
			{ 0, 4, 9, 1, 5, 10, "!cyanHot" },
			{ 43, 4, 9, 43, 4, 10, "!white" },
			{ 0, 7, 4, 4, 11, 4, "steelRed" },
			{ 0, 12, 0, 5, 12, 5, "steelRed" },
			{ 21, 9, 0, 21, 12, 4, "wallGrey" },
			{ 48, 5, 0, 49, 5, 1, "!white" },
		},
	},
}

-- Piece colours that need a second tone.
local TINTS = { crate = { "wood", "wallBrown" } }

local function value(curve: Curve, at: number): number?
	if at < curve[1][1] or at > curve[#curve][1] then
		return nil
	end
	for index = 2, #curve do
		local a, b = curve[index - 1], curve[index]
		if at <= b[1] then
			return math.round(a[2] + (b[2] - a[2]) * (at - a[1]) / math.max(1, b[1] - a[1]))
		end
	end
	return nil
end

local function sample(design: Design, a: number, y: number, s: number): string?
	for index = #design.pieces, 1, -1 do
		local p = design.pieces[index]
		if a >= p[1] and a <= p[4] and y >= p[2] and y <= p[5] and s >= p[3] and s <= p[6] then
			local tint = TINTS[p[7]]
			if tint then
				return tint[1 + (a // 3 + s // 3) % 2]
			end
			return if p[7] == "" then nil else p[7]
		end
	end
	local floor, belt, side = value(design.floor, a), value(design.belt, a), value(design.side, a)
	if floor and belt and side then
		-- The hull is widest just above its floor and pulls in at the top and the bottom.
		local pull = if y == belt then 1 elseif y == floor then 2 else 0
		if y >= floor and y <= belt and s <= side - pull then
			return if y <= floor + 1 then design.band else design.paint
		end
		local roof = if design.roof then value(design.roof, a) else nil
		if roof and y > belt and y <= roof then
			local lean = side - 1 - (y - belt) // 2
			if s <= lean then
				-- Where the roof slopes it is glass between two pillars.
				local before, after =
					value(design.roof :: Curve, a - 2) or 0, value(design.roof :: Curve, a + 2) or 0
				local slopes = before ~= after and s < lean - 1
				return if y == roof and not slopes then design.paint else "black"
			end
		end
	end
	return nil
end

-- (x, y, z) is the middle of its underside. It hangs a little above that height.
function Vehicles.place(kit: Kit, name: string, x: number, y: number, z: number, heading: Heading)
	local design = assert(DESIGNS[name], `no parked vehicle named {name}`)
	local wide = design.half * 2 + 1
	local alongX = heading == "+x" or heading == "-x"
	local nx, nz = if alongX then design.long else wide, if alongX then wide else design.long
	local back = heading == "-x" or heading == "-z"
	kit:voxels(x - nx * CELL / 2, y, z - nz * CELL / 2, CELL, { nx, design.high, nz }, function(i, j, k)
		local a, c = if alongX then i else k, if alongX then k else i
		return sample(design, if back then design.long - 1 - a else a, j, math.abs(c - design.half))
	end, { detail = true })
end

return Vehicles
