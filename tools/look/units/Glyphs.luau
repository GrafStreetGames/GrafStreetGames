--!strict
-- Our own sign script: abstract marks that read as a language from far away. They are no letters of any
-- alphabet and mean nothing. Thin broken strokes around one or two solid seeds.
local Kit = require("../kit")
local Types = require("../types")

type Rgb = Types.Rgb
export type Glyph = { string }

local Glyphs = {}

Glyphs.WIDE = 7
Glyphs.HIGH = 8

-- Rows from top to bottom, 7 x 8.
Glyphs.set = {
	{ "##..###", "##....#", "....#.#", ".####.#", "#......", "#...###", "..#...#", "###...#" },
	{ "#.....#", "####..#", "...#..#", ".#.#...", ".#.####", ".#.....", "....##.", "###.##." },
	{ "#..####", "#....#.", "#.##.#.", "#.##...", "#...###", "###.#..", "......#", "##.##.#" },
	{ ".##.#.#", ".##.#..", "....#..", "######.", "#....#.", "#.##.#.", "..##..#", "##....#" },
	{ "###.###", "......#", ".##...#", ".##.###", ".....#.", "#.#...#", "#.#.###", "###...#" },
	{ ".######", ".#.....", "##.##.#", "...##.#", "####..#", "......#", ".##.###", ".##...#" },
	{ "#.....#", "#.##..#", "#.#####", "#......", "####.##", "...#.##", ".#.#...", "##.####" },
	{ "####..#", "...#.##", "..#..##", ".#.....", "#...###", "#.#...#", "..#.#..", "###.#.#" },
	{ ".#..###", ".#....#", ".####.#", "....#..", ".##.#.#", ".##....", "....###", "#####.." },
	{ "###.#.#", "....#.#", ".##.#..", ".##..##", "#.....#", "###.#..", "..#.#.#", "..#.###" },
	{ "#.#####", "#.....#", "#..##.#", "...##..", "###...#", "..#.###", "..#....", "###.##." },
	{ "######.", "......#", "##.##.#", "##..#..", "...#..#", "####.##", ".......", "#.#####" },
} :: { Glyph }

-- Small marks for running text, 3 x 4.
local SMALL: { Glyph } = {
	{ "###", "#..", "#.#", "..#" },
	{ "#.#", "###", "..#", ".##" },
	{ "##.", ".#.", "###", "#.." },
	{ ".##", ".#.", "##.", "#.#" },
	{ "###", ".#.", "#.#", "#.." },
	{ "#..", "###", "#.#", ".#." },
}

function Glyphs.isOn(glyph: Glyph, column: number, rowFromBottom: number): boolean
	local row = glyph[#glyph - rowFromBottom]
	return row ~= nil and row:sub(column + 1, column + 1) == "#"
end

-- Flat glyph as few rectangles: level runs first, then runs of equal rows join upwards.
function Glyphs.panes(
	into: { Types.Pane },
	glyph: Glyph,
	u: number,
	v: number,
	pixel: number,
	colour: Rgb,
	alpha: number?
)
	local high, wide = #glyph, #glyph[1]
	for row = 0, high - 1 do
		local start: number? = nil
		for column = 0, wide do
			local on = column < wide and Glyphs.isOn(glyph, column, row)
			if on and not start then
				start = column
			elseif not on and start then
				table.insert(into, {
					u = u + start * pixel,
					v = v + row * pixel,
					w = (column - start) * pixel,
					h = pixel,
					colour = colour,
					alpha = alpha,
				})
				start = nil
			end
		end
	end
end

-- A column of glyphs, read downwards. Returns its height.
function Glyphs.column(
	into: { Types.Pane },
	picks: { number },
	u: number,
	top: number,
	pixel: number,
	colours: { Rgb },
	alpha: number?
): number
	local step = (Glyphs.HIGH + 2) * pixel
	for index, pick in picks do
		local colour = colours[(index - 1) % #colours + 1]
		Glyphs.panes(into, Glyphs.set[pick], u, top - index * step + 2 * pixel, pixel, colour, alpha)
	end
	return #picks * step - 2 * pixel
end

-- Lines of small running text with word gaps and ragged ends.
function Glyphs.text(
	into: { Types.Pane },
	seed: number,
	u: number,
	top: number,
	w: number,
	lines: number,
	pixel: number,
	colour: Rgb,
	alpha: number?
)
	local random = Kit.random(seed)
	for line = 0, lines - 1 do
		local finish = u + w * (0.55 + random() * 0.45)
		local at = u + (if line % 3 == 0 then 0 else pixel * 2)
		while at + 3 * pixel <= finish do
			if random() < 0.16 then
				at += pixel * 3
			else
				local mark = SMALL[1 + math.floor(random() * #SMALL)]
				Glyphs.panes(into, mark, at, top - (line + 1) * 6 * pixel, pixel, colour, alpha)
				at += pixel * 4
			end
		end
	end
end

return Glyphs
