--!strict
-- Names and marks in tubes. A face is a CFrame on a wall: -z points out to the reader, +x to the reader's left,
-- y is the world height. Every stroke is two tubes side by side: the outline of a fat stroke, 1.4 apart.
local r = require("@lune/roblox")

local Frame = require("../../frame")
local Look = require("../../look")

local SignUnit = require("../../../city/parts/SignUnit")

local Name = {}

local V, CF = r.Vector3, r.CFrame

local TUBE = 0.45
local HALF = 0.9 -- half the distance between the two tubes of a stroke

type Rect = { number } -- x0, y0, x1, y1, x to the reader's right

-- Stroke centre lines on a grid 2 wide and 2 high.
local T, M, B = { 0, 2, 2, 2 }, { 0, 1, 2, 1 }, { 0, 0, 2, 0 }
local L, R = { 0, 0, 0, 2 }, { 2, 0, 2, 2 }
local UL, UR, LR = { 0, 1, 0, 2 }, { 2, 1, 2, 2 }, { 2, 0, 2, 1 }
local FONT: { [string]: { { number } } } = {
	A = { L, R, T, M },
	C = { L, T, B },
	E = { L, T, { 0, 1, 1.5, 1 }, B },
	L = { L, B },
	M = { L, R, T, { 1, 0.8, 1, 2 } },
	N = { L, R, { 0, 2, 1, 2 }, { 1, 0, 1, 2 }, { 1, 0, 2, 0 } },
	O = { L, R, T, B },
	P = { L, T, M, UR },
	R = { L, T, M, UR, { 1.4, 0, 1.4, 1 } },
	S = { T, UL, M, LR, B },
	T = { T, { 1, 0, 1, 2 } },
	U = { L, R, B },
}

local function inside(rects: { Rect }, x: number, y: number): boolean
	for _, q in rects do
		if x > q[1] and x < q[3] and y > q[2] and y < q[4] then
			return true
		end
	end
	return false
end

local function cuts(values: { number }): { number }
	table.sort(values)
	local out = {}
	for _, v in values do
		if #out == 0 or v - out[#out] > 0.001 then
			table.insert(out, v)
		end
	end
	return out
end

-- The boundary of a union of rectangles, as straight runs { x0, y0, x1, y1 }.
local function outline(rects: { Rect }): { { number } }
	local xs, ys = {}, {}
	for _, q in rects do
		table.insert(xs, q[1])
		table.insert(xs, q[3])
		table.insert(ys, q[2])
		table.insert(ys, q[4])
	end
	xs, ys = cuts(xs), cuts(ys)
	local function filled(i: number, j: number): boolean
		if i < 1 or j < 1 or i >= #xs or j >= #ys then
			return false
		end
		return inside(rects, (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2)
	end
	local runs = {}
	-- Upright edges, then level ones, joined where they go on.
	for i = 1, #xs do
		local from: number? = nil
		for j = 1, #ys do
			local edge = j < #ys and filled(i - 1, j) ~= filled(i, j)
			if edge and not from then
				from = ys[j]
			elseif not edge and from then
				table.insert(runs, { xs[i], from :: number, xs[i], ys[j] })
				from = nil
			end
		end
	end
	for j = 1, #ys do
		local from: number? = nil
		for i = 1, #xs do
			local edge = i < #xs and filled(i, j - 1) ~= filled(i, j)
			if edge and not from then
				from = xs[i]
			elseif not edge and from then
				table.insert(runs, { from :: number, ys[j], xs[i], ys[j] })
				from = nil
			end
		end
	end
	return runs
end

-- A letter `wide` by `high`.
local function letter(ch: string, wide: number, high: number): { Rect }
	local h = math.min(HALF, wide * 0.115)
	local rects = {}
	for _, s in FONT[ch] do
		local x0, x1 = h + s[1] / 2 * (wide - 2 * h), h + s[3] / 2 * (wide - 2 * h)
		local y0, y1 = h + s[2] / 2 * (high - 2 * h), h + s[4] / 2 * (high - 2 * h)
		table.insert(rects, { x0 - h, y0 - h, x1 + h, y1 + h })
	end
	return rects
end

local function tubes(
	k: any,
	face: any,
	group: string,
	runs: { { number } },
	left: number,
	foot: number,
	z: number,
	rgb,
	count
)
	local put = Frame.put(k, face, group)
	for _, s in runs do
		local u0, u1 = left - s[3], left - s[1]
		count.n += 1
		put(
			"tube",
			u0 - TUBE / 2,
			foot + s[2] - TUBE / 2,
			z - TUBE,
			u1 + TUBE / 2,
			foot + s[4] + TUBE / 2,
			z,
			rgb,
			{ material = "Neon", solid = false, shadow = false }
		)
	end
end

-- A box from (u0, v0) to (u1, v1) of a letter, `across` wide, turned in the face's plane. u is to the reader's right.
local function slant(
	k: any,
	face: any,
	group: string,
	name: string,
	a: { number },
	b: { number },
	left,
	foot,
	z0,
	z1,
	across,
	long,
	rgb,
	options,
	count
)
	local ax, ay = left - a[1], foot + a[2]
	local bx, by = left - b[1], foot + b[2]
	local at = face
		* CF.new((ax + bx) / 2, (ay + by) / 2, (z0 + z1) / 2)
		* CF.Angles(0, 0, math.atan2(by - ay, bx - ax))
	local size = V.new(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) + long, across, z1 - z0)
	count.n += 1
	Frame.part(k, group, name, size, at, rgb, options, face)
