--!strict
-- Low closed buildings and wings across the outer streets, so that nothing out there is seen further than about 360 at
-- eye height (`sweep-check` holds it). North half; the south is the same turned by 180 degrees. Not finished art.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Look = require("../look")
local Picture = require("../street/Picture")
local Wall = require("../street/Wall")

local V, CF = r.Vector3, r.CFrame

-- { x, z, along x, along z, long, wide, back, clear, side, gap }: from (x, z) the block reaches `long` that way.
-- `back` is how far it reaches behind that point, to meet the wall it stands on (0 = it stands free). `clear` is the
-- room above the street before something hangs over it. `side` and `gap` name the nearest wall a beam ties it to:
-- 0 none, 1 and 2 off the long faces, 3 off the far end.
local BLOCKS: { { number } } = {
	{ -282.7, 107.9, -0.940, 0.342, 24, 20, 0.0, 33, 1, 19 },
	{ 174.0, 409.6, -0.500, 0.866, 24, 20, 0.0, 60, 1, 22 },
	{ 282.0, 56.0, 1.000, 0.000, 24, 20, 0.0, 12, 0, 0 },
	{ 5.6, 341.7, 0.525, 0.851, 20, 12, 0.7, 18, 0, 0 },
	{ 443.2, 244.3, -0.766, 0.643, 24, 20, 0.0, 20, 2, 9 },
	{ 156.0, 308.0, 1.000, 0.000, 24, 20, 0.0, 20, 1, 8 },
	{ 80.6, -265.2, -0.091, 0.996, 24, 12, 0.7, 12, 0, 0 },
	{ 417.9, 86.2, 0.174, 0.985, 24, 20, 0.0, 20, 3, 16 },
	{ 86.0, 336.0, 1.000, 0.000, 24, 20, 0.0, 60, 1, 13 },
	{ 446.7, -281.5, -1.000, 0.031, 20, 12, 1.1, 18, 0, 0 },
	{ 248.0, 28.0, 1.000, 0.000, 36, 20, 0.0, 60, 0, 0 },
	{ -109.3, 555.9, 0.940, 0.342, 24, 20, 0.0, 60, 3, 13 },
	{ 549.1, 276.3, -0.174, 0.985, 36, 20, 0.0, 60, 1, 9 },
	{ 44.0, 322.0, 1.000, 0.000, 24, 20, 0.0, 60, 1, 10 },
	{ 521.5, 179.0, -0.793, -0.609, 24, 12, 1.4, 10, 0, 0 },
	{ 131.0, 320.4, 0.500, 0.866, 36, 20, 0.0, 60, 0, 0 },
	{ 34.0, 437.6, -0.500, 0.866, 24, 20, 0.0, 42, 1, 9 },
	{ -304.8, 391.2, -0.959, 0.282, 16, 12, 0.7, 12, 0, 0 },
	{ 305.1, 21.8, 0.940, 0.342, 36, 20, 0.0, 60, 2, 8 },
	{ 206.9, -176.3, -0.323, 0.946, 20, 12, 0.7, 12, 0, 0 },
	{ 165.4, 247.0, -0.744, 0.668, 20, 12, 0.7, 12, 0, 0 },
	{ -204.0, -399.1, -0.427, -0.904, 64, 12, 0.7, 18, 0, 0 },
	{ 192.1, 276.7, -0.744, 0.668, 16, 12, 0.7, 12, 0, 0 },
	{ -539.3, 263.6, -1.000, 0.031, 12, 12, 1.4, 18, 0, 0 },
	{ -321.0, -241.1, 0.620, 0.784, 32, 12, 0.9, 18, 0, 0 },
	{ 172.8, 552.3, 0.766, 0.643, 24, 20, 0.0, 60, 2, 17 },
	{ -415.3, 318.5, -0.999, 0.042, 8, 12, 0.7, 18, 0, 0 },
	{ -610.0, 3.6, -0.500, 0.866, 24, 20, 0.0, 60, 3, 2 },
	{ -482.0, 59.6, 0.500, 0.866, 24, 20, 0.0, 12, 0, 0 },
	{ -275.5, 256.5, -0.067, 0.998, 16, 12, 0.9, 12, 0, 0 },
	{ 56.6, 265.0, -0.656, 0.755, 28, 8, 0.0, 60, 0, 0 },
	{ -36.7, 283.2, -0.375, -0.927, 18, 8, 3.1, 18, 0, 0 },
	{ 156.5, 246.0, -0.829, -0.559, 34, 8, 0.0, 27, 0, 0 },
	{ 275.1, 99.5, -0.616, -0.788, 10, 8, 0.0, 60, 0, 0 },
	{ -264.3, 137.0, -0.956, 0.292, 10, 8, 0.0, 28, 2, 5 },
	{ 566.2, 89.6, -0.423, -0.906, 10, 8, 0.0, 60, 1, 9 },
	{ -269.3, 102.3, 0.839, 0.545, 10, 8, 0.0, 60, 0, 0 },
	{ 273.2, 49.8, -0.966, -0.259, 10, 8, 0.0, 60, 0, 0 },
	{ 238.5, 44.0, 1.000, 0.000, 16, 10, 1.6, 8, 0, 0 },
}

