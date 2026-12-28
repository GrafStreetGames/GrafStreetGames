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
	-- Both are line pictures: tubes along the outlines, each edge once.
	local THICK = 0.45
	local function outline(
		rows: { string },
		mark: string,
		left: number,
		up: number,
		cell: number,
		rgb: Rgb,
		done: any,
		deep: number
	)
		-- Each colour a hair narrower, so that tubes which meet at a corner share no face.
		local THICK = THICK - deep / 5
		local function on(c: number, r: number): boolean
			return rows[r] ~= nil and string.sub(rows[r], c, c) == mark
		end
		local wide = #rows[1]
		-- Level edges, then upright ones, joined into straight runs.
		for edge = 0, #rows do
			local c = 1
			while c <= wide do
				local e = c
				while e <= wide and on(e, edge) ~= on(e, edge + 1) and not done[`h{e},{edge}`] do
					done[`h{e},{edge}`] = true
					e += 1
				end
				if e > c then
					local v = up - edge * cell
					-- A hair longer than the upright tubes are wide, so that no sides share a plane at the corners.
					local u0, u1 =
						left + (c - 1) * cell - THICK / 2 - 0.03, left + (e - 1) * cell + THICK / 2 + 0.03
					put("Marks", "tube", u0, u1, v - THICK / 2, v + THICK / 2, 1, 1.45 + deep, rgb, line)
				end
				c = math.max(e, c + 1)
			end
		end
		for edge = 0, wide do
			local r = 1
			while r <= #rows do
				local e = r
				while e <= #rows and on(edge, e) ~= on(edge + 1, e) and not done[`v{edge},{e}`] do
					done[`v{edge},{e}`] = true
					e += 1
				end
				if e > r then
					local u = left + edge * cell
					local v0, v1 =
						up - (e - 1) * cell - THICK / 2 - 0.03, up - (r - 1) * cell + THICK / 2 + 0.03
					put("Marks", "tube", u - THICK / 2, u + THICK / 2, v0, v1, 1, 1.5 + deep, rgb, line)
				end
				r = math.max(e, r + 1)
			end
		end
	end
	-- The name, one letter under the other.
	local cell = 1.3
	local top = y0 + 30 + (#name * 6 - 1) * cell / 2
	for i = 1, #name do
		local high = top - (i - 1) * 6 * cell
		outline(LETTERS[string.sub(name, i, i)], "#", at - 10, high, cell, picture.pale, {}, 0)
	end
	local size = 1.7
	local left, up = at - 2.6, y0 + 30 + #picture.rows * size / 2
	local done = {}
	for n, pair in { { "#", picture.main }, { "o", picture.second }, { "+", picture.pale } } do
		outline(picture.rows, pair[1] :: string, left, up, size, pair[2] :: Rgb, done, n * 0.1)
	end
end

return Signs
