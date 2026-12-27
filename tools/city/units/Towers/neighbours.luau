--!strict
-- Slim towers of the same family on the roofs behind the four: nobody plays in them, they close the skyline.
local Common = require("./common")
local Kit = require("../../kit")

type Rgb = { number }

local GLASS, FRAME, BAND = { 78, 108, 134 }, { 104, 116, 136 }, { 204, 202, 196 }
local LIT = { { 224, 174, 104 }, { 184, 140, 92 }, { 146, 122, 98 } }

-- Given for the north half: middle, size, the roof it stands on and how high it goes. All within 440 studs of the
-- middle of the map: further out lies the sky traffic.
type Spot = { x: number, z: number, w: number, d: number, base: number, top: number }
local SPOTS: { [string]: { Spot } } = {
	ORVANE = {
		{ x = -298, z = -170, w = 48, d = 52, base = 54, top = 250 },
		{ x = -156, z = -312, w = 54, d = 52, base = 102, top = 284 },
	},
	TESSUM = {
		{ x = 298, z = -245, w = 46, d = 44, base = 96, top = 250 },
		{ x = 298, z = -150, w = 46, d = 52, base = 62, top = 206 },
	},
}
local TURNED = { KALLUM = "ORVANE", BRISK = "TESSUM" }

local function one(k: Kit.Kit, s: Spot, glow: Rgb, seed: number)
	local function box(name, hx, hz, y0, y1, rgb, options)
		k.box("Neighbours", name, s.x - hx, y0, s.z - hz, s.x + hx, y1, s.z + hz, rgb, options)
	end
	local hx, hz = s.w / 2, s.d / 2
	box("plinth", hx + 2, hz + 2, s.base, s.base + 9, FRAME, Common.FAR_METAL)
	local rise = s.top - s.base - 9
	local stages = { { 0.55, 0, 0 }, { 0.82, 6, 0 }, { 1, 9, 7 } }
	local from = s.base + 9
	for index, stage in stages do
		local to = s.base + 9 + rise * stage[1]
		local x, z = hx - stage[2], hz - stage[3]
		box("body", x, z, from, to, GLASS, { material = "Glass", far = true })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				k.box(
					"Neighbours",
					"post",
					s.x + sx * x - 1.2,
					from,
					s.z + sz * z - 1.2,
					s.x + sx * x + 1.2,
					to + 1,
					s.z + sz * z + 1.2,
					FRAME,
					Common.FAR_METAL
				)
			end
		end
		for y = from + 14, to - 8, 14 do
			box("ledge", x + 0.5, z + 0.5, y, y + 1.4, BAND, Common.STONE)
		end
		box("cap", x + 1.6, z + 1.6, to - 1.6, to + 0.3, BAND, Common.FAR_STONE)
		-- Runs of lit windows, between two ledges.
		local row = 0
		for y = from + 3, to - 12, 14 do
			row += 1
			for face = 0, 3 do
				local roll = Common.dice(seed + face, row, index)
				if roll > 0.5 then
					continue
				end
				local alongX = face < 2
				local out = if face % 2 == 0 then 1 else -1
				local half = (if alongX then x else z) - 3
				local long = half * (0.35 + Common.dice(row, seed, face) * 0.8)
				local u = -half + Common.dice(face, row, seed + 1) * math.max(0, 2 * half - long)
				local tone = LIT[math.floor(roll * 30) % 3 + 1]
				local d = (if alongX then z else x) + 0.15
				local y0, y1 = y + (row % 2) * 0.3, y + 6
				local cx = if alongX then s.x + u + long / 2 else s.x + out * d
				local cz = if alongX then s.z + out * d else s.z + u + long / 2
				k.part(
					"Neighbours",
					"window",
					if alongX then { long, y1 - y0, 0.3 } else { 0.3, y1 - y0, long },
					k.CF.new(cx, (y0 + y1) / 2, cz),
					tone,
					Common.LINE
				)
			end
		end
		from = to
	end
	box("crown", hx - 16, hz - 16, s.top, s.top + 10, FRAME, Common.FAR_METAL)
	k.box(
		"Neighbours",
		"aerial",
		s.x - 0.7,
		s.top + 10,
		s.z - 0.7,
		s.x + 0.7,
		s.top + 32,
		s.z + 0.7,
		BAND,
		Common.FAR_METAL
	)
	box("crown light", hx - 15.7, hz - 15.7, s.top + 7, s.top + 7.8, glow, Common.FAR_LINE)
end

return function(k: Kit.Kit, name: string, glow: Rgb)
	local turned = (TURNED :: any)[name]
	for index, s in SPOTS[turned or name] do
		local spot = table.clone(s)
		if turned then
			spot.x, spot.z = -s.x, -s.z
		end
		one(k, spot, glow, index * 11 + #name)
	end
end