local NEON = { material = "Neon", solid = false, shadow = false }
local SMOOTH = { material = "Plaster" }
local DRESS = { solid = false, shadow = false }
local TONES = { "coal", "field", "shutter" }
local COMPANIES = { "ORVANE", "TESSUM", "CALDUS", "PALUDE", "VESKAR", "ESTUA" }
local STREET = 28

-- One face of a block as the street kit sees it (street/Wall): +x along the wall, the street at -z, y the world's.
-- `at` and `out` are in the block's frame.
local function face(k: any, frame: any, at: any, out: any, wide: number, seed: number): any
	local down = V.new(at.X, -STREET, at.Z)
	return Wall.context(k, frame * CF.lookAt(down, down + out), "infill_greybox", wide, seed)
end

-- A shop shut for the day: a dark ribbed shutter under a canopy, with a line of the company's light on its lip. No
-- lit fronts: with no room behind, a glowing panel reads as a fake window.
local function shop(c: any, wide: number, tube: { number })
	local colours = Wall.colours
	local w = math.min(16, wide - 5) / 2
	Wall.box(c, "shop surround", -w - 0.6, w + 0.6, STREET + 1.4, STREET + 8.2, 0, 0.25, colours.board, DRESS)
	Wall.box(c, "shop shutter", -w, w, STREET + 1.6, STREET + 7.6, 0.25, 0.35, colours.deep, DRESS)
	for _, y in { STREET + 3.5, STREET + 5.5 } do
		Wall.box(c, "shutter rib", -w, w, y, y + 0.25, 0.35, 0.45, colours.board, DRESS)
	end
	Wall.box(c, "awning", -w - 1.2, w + 1.2, STREET + 8.6, STREET + 9.6, -0.1, 2.6, colours.deep)
	Wall.box(
		c,
		"awning line",
		-w - 1,
		w + 1,
		STREET + 8.42,
		STREET + 8.6,
		2.1,
		2.35,
		colours.line,
		DRESS,
		tube
	)
end