end

-- D, K and V are slanted: built with square strokes they read as other letters (a V as a Y, a D as a block).
type Shape = { loops: { { { number } } }, plates: { { { number } } } } -- tube loops; middle lines of the dim plate

local function slanted(ch: string, wide: number, high: number): Shape?
	local h = math.min(HALF, wide * 0.115)
	local s = 2 * h -- the stroke's width
	if ch == "V" then
		local arm = 2.2 * h
		local notch = high * (arm - h) / (wide / 2 - h)
		return {
			loops = {
				{
					{ 0, high },
					{ arm, high },
					{ wide / 2, notch },
					{ wide - arm, high },
					{ wide, high },
					{ wide / 2 + h, 0 },
					{ wide / 2 - h, 0 },
				},
			},
			plates = {
				{ { arm / 2, high - 0.2 }, { wide / 2 - 0.3 * h, 0.5 } },
				{ { wide - arm / 2, high - 0.2 }, { wide / 2 + 0.3 * h, 0.5 } },
			},
		}
	elseif ch == "D" then
		local turn, low, up = 0.6 * wide, 0.27 * high, 0.73 * high
		return {
			loops = {
				{ { 0, 0 }, { 0, high }, { turn, high }, { wide, up }, { wide, low }, { turn, 0 } },
				{
					{ s, s },
					{ s, high - s },
					{ turn - 0.4 * s, high - s },
					{ wide - s, up - 0.4 * s },
					{ wide - s, low + 0.4 * s },
					{ turn - 0.4 * s, s },
				},
			},
			plates = {
				{ { h, 0.4 }, { h, high - 0.4 } },
				{ { s, high - h }, { turn - 0.2 * s, high - h } },
				{ { turn - 0.2 * s, high - h }, { wide - h, up - 0.2 * s } },
				{ { wide - h, up - 0.2 * s }, { wide - h, low + 0.2 * s } },
				{ { wide - h, low + 0.2 * s }, { turn - 0.2 * s, h } },
				{ { turn - 0.2 * s, h }, { s, h } },
			},
		}
	elseif ch == "K" then
		return {
			loops = {
				{
					{ 0, 0 },
					{ 0, high },
					{ s, high },
					{ s, 0.65 * high },
					{ wide - 1.2 * s, high },
					{ wide, high },
					{ s + 0.25 * wide, 0.5 * high },
					{ wide, 0 },
					{ wide - 1.2 * s, 0 },
					{ s, 0.35 * high },
					{ s, 0 },
				},
			},
			plates = {
				{ { h, 0.4 }, { h, high - 0.4 } },
				{ { s + 0.2, 0.55 * high }, { wide - 0.6 * s, high - 0.3 } },
				{ { s + 0.2, 0.45 * high }, { wide - 0.6 * s, 0.3 } },
			},
		}
	end
	return nil
