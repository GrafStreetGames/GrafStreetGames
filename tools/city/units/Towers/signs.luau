--!strict
-- The one large picture sign of each tower, 24 studs wide and 60 high: the name read downwards and our own picture
-- beside it. It hangs on the face towards the plaza; no name is repeated round the tower.
local Common = require("./common")
local Kit = require("../../kit")

type Rgb = { number }

local Signs = {}

local BOARD, FRAME = { 16, 18, 24 }, { 54, 56, 62 }

local LETTERS: { [string]: { string } } = {
	A = { ".###.", "#...#", "#####", "#...#", "#...#" },
	B = { "####.", "#...#", "####.", "#...#", "####." },
	E = { "#####", "#....", "####.", "#....", "#####" },
	I = { "#####", "..#..", "..#..", "..#..", "#####" },
	K = { "#...#", "#..#.", "###..", "#..#.", "#...#" },
	L = { "#....", "#....", "#....", "#....", "#####" },
	M = { "#...#", "##.##", "#.#.#", "#...#", "#...#" },
	N = { "#...#", "##..#", "#.#.#", "#..##", "#...#" },
	O = { ".###.", "#...#", "#...#", "#...#", ".###." },
	R = { "####.", "#...#", "####.", "#..#.", "#...#" },
	S = { ".####", "#....", ".###.", "....#", "####." },
	T = { "#####", "..#..", "..#..", "..#..", "..#.." },
	U = { "#...#", "#...#", "#...#", "#...#", ".###." },
	V = { "#...#", "#...#", "#...#", ".#.#.", "..#.." },
}

-- "#" is the tower's colour, "o" the second colour, "+" the pale one.
local PICTURES: { [string]: { rows: { string }, main: Rgb, second: Rgb, pale: Rgb } } = {
	-- A hanging lantern with its tassel.
	TESSUM = {
		main = { 220, 136, 48 },
		second = { 190, 70, 44 },
		pale = { 244, 214, 152 },
		rows = {
			"...++...",
			"...++...",
			"...++...",
			"..oooo..",
			".oooooo.",
			"..####..",
			".######.",
			"##+##+##",
			"##+##+##",
			"#++##++#",
			"#++##++#",
			"#++##++#",
			"##+##+##",
			"##+##+##",
			".######.",
			"..####..",
			".oooooo.",
			"..oooo..",
			"...++...",
			"..#..#..",
			"...##...",
			"..####..",
			"..#..#..",
			"..#..#..",
			"..#..#..",
			".....#..",
			"........",
			"oooooooo",
			"........",
			"..oooo..",
			"........",
			"...oo...",
		},
	},
	-- A rocket climbing past two stars.
	ORVANE = {
		main = { 116, 200, 224 },
		second = { 60, 112, 170 },
		pale = { 226, 244, 248 },
		rows = {
			".+......",
			"+++.....",
			".+......",
			"...++...",
			"...++...",
			"..++++..",
			"..++++..",
			".++++++.",
			".++##++.",
			".+####+.",
			".+####+.",
			".++##++.",
			".++++++.",
			".++++++.",
			".oooooo.",
			".++++++.",
			"o++++++o",
			"oo++++oo",
			"oo.++.oo",
			"o..##..o",
			"..####..",
			"..####..",
			"...##...",
			"..#..#..",
			"...##..+",
			"...##.++",
			".......+",
			"...##...",
			"........",
			".+.##...",
			"........",
			"...oo...",
		},
	},
	-- A steaming bowl of noodles with two sticks.
	KALLUM = {
		main = { 224, 84, 44 },
		second = { 232, 168, 70 },
		pale = { 236, 226, 208 },
		rows = {
			"..+.....",
			"...+..+.",
			"...+...+",
			"..+....+",
			".+....+.",
			".+...+..",
			"..+..+..",
			"...+..+.",
			"...+...+",
			"........",
			"......oo",
			".....oo.",
			"....oooo",
			"...oooo.",
			"...oo...",
			"..oo....",
			".oooooo.",
			"oooooooo",
			"++++++++",
			"########",
			"########",
			"#+#+#+#+",
			"+#+#+#+#",
			"########",
			".######.",
			".######.",
			"..####..",
			"..++++..",
			"........",
			"oooooooo",
			"........",
			".######.",
		},
	},
	-- A cold bottle with a leaf on it, and bubbles.
	BRISK = {
		main = { 96, 180, 72 },
		second = { 196, 220, 96 },
		pale = { 224, 244, 224 },
		rows = {
			"......+.",
			".+......",
			"....+...",
			"...oo...",
			"...oo...",
			"...##...",
			"...##...",
			"...##...",
			"..####..",
			".######.",
			"########",
			"########",
			"++++++++",
			"++++o+++",
			"+++oo+++",
			"++ooo+++",
			"+ooo++++",
			"+oo+++++",
			"+o++++++",
			"++++++++",
			"########",
			"##+#####",
			"##+#####",
			"#####+##",
			"########",
			"########",
			".######.",
			"........",
			"..+.....",
			".....+..",
			"........",
			"oooooooo",
		},
	},
}

-- Full strength glows so much that the picture washes out.
local function dim(rgb: Rgb): Rgb
	return { rgb[1] * 0.68, rgb[2] * 0.68, rgb[3] * 0.68 }
end

-- `at` is the middle of the sign along the wall, `y0` its foot.
function Signs.build(k: Kit.Kit, frame: any, name: string, at: number, y0: number)
	local put = Common.put(k, frame)
	local picture = PICTURES[name]
	local board: Kit.Options = { material = "Metal", solid = false, far = true }
	local line: Kit.Options = { material = "Neon", solid = false, shadow = false, far = true }
	put("Marks", "sign board", at - 12, at + 12, y0, y0 + 60, 0.1, 1, BOARD, board)
	for _, y in { y0 - 1, y0 + 60 } do
		put("Marks", "sign frame", at - 13, at + 13, y, y + 1, -0.4, 1.6, FRAME, board)
	end
	for _, u in { at - 13, at + 12 } do
		put("Marks", "sign frame", u, u + 1, y0, y0 + 60, -0.4, 1.6, FRAME, board)
	end
	-- The name, one letter under the other.
	local cell = 1.3
	local top = y0 + 30 + (#name * 6 - 1) * cell / 2
	for i = 1, #name do
		local high = top - (i - 1) * 6 * cell
		Common.blocks(LETTERS[string.sub(name, i, i)], function(a, b, first, last)
			put(
				"Marks",
				"letter",
				at - 10 + a * cell,
				at - 10 + b * cell,
				high - last * cell,
				high - first * cell,
				1,
				1.5,
				dim(picture.pale),
				line
			)
		end)
	end
	local size = 1.7
	local left, up = at - 2.6, y0 + 30 + #picture.rows * size / 2
	for _, pair in { { "#", picture.main }, { "o", picture.second }, { "+", picture.pale } } do
		Common.blocks(picture.rows, function(a, b, first, last)
			put(
				"Marks",
				"picture",
				left + a * size,
				left + b * size,
				up - last * size,
				up - first * size,
				1,
				1.4,
				dim(pair[2] :: Rgb),
				line
			)
		end, pair[1] :: string)
	end
end

return Signs