local function block(k: any, frame: any, b: { number }, seed: number)
	local long, wide, back, clear, side, gap = b[5], b[6], b[7], b[8], b[9], b[10]
	local put = Frame.put(k, frame, "infill_greybox")
	local tone = Wall.colours[TONES[seed % #TONES + 1]]
	local deep = Wall.colours.deep
	local company = Look.companies[COMPANIES[seed % #COMPANIES + 1]]
	local tube = company.tube
	local x0, x1, h = -back, long, wide / 2
	-- A building where nothing hangs over it: two storeys and more; else one low shop. No two tops in one plane.
	local tall = clear >= 23
	local top = (if tall then math.min(clear - 1, 22 + (seed % 3) * 4) else math.min(clear - 0.6, 13))
		+ (seed % 7) * 0.06
	put("body", x0, -0.1, -h, x1, top, h, tone.rgb, SMOOTH)
	put("plinth", x0 + 0.06, -0.15, -h - 0.25, x1 + 0.25, 1.4, h + 0.25, deep.rgb, SMOOTH)
	put("coping", x0 + 0.12, top - 1.2, -h - 0.3, x1 + 0.3, top + 0.1, h + 0.3, deep.rgb, SMOOTH)
	for _, s in { -1, 1 } do
		put("tube", x0 + 0.5, top - 1.6, s * h, x1 + 0.1, top - 1.35, s * (h + 0.18), tube, NEON)
	end
	put("tube", x1, top - 1.6, -h - 0.18, x1 + 0.18, top - 1.35, h + 0.18, tube, NEON)

	local sides = {
		face(k, frame, V.new(long / 2, 0, h), V.new(0, 0, 1), long, seed),
		face(k, frame, V.new(long / 2, 0, -h), V.new(0, 0, -1), long, seed + 1),
	}
	local far = face(k, frame, V.new(x1, 0, 0), V.new(1, 0, 0), wide, seed + 2)
	local open = sides[seed % 2 + 1]
	local calm = sides[(seed + 1) % 2 + 1]
	local narrow = long < 14
	if not narrow then
		shop(open, long, tube)
	end
	-- The company's mark, great, where it is seen: up the storeys, or on the end of a low one.
	if tall then
		local size = math.min(9, top - 13.5, (if narrow then long else wide) - 1.5)
		if size >= 5 then
			Picture.mark(open, company.mark, tube, 0, STREET + 11, size, 0.7)
		end
		Picture.mark(far, company.mark, tube, 0, STREET + top - 12.5, math.min(9, wide - 1.5), 0.7)
		for _, y in { STREET + 4, STREET + 7 } do
			Wall.box(far, "slot", -wide / 2 + 2, wide / 2 - 2, y, y + 1.4, 0, 0.12, Wall.colours.slot, DRESS)
		end
	else
		Picture.mark(far, company.mark, tube, 0, STREET + 2.5, math.min(6, top - 4.5, wide - 2), 0.7)
	end
	-- The other side stays calm: one or two long dark windows, a lit line under one.
	for i = 0, if tall then 1 else 0 do
		local y = STREET + (if tall then 11 + i * 5.5 else 6.5)
		if y + 3 < STREET + top - 1.8 then
			Wall.box(calm, "slot", -long / 2 + 2, long / 2 - 2, y, y + 2.6, 0, 0.12, Wall.colours.slot, DRESS)
			-- One thin lit line a face, under the lowest window.
			if i == 0 then
				local half = long / 2 - 5
				Wall.box(calm, "slot light", -half, half, y - 0.15, y, 0, 0.18, Wall.colours.line, DRESS)
			end
		end
	end
	-- The wide ones step back once.
	if wide >= 16 and top + 7 <= clear then
		put("upper", 2.5, top, -h + 2.5, long - 2.5, top + 6, h - 2.5, deep.rgb, SMOOTH)
		put("tube", 2.4, top + 5, -h + 2.4, long - 2.4, top + 5.25, h - 2.4, tube, NEON)
	end
	-- A beam over the way to the nearest wall ties a loose one into the street.
	if side > 0 then
		local y, mid = math.min(13, top - 4), long / 2
		local from = if side == 3
			then { x1, -3, x1 + gap + 0.8, 3 }
			elseif side == 1 then { mid - 3, h, mid + 3, h + gap + 0.8 }
			else { mid - 3, -h - gap - 0.8, mid + 3, -h }
		put("beam", from[1], y, from[2], from[3], y + 2.6, from[4], deep.rgb, SMOOTH)
		put("tube", from[1] + 0.2, y - 0.2, from[2] + 0.2, from[3] - 0.2, y, from[2] + 0.45, tube, NEON)
	end
end

return function(k: any, layout: any)
	for half = 1, 2 do
		for seed, b in BLOCKS do
			local along = V.new(b[3], 0, b[4]).Unit
			local frame =
				CF.fromMatrix(V.new(b[1], 28, b[2]), along, V.new(0, 1, 0), along:Cross(V.new(0, 1, 0)))
			block(k, layout.half(half) * frame, b, seed)
		end
	end
end