end

-- A dim plate in the company's colour between a letter's two tubes: the letter reads as one heavy shape from far
-- off, and only its thin edges glow.
local function fill(k: any, face: any, group: string, rects: { Rect }, left: number, foot: number, rgb, count)
	local put = Frame.put(k, face, group)
	local dim = { math.floor(rgb[1] * 0.75), math.floor(rgb[2] * 0.75), math.floor(rgb[3] * 0.75) }
	for _, q in rects do
		count.n += 1
		put("letter fill", left - q[3], foot + q[2], -1.56, left - q[1], foot + q[4], -1.5, dim, {
			material = "SmoothPlastic",
			solid = false,
			shadow = false,
		})
	end
end

-- One letter's two shapes: the dim plate (when `filled`) and the tubes round it.
local function glyph(
	k: any,
	face: any,
	group: string,
	ch: string,
	wide,
	high,
	left,
	foot,
	z,
	rgb,
	count,
	filled: boolean
)
	local shape = slanted(ch, wide, high)
	if not shape then
		if filled then
			fill(k, face, group, letter(ch, wide, high), left, foot, rgb, count)
		end
		tubes(k, face, group, outline(letter(ch, wide, high)), left, foot, z, rgb, count)
		return
	end
	local tube = { material = "Neon", solid = false, shadow = false }
	for _, points in shape.loops do
		for i, a in points do
			-- Every other one a hair thinner, so that two that cross at a corner share no face.
			local b = points[i % #points + 1]
			slant(
				k,
				face,
				group,
				"tube",
				a,
				b,
				left,
				foot,
				z - TUBE,
				z - (i % 2) * 0.006,
				TUBE,
				TUBE,
				rgb,
				tube,
				count
			)
		end
	end
	if filled then
		local dim = { math.floor(rgb[1] * 0.75), math.floor(rgb[2] * 0.75), math.floor(rgb[3] * 0.75) }
		local paint = { material = "SmoothPlastic", solid = false, shadow = false }
		local across = math.min(HALF, wide * 0.115) * 1.8
		for i, plate in shape.plates do
			local back = -1.5 - (i % 6) * 0.004
			slant(
				k,
				face,
				group,
				"letter fill",
				plate[1],
				plate[2],
				left,
				foot,
				-1.56,
				back,
				across,
				0,
				dim,
				paint,
				count
			)
		end
	end
end

local function board(
	k: any,
	face: any,
	group: string,
	x: number,
	y0: number,
	wide: number,
	high: number,
	rgb,
	count,
	deep: number?
)
	local c = Look.colours.board
	count.n += 1
	local part = Frame.put(k, face, group)(
		"sign box",
		x - wide / 2,
		y0,
		-1.5,
		x + wide / 2,
		y0 + high,
		(deep or 1.5) - 1.5,
		c.rgb,
		{ material = c.material }
	)
	k.light(part, rgb, 30, 0.7)
end

-- A name with its letters one over the other, its lowest edge at `y`; letters 8 by 10 times `scale`.
local function drawUpright(
	k: any,
	face: any,
	group: string,
	word: string,
	x: number,
	y: number,
	scale: number,
	rgb,
	count,
	deep: number?
)
	local wide, high, pitch = 8 * scale, 10 * scale, 13 * scale
	local all = (#word - 1) * pitch + high
	board(k, face, group, x, y - 3 * scale, wide + 6 * scale, all + 6 * scale, rgb, count, deep)
	for i = 1, #word do
		local foot = y + (#word - i) * pitch
		glyph(k, face, group, word:sub(i, i), wide, high, x + wide / 2, foot, -1.5, rgb, count, true)
	end
end

function Name.upright(
	k: any,
	face: any,
	group: string,
	word: string,
	x: number,
	y: number,
	scale: number,
	rgb,
	count,
	deep: number?
)
	SignUnit.draw(k, "name", function()
		drawUpright(k, face, group, word, x, y, scale, rgb, count, deep)
	end)
end

-- A name in a row, centred at x, its foot at y. `boxed` false leaves it see-through.
local function drawLevel(
	k: any,
	face: any,
	group: string,
	word: string,
	x: number,
	y: number,
	scale: number,
	rgb,
	count,
	boxed: boolean
)
	local wide, high, pitch = 8 * scale, 10 * scale, 9.6 * scale
	local all = (#word - 1) * pitch + wide
	if boxed then
		board(k, face, group, x, y - 2 * scale, all + 4 * scale, high + 4 * scale, rgb, count)
	end
	for i = 1, #word do
		local left = x + all / 2 - (i - 1) * pitch
		glyph(
			k,
			face,
			group,
			word:sub(i, i),
			wide,
			high,
			left,
			y,
			if boxed then -1.5 else 0,
			rgb,
			count,
			boxed
		)
	end
end

function Name.level(
	k: any,
	face: any,
	group: string,
	word: string,
	x: number,
	y: number,
	scale: number,
	rgb,
	count,
	boxed: boolean
)
	SignUnit.draw(k, "name", function()
		drawLevel(k, face, group, word, x, y, scale, rgb, count, boxed)
	end)
end

-- A 5 x 5 pixel figure, `size` across, centred at (x, y): its outline and a second tube inside it.
local function drawMark(
	k: any,
	face: any,
	group: string,
	mark: { string },
	x: number,
	y: number,
	size: number,
	rgb,
	count
)
	local cell = size / 5
	local rects = {}
	for row, line in mark do
		for col = 1, #line do
			if line:sub(col, col) == "#" then
				table.insert(rects, { (col - 1) * cell, (5 - row) * cell, col * cell, (6 - row) * cell })
			end
		end
	end
	-- The same figure shrunk by the distance between the tubes.
	local gap = math.min(2 * HALF, cell * 0.3)
	local xs, ys = {}, {}
	for i = 0, 5 do
		for _, o in { -gap, 0, gap } do
			table.insert(xs, i * cell + o)
			table.insert(ys, i * cell + o)
		end
	end
	xs, ys = cuts(xs), cuts(ys)
	local inner = {}
	for i = 1, #xs - 1 do
		for j = 1, #ys - 1 do
			local u, v = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
			local all = true
			for _, du in { -gap, 0, gap } do
				for _, dv in { -gap, 0, gap } do
					all = all and inside(rects, u + du * 0.999 + 0.0013, v + dv * 0.999 + 0.0017)
				end
			end
			if all then
				table.insert(inner, { xs[i], ys[j], xs[i + 1] + 0.002, ys[j + 1] + 0.002 })
			end
		end
	end
	-- Cells that touch along a whole edge count as one figure, so there is no tube between them.
	local joined = {}
	for _, q in rects do
		table.insert(joined, { q[1], q[2], q[3] + 0.002, q[4] + 0.002 })
	end
	board(k, face, group, x, y - size / 2 - 2, size + 4, size + 4, rgb, count)
	tubes(k, face, group, outline(joined), x + size / 2, y - size / 2, -1.5, rgb, count)
	tubes(k, face, group, outline(inner), x + size / 2, y - size / 2, -1.5, rgb, count)
end

function Name.mark(
	k: any,
	face: any,
	group: string,
	mark: { string },
	x: number,
	y: number,
	size: number,
	rgb,
	count
)
	SignUnit.draw(k, "mark", function()
		drawMark(k, face, group, mark, x, y, size, rgb, count)
	end)
end

return Name
