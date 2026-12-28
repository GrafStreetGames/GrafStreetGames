--!strict
-- Signs of thin tubes in straight runs with square corners, on a dark box. Names are our own. Each sign is one group,
-- ready to go dark as a whole when it is shot (not built yet).
local r = require("@lune/roblox")

local Frame = require("../frame")
local Look = require("../look")
local Shape = require("./shape")

local SignUnit = require("../../city/parts/SignUnit")

local Signs = {}

-- The company of a lot (a twin's is its own where the look names one) and its tube colour.
function Signs.company(id: string): (string, { number })
	local lot = Look.lots[id] or Look.lots[(id:gsub("t$", ""))]
	local name = (lot and lot.company) or "ORVANE"
	return name, Look.companies[name].tube
end

local BOARD = { 16, 18, 24 }
local TUBE = 0.24
local PALE = { 226, 238, 244 }

-- Strokes on a grid 2 wide and 4 high: { x0, y0, x1, y1 }, all straight.
local T, M, B = { 0, 4, 2, 4 }, { 0, 2, 2, 2 }, { 0, 0, 2, 0 }
local L, R = { 0, 0, 0, 4 }, { 2, 0, 2, 4 }
local UL, UR, LR = { 0, 2, 0, 4 }, { 2, 2, 2, 4 }, { 2, 0, 2, 2 }
local FONT: { [string]: { { number } } } = {
	A = { L, R, T, M },
	C = { L, T, B },
	D = { L, { 0, 4, 1.5, 4 }, { 0, 0, 1.5, 0 }, { 2, 0.5, 2, 3.5 } },
	E = { L, T, M, B },
	H = { L, R, M },
	I = { { 1, 0, 1, 4 }, T, B },
	K = { L, { 0, 2, 1.2, 2 }, { 1.2, 2, 1.2, 4 }, { 1.2, 4, 2, 4 }, { 1.2, 0, 1.2, 2 }, { 1.2, 0, 2, 0 } },
	L = { L, B },
	M = { L, R, T, { 1, 2, 1, 4 } },
	N = { L, R, T },
	O = { L, R, T, B },
	P = { L, T, M, UR },
	R = { L, T, M, UR, { 1.5, 0, 1.5, 2 } },
	S = { T, UL, M, LR, B },
	-- Slanted arms: built with square strokes it reads as a Y.
	V = { { 0, 4, 0.8, 0 }, { 2, 4, 1.2, 0 }, { 0.8, 0, 1.2, 0 } },
	T = { T, { 1, 0, 1, 4 } },
	U = { L, R, B },
}

local function strokes(
	k: any,
	f: any,
	group: string,
	ch: string,
	left: number,
	foot: number,
	cell: number,
	rgb
)
	-- `left` is along the face as the viewer sees it (to the right is -x).
	for _, s in FONT[ch] do
		if s[1] ~= s[3] and s[2] ~= s[4] then
			local ax, ay = -(left + s[1] * cell), foot + s[2] * cell
			local bx, by = -(left + s[3] * cell), foot + s[4] * cell
			local at = f
				* r.CFrame.new((ax + bx) / 2, (ay + by) / 2, -1.32)
				* r.CFrame.Angles(0, 0, math.atan2(by - ay, bx - ax))
			local long = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			local size = r.Vector3.new(long + TUBE, TUBE, 0.24)
			local options = { material = "Neon", solid = false, shadow = false }
			Frame.part(k, group, "tube", size, at, rgb, options, f)
			continue
		end
		local u0, u1 = left + math.min(s[1], s[3]) * cell, left + math.max(s[1], s[3]) * cell
		local v0, v1 = foot + math.min(s[2], s[4]) * cell, foot + math.max(s[2], s[4]) * cell
		Shape.box(
			k,
			f,
			group,
			"tube",
			-u1 - TUBE / 2,
			v0 - TUBE / 2,
			-1.44,
			-u0 + TUBE / 2,
			v1 + TUBE / 2,
			-1.2,
			rgb,
			{ material = "Neon", solid = false, shadow = false }
		)
	end
end

local function board(k: any, f: any, group: string, x: number, y: number, wide: number, high: number, rgb)
	local part = Shape.box(k, f, group, "sign box", x - wide / 2, y, -1.2, x + wide / 2, y + high, 0, BOARD)
	k.light(part, rgb, 18, 0.9)
end

-- A name in a row (or one letter over the other), centred at (x, foot y) of the face. `cell` is half a letter wide.
local function drawName(
	k: any,
	f: any,
	group: string,
	word: string,
	x: number,
	y: number,
	cell: number,
	rgb,
	upright: boolean?
)
	local n = #word
	local wide = if upright then 2 * cell + 3 else n * 3 * cell - cell + 3
	local high = if upright then n * 5 * cell - cell + 4 else 4 * cell + 4
	board(k, f, group, x, y, wide, high, rgb)
	local left = -x - wide / 2 + 1.5
	for i = 1, n do
		local ch = word:sub(i, i)
		if upright then
			strokes(k, f, group, ch, left, y + 2 + (n - i) * 5 * cell, cell, rgb)
		else
			strokes(k, f, group, ch, left + (i - 1) * 3 * cell, y + 2.4, cell, rgb)
		end
	end
	-- One pale line under the name, or down its side.
	Shape.box(
		k,
		f,
		group,
		"tube",
		x - wide / 2 + 1,
		y + 0.8,
		-1.44,
		x + wide / 2 - 1,
		y + 0.8 + TUBE,
		-1.2,
		PALE,
		{ material = "Neon", solid = false, shadow = false }
	)
end

function Signs.name(
	k: any,
	f: any,
	group: string,
	word: string,
	x: number,
	y: number,
	cell: number,
	rgb,
	upright: boolean?
)
	SignUnit.draw(k, "name", function()
		drawName(k, f, group, word, x, y, cell, rgb, upright)
	end)
end

return Signs
