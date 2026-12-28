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

-- Main's own line colours: rich, and never pink.
local VIVID: { [string]: Rgb } = {
	orange = { 222, 112, 46 },
	red = { 214, 62, 46 },
	cyan = { 58, 184, 196 },
	amber = { 222, 156, 62 },
}

-- One straight tube on a face, from point to point; `n` sets each a hair apart in depth, so that none share a face.
local function stroke(
	k: Kit.Kit,
	frame: any,
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	thick: number,
	n: number,
	rgb: Rgb
)
	local du, dv = u1 - u0, v1 - v0
	local d0, d1 = 1.5 + (n % 7) * 0.013, 2.3 + (n % 5) * 0.023
	local slant = du ~= 0 and dv ~= 0
	local long = math.sqrt(du * du + dv * dv) + thick
	local size = if slant
		then { long, thick, d1 - d0 }
		else { math.abs(du) + thick, math.abs(dv) + thick, d1 - d0 }
	local cf = frame * k.CF.new((u0 + u1) / 2, (v0 + v1) / 2, (d0 + d1) / 2)
	if slant then
		cf = cf * k.CF.Angles(0, 0, math.atan2(dv, du))
	end
	local p = k.part(
		"Marks",
		"tube",
		size,
		cf,
		rgb,
		{ material = "Neon", solid = false, shadow = false, far = true }
	)
	p:SetAttribute("GlowClass", "tube")
end

-- A tower's name one letter under the other, as tall as the tower's middle, in wide tubes that read from across the
-- map. `at` is its middle along the wall, `y0` its foot.
function Signs.name(k: Kit.Kit, frame: any, name: string, at: number, y0: number, colour: string)
	local put = Common.put(k, frame)
	local cell, thick = 3.2, 0.9
	local rgb = VIVID[colour]
	local high = #name * 6 * cell + cell
	local half = 3.4 * cell
	local board: Kit.Options = { material = "Metal", solid = false, far = true }
	local line: Kit.Options = { material = "Neon", solid = false, shadow = false, far = true }
	local function tube(u0: number, u1: number, v0: number, v1: number, deep: number)
		local p = put("Marks", "tube", u0, u1, v0, v1, 1.95, deep, rgb, line)
		p:SetAttribute("GlowClass", "tube")
	end
	put("Marks", "sign board", at - half, at + half, y0, y0 + high, 0.3, 1.8, BOARD, board)
	for _, side in { -1, 1 } do
		local u = at + side * (half + 0.6)
		put("Marks", "sign frame", u - 0.5, u + 0.5, y0 - 0.4, y0 + high + 0.4, -0.3, 2.3, FRAME, board)
		tube(u - 0.3, u + 0.3, y0 + 0.11, y0 + high - 0.11, 2.62)
	end
	for i = 1, #name do
		local rows = LETTERS[string.sub(name, i, i)]
		local top = y0 + high - cell / 2 - (i - 1) * 6 * cell
		local left = at - 2.5 * cell
		-- Joined strokes through the middles of the cells: runs across and down, and a slant where two cells only touch
		-- at a corner.
		local function on(c: number, r: number): boolean
			return rows[r] ~= nil and string.sub(rows[r], c, c) == "#"
		end
		local function at_(c: number, r: number): (number, number)
			return left + (c - 0.5) * cell, top - (r - 0.5) * cell
		end
		local n = 0
		local function join(c0: number, r0: number, c1: number, r1: number)
			n += 1
			local u0, v0 = at_(c0, r0)
			local u1, v1 = at_(c1, r1)
			stroke(k, frame, u0, v0, u1, v1, thick, n, rgb)
		end
		for r = 1, #rows do
			for c = 1, #rows[r] do
				if not on(c, r) then
					continue
				end
				if on(c + 1, r) and not on(c - 1, r) then
					local e = c
					while on(e + 1, r) do
						e += 1
					end
					join(c, r, e, r)
				end
				if on(c, r + 1) and not on(c, r - 1) then
					local e = r
					while on(c, e + 1) do
						e += 1
					end
					join(c, r, c, e)
				end
				for _, side in { -1, 1 } do
					if on(c + side, r + 1) and not on(c + side, r) and not on(c, r + 1) then
						join(c, r, c + side, r + 1)
					end
				end
			end
		end
	end
