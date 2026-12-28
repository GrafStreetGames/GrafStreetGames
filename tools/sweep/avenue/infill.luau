--!strict
-- Low closed buildings and wings across the outer streets, so that nothing out there is seen further than about 360 at
-- eye height (`sweep-check` holds it). North half; the south is the same turned by 180 degrees. Not finished art.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Look = require("../look")

local V, CF = r.Vector3, r.CFrame

-- { x, z, along x, along z, long, wide, back }: from (x, z) the block reaches `long` that way. `back` is how far it
-- reaches behind that point, to meet the wall it stands on (0 = it stands free).
local BLOCKS: { { number } } = {
	{ -282.7, 107.9, -0.940, 0.342, 24, 20, 0.0 },
	{ 174.0, 409.6, -0.500, 0.866, 24, 20, 0.0 },
	{ 282.0, 56.0, 1.000, 0.000, 24, 20, 0.0 },
	{ 5.6, 341.7, 0.525, 0.851, 20, 12, 0.7 },
	{ 443.2, 244.3, -0.766, 0.643, 24, 20, 0.0 },
	{ 156.0, 308.0, 1.000, 0.000, 24, 20, 0.0 },
	{ 80.6, -265.2, -0.091, 0.996, 24, 12, 0.7 },
	{ 417.9, 86.2, 0.174, 0.985, 24, 20, 0.0 },
	{ 86.0, 336.0, 1.000, 0.000, 24, 20, 0.0 },
	{ 446.7, -281.5, -1.000, 0.031, 20, 12, 1.1 },
	{ 248.0, 28.0, 1.000, 0.000, 36, 20, 0.0 },
	{ -109.3, 555.9, 0.940, 0.342, 24, 20, 0.0 },
	{ 549.1, 276.3, -0.174, 0.985, 36, 20, 0.0 },
	{ 44.0, 322.0, 1.000, 0.000, 24, 20, 0.0 },
	{ 521.5, 179.0, -0.793, -0.609, 24, 12, 1.4 },
	{ 131.0, 320.4, 0.500, 0.866, 36, 20, 0.0 },
	{ 34.0, 437.6, -0.500, 0.866, 24, 20, 0.0 },
	{ -304.8, 391.2, -0.959, 0.282, 16, 12, 0.7 },
	{ 305.1, 21.8, 0.940, 0.342, 36, 20, 0.0 },
	{ 206.9, -176.3, -0.323, 0.946, 20, 12, 0.7 },
	{ 165.4, 247.0, -0.744, 0.668, 20, 12, 0.7 },
	{ -204.0, -399.1, -0.427, -0.904, 64, 12, 0.7 },
	{ 192.1, 276.7, -0.744, 0.668, 16, 12, 0.7 },
	{ -539.3, 263.6, -1.000, 0.031, 12, 12, 1.4 },
	{ -321.0, -241.1, 0.620, 0.784, 32, 12, 0.9 },
	{ 172.8, 552.3, 0.766, 0.643, 24, 20, 0.0 },
	{ -415.3, 318.5, -0.999, 0.042, 8, 12, 0.7 },
	{ -610.0, 3.6, -0.500, 0.866, 24, 20, 0.0 },
	{ -482.0, 59.6, 0.500, 0.866, 24, 20, 0.0 },
	{ -275.5, 256.5, -0.067, 0.998, 16, 12, 0.9 },
	{ 56.6, 265.0, -0.656, 0.755, 28, 8, 0.0 },
	{ -36.7, 283.2, -0.375, -0.927, 18, 8, 3.1 },
	{ 156.5, 246.0, -0.829, -0.559, 34, 8, 0.0 },
	{ 275.1, 99.5, -0.616, -0.788, 10, 8, 0.0 },
	{ -264.3, 137.0, -0.956, 0.292, 10, 8, 0.0 },
	{ 566.2, 89.6, -0.423, -0.906, 10, 8, 0.0 },
	{ -269.3, 102.3, 0.839, 0.545, 10, 8, 0.0 },
	{ 273.2, 49.8, -0.966, -0.259, 10, 8, 0.0 },
	{ 238.5, 44.0, 1.000, 0.000, 16, 10, 1.6 },
}

local COPING = { 150, 154, 164 }
local NEON = { material = "Neon", solid = false, shadow = false }
local SMOOTH = { material = "SmoothPlastic" }
local WALLS = { "coal", "slate", "steel", "run" }
local COMPANIES = { "ORVANE", "TESSUM", "CALDUS", "PALUDE", "VESKAR", "ESTUA" }

local function block(k: any, frame: any, b: { number }, seed: number)
	local long, wide, back = b[5], b[6], b[7]
	local put = Frame.put(k, frame, "infill_greybox")
	local wall = Look.colours[WALLS[seed % #WALLS + 1]].rgb
	local deep = Look.colours.deep.rgb
	local tube = Look.companies[COMPANIES[seed % #COMPANIES + 1]].tube
	local x0, x1, h = -back, long, wide / 2
	-- No two tops in one plane, where two blocks meet.
	local top = (if wide >= 16 then 12 else 13) + (seed % 7) * 0.06
	put("body", x0, -0.1, -h, x1, top, h, wall, SMOOTH)
	put("plinth", x0 + 0.06, -0.15, -h - 0.25, x1 + 0.25, 1.4, h + 0.25, deep, SMOOTH)
	put("coping", x0 + 0.12, top - 0.7, -h - 0.3, x1 + 0.3, top + 0.1, h + 0.3, COPING, SMOOTH)
	-- One thin tube in a groove, round the three faces one sees.
	for _, side in { -1, 1 } do
		put("groove", x0 + 0.18, 9, side * h, x1 + 0.1, 9.7, side * (h + 0.1), deep, SMOOTH)
		put("tube", x0 + 0.5, 9.27, side * (h + 0.1), x1 + 0.2, 9.45, side * (h + 0.22), tube, NEON)
		-- Lit slots, high up, so that the foot of the wall stays calm to see an enemy against.
		for x = 4, long - 4, 8 do
			put("slot", x - 2.2, 4.6, side * h, x + 2.2, 7.6, side * (h + 0.08), deep, SMOOTH)
			put(
				"slot light",
				x - 1.8,
				6.6,
				side * (h + 0.08),
				x + 1.8,
				6.9,
				side * (h + 0.14),
				{ 255, 214, 160 },
				NEON
			)
		end
	end
	put("groove", x1, 9, -h, x1 + 0.1, 9.7, h, deep, SMOOTH)
	put("tube", x1 + 0.1, 9.27, -h - 0.1, x1 + 0.22, 9.45, h + 0.1, tube, NEON)
	-- The wide ones step back once.
	if wide >= 16 then
		put("upper", 2.5, top, -h + 2.5, long - 2.5, top + 6, h - 2.5, wall, SMOOTH)
		put("upper coping", 2.2, top + 5.4, -h + 2.2, long - 2.2, top + 6.1, h - 2.2, COPING, SMOOTH)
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
