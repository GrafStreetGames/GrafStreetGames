--!strict
-- A company name in thin tubes, straight runs and square corners, on a dark box. Above run height only.
local Frame = require("../frame")

local BOARD = { 16, 18, 24 }
local TUBE = 0.3

-- Strokes { x0, y0, x1, y1 } in a letter 4 wide and 6 high, x to the right of the reader.
local LETTERS: { [string]: { { number } } } = {
	A = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 6, 4, 6 }, { 0, 3, 4, 3 } },
	E = { { 0, 0, 0, 6 }, { 0, 6, 4, 6 }, { 0, 3, 3, 3 }, { 0, 0, 4, 0 } },
	M = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 6, 4, 6 }, { 2, 2, 2, 6 } },
	N = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 6, 2, 6 }, { 2, 0, 2, 6 }, { 2, 0, 4, 0 } },
	O = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 6, 4, 6 }, { 0, 0, 4, 0 } },
	R = { { 0, 0, 0, 6 }, { 0, 6, 4, 6 }, { 4, 3, 4, 6 }, { 0, 3, 4, 3 }, { 3, 0, 3, 3 } },
	S = { { 0, 6, 4, 6 }, { 0, 3, 0, 6 }, { 0, 3, 4, 3 }, { 4, 0, 4, 3 }, { 0, 0, 4, 0 } },
	T = { { 0, 6, 4, 6 }, { 2, 0, 2, 6 } },
	U = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 0, 4, 0 } },
	V = { { 0, 2, 0, 6 }, { 4, 2, 4, 6 }, { 0, 2, 2, 2 }, { 2, 2, 4, 2 }, { 2, 0, 2, 2 } },
}

-- `frame`: a front, its plane at z = 0, the street at negative z. +x is to the reader's left.
return function(k: any, frame: any, word: string, y: number, unit: number, rgb: { number })
	local put = Frame.put(k, frame, "signs")
	local wide = (#word * 5.6 - 1.6) * unit
	local half = wide / 2 + 1.6 * unit
	put("sign box", -half, y - 1.4 * unit, -1, half, y + 7.4 * unit, 0, BOARD, { material = "SmoothPlastic" })
	for i = 1, #word do
		local left = wide / 2 - (i - 1) * 5.6 * unit -- the reader's left edge of this letter
		for _, s in LETTERS[word:sub(i, i)] do
			local x0, x1 = left - s[1] * unit, left - s[3] * unit
			local y0, y1 = y + s[2] * unit, y + s[4] * unit
			put(
				"tube",
				math.min(x0, x1) - TUBE,
				y0 - TUBE,
				-1.3,
				math.max(x0, x1) + TUBE,
				y1 + TUBE,
				-1,
				rgb,
				{ material = "Neon", solid = false, shadow = false }
			)
		end
	end
	local lamp = put(
		"sign light",
		-0.2,
		y - 1.4 * unit,
		-1.6,
		0.2,
		y - 1.4 * unit + 0.2,
		-1.4,
		rgb,
		{ clear = 1, solid = false, shadow = false }
	)
	k.light(lamp, rgb, 28, 0.8)
end