end

-- A vertical blade: a long narrow board with a line up each side and the tower's picture at three heights.
function Signs.blade(k: Kit.Kit, frame: any, at: number, y0: number, high: number, colour: string)
	local put = Common.put(k, frame)
	local rgb = VIVID[colour]
	local board: Kit.Options = { material = "Metal", solid = false, far = true }
	local line: Kit.Options = { material = "Neon", solid = false, shadow = false, far = true }
	local half = 4.6
	local function tube(u0: number, u1: number, v0: number, v1: number, hue: Rgb, deep: number)
		local p = put("Marks", "tube", u0, u1, v0, v1, 1.9, deep, hue, line)
		p:SetAttribute("GlowClass", "tube")
	end
	put("Marks", "sign board", at - half, at + half, y0, y0 + high, 0.3, 2.1, BOARD, board)
	for _, side in { -1, 1 } do
		tube(at + side * half - 0.35, at + side * half + 0.35, y0 + 0.11, y0 + high - 0.11, rgb, 2.8)
	end
	-- Our own mark, three times: a diamond inside a diamond, in unbroken strokes.
	for i = 0, 2 do
		local v = y0 + 16 + i * (high - 32) / 2
		local n = i * 8
		for _, reach in { 3.2, 1.4 } do
			local points = { { 0, reach * 2 }, { reach, 0 }, { 0, -reach * 2 }, { -reach, 0 } }
			for index, a in points do
				local b = points[index % #points + 1]
				n += 1
				stroke(k, frame, at + a[1], v + a[2], at + b[1], v + b[2], 0.55, n, rgb)
			end
		end
	end
end

-- A lit floor that stands out as a shallow glazed bay: floor, ceiling with its lamp, a back wall, desks and a plant,
-- mullions and glass. `u` is its middle along the wall, `y` its floor.
function Signs.lounge(k: Kit.Kit, frame: any, u: number, y: number, wide: number)
	local put = Common.put(k, frame)
	local u0, u1 = u - wide / 2, u + wide / 2
	local metal: Kit.Options = { material = "Metal", solid = false, far = true }
	local dark: Kit.Options = { material = "SmoothPlastic", solid = false, shadow = false, far = true }
	local function lit(
		name: string,
		a: number,
		b: number,
		v0: number,
		v1: number,
		d0: number,
		d1: number,
		rgb: Rgb
	)
		local p = put(
			"Lounge",
			name,
			a,
			b,
			v0,
			v1,
			d0,
			d1,
			rgb,
			{ material = "Neon", solid = false, shadow = false, far = true }
		)
		p:SetAttribute("GlowClass", "window")
	end
	put("Lounge", "slab", u0, u1, y - 0.8, y, -0.3, 2.4, FRAME, metal)
	put("Lounge", "slab", u0, u1, y + 9, y + 10, -0.3, 2.4, FRAME, metal)
	for _, a in { u0, u1 - 0.8 } do
		put("Lounge", "cheek", a, a + 0.8, y, y + 9, -0.25, 2.35, FRAME, metal)
	end
	lit("room wall", u0 + 0.8, u1 - 0.8, y, y + 9, -0.2, 0.2, { 116, 88, 58 })
	lit("room lamp", u0 + 1.6, u1 - 1.6, y + 8.7, y + 9, 0.6, 1.6, { 128, 104, 76 })
	-- Dark against the warm wall: desks with screens, a shelf, a plant.
	local n = 0
	for a = u0 + 2.5, u1 - 6, 7 do
		n += 1
		if n % 3 == 0 then
			put("Lounge", "shelf", a, a + 3, y, y + 6.5, 0.2, 1.2, BOARD, dark)
			put("Lounge", "plant", a + 0.6, a + 2.4, y + 6.5, y + 8, 0.3, 1.1, { 44, 74, 52 }, dark)
		else
			put("Lounge", "desk", a, a + 4.2, y + 2.2, y + 2.7, 0.4, 1.5, BOARD, dark)
			put("Lounge", "leg", a + 0.3, a + 0.7, y, y + 2.2, 0.6, 1.3, BOARD, dark)
			put("Lounge", "screen", a + 1.2, a + 2.9, y + 2.7, y + 4.4, 0.6, 0.85, BOARD, dark)
			put("Lounge", "chair", a + 1.3, a + 2.7, y, y + 3.6, 1.55, 1.8, BOARD, dark)
		end
	end
	for a = u0 + 0.8, u1 - 0.8, (wide - 1.6) / math.ceil((wide - 1.6) / 6) do
		put("Lounge", "mullion", a - 0.15, a + 0.15, y, y + 9, 1.95, 2.3, FRAME, metal)
	end
	put("Lounge", "pane", u0 + 0.8, u1 - 0.8, y, y + 9, 2.05, 2.2, { 150, 190, 200 }, {
		material = "Glass",
		solid = false,
		shadow = false,
		clear = 0.85,
		far = true,
	})
end

-- What one tower shows towards the plaza: its name, a blade and lit floors, on one face.
local FRONTS: { [string]: { side: string, name: number, blade: number, rooms: { number }, wide: number, colour: string } } =
	{
		ORVANE = {
			side = "+z",
			name = -20,
			blade = 28,
			rooms = { 8, 97, 8, 133, 8, 169 },
			wide = 22,
			colour = "cyan",
		},
		KALLUM = {
			side = "-z",
			name = -20,
			blade = 28,
			rooms = { 8, 97, 8, 133, 8, 169 },
			wide = 22,
			colour = "orange",
		},
		TESSUM = {
			side = "+z",
			name = -30,
			blade = -16,
			rooms = { 30, 97, 30, 133, 30, 169 },
			wide = 24,
			colour = "amber",
		},
		BRISK = {
			side = "-z",
			name = -30,
			blade = 32,
			rooms = { 8, 97, 8, 119, 8, 212 },
			wide = 22,
			colour = "red",
		},
	}

function Signs.front(k: Kit.Kit, rect: { number }, tower: string)
	local plan = FRONTS[tower]
	local frame, half = Common.face(k, rect, plan.side)
	local before = {}
	for _, item in k.unit:GetDescendants() do
		before[item] = true
	end
	local within = half - 12
	Signs.name(k, frame, tower, math.clamp(plan.name, -within, within), 90, plan.colour)
	Signs.blade(k, frame, math.clamp(plan.blade, -(half - 7), half - 7), 96, 110, plan.colour)
	for i = 1, #plan.rooms, 2 do
		local u = math.clamp(plan.rooms[i], -(half - plan.wide / 2 - 3), half - plan.wide / 2 - 3)
		Signs.lounge(k, frame, u, plan.rooms[i + 1], plan.wide)
	end
	-- Marked: the falling tower (tools/destruction/tower) has no recorded way down for these.
	for _, item in k.unit:GetDescendants() do
		if not before[item] and item:IsA("BasePart") then
			item:SetAttribute("Front", true)
		end
	end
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
					put("Marks", "tube", u0, u1, v - THICK / 2, v + THICK / 2, 1, 1.45 + deep, rgb, line):SetAttribute(
						"Front",
						true
					)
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
					put("Marks", "tube", u - THICK / 2, u + THICK / 2, v0, v1, 1, 1.5 + deep, rgb, line):SetAttribute(
						"Front",
						true
					)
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
