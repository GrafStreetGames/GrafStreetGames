--!strict
-- The one family of the four towers (user's order: they look alike, a logo and a name tell them apart). Each has an
-- open lobby on the promenade, storeys to fight on above it with windows and balconies to leave by, a roof terrace,
-- and a shaft on one facade grid. A tower adds only its accent colour, its mark, its crown and one movement.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

type Rgb = Palette.Rgb
type Rect = { number } -- x0, z0, x1, z1

local Family = {}

local BODY, PIER, BAND = { 46, 53, 68 }, { 126, 136, 152 }, { 214, 210, 200 }
-- Indoors no sky light arrives: a player must still stand out against whatever is behind.
local INBODY = { 116, 126, 146 }
local GLASS, FLOOR, INNER = { 70, 112, 138 }, { 150, 150, 148 }, { 172, 176, 182 }
local BOARD, LIT = { 18, 20, 26 }, { 240, 244, 236 }

Family.ROOF = 86 -- top of the terrace that the shaft stands on
Family.INSET = 14 -- how far the shaft stands back from the footprint
local LEVELS = { 28, 42, 56, 70, 86 } -- heights of the floors a player stands on
local WALL = 2

local FONT: { [string]: { string } } = {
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

-- The name in voxel letters on a dark board, `d` studs out from the wall, no wider than `wide`.
function Family.name(
	k: Kit.Kit,
	frame: any,
	text: string,
	y: number,
	wide: number,
	d: number,
	rgb: Rgb,
	far: boolean
)
	local put = Common.put(k, frame)
	local cols = #text * 6 - 1
	local cell = math.min(1.8, (wide - 2) / cols)
	local w, h = cols * cell, 5 * cell
	local board: Kit.Options = { material = "Metal", solid = false, far = far }
	local line: Kit.Options = { material = "Neon", solid = false, shadow = false, far = far }
	put("Marks", "name board", -w / 2 - 1, w / 2 + 1, y - h / 2 - 1, y + h / 2 + 1, d, d + 0.8, BOARD, board)
	for row = 1, 5 do
		local dots = {}
		for i = 1, #text do
			table.insert(dots, FONT[string.sub(text, i, i)][row])
		end
		local bits = table.concat(dots, ".")
		local at = 1
		while true do
			local a, b = string.find(bits, "#+", at)
			if not a or not b then
				break
			end
			local top = y + h / 2 - (row - 1) * cell
			put(
				"Marks",
				"letter",
				-w / 2 + (a - 1) * cell,
				-w / 2 + b * cell,
				top - cell,
				top,
				d + 0.8,
				d + 1.4,
				rgb,
				line
			)
			at = b + 1
		end
	end
end

-- What is left of `rect` after the holes are cut out of it.
local function rest(rect: Rect, holes: { Rect }): { Rect }
	local out = { rect }
	for _, h in holes do
		local after = {}
		for _, r in out do
			if h[1] >= r[3] or h[3] <= r[1] or h[2] >= r[4] or h[4] <= r[2] then
				table.insert(after, r)
				continue
			end
			local low, high = math.max(r[2], h[2]), math.min(r[4], h[4])
			if h[2] > r[2] then
				table.insert(after, { r[1], r[2], r[3], h[2] })
			end
			if h[4] < r[4] then
				table.insert(after, { r[1], h[4], r[3], r[4] })
			end
			if h[1] > r[1] then
				table.insert(after, { r[1], low, h[1], high })
			end
			if h[3] < r[3] then
				table.insert(after, { h[3], low, r[3], high })
			end
		end
		out = after
	end
	return out
end

-- The corners of the footprint, the notch cut out of it.
local function outline(t: Layout.Tower): { Rect }
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local n = t.notch
	if not n then
		return { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } }
	end
	local points = { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } }
	for i, p in points do
		if (p[1] == n[1] or p[1] == n[3]) and (p[2] == n[2] or p[2] == n[4]) then
			local ix = if p[1] == n[1] then n[3] else n[1]
			local iz = if p[2] == n[2] then n[4] else n[2]
			local before = points[(i - 2) % #points + 1]
			local first = if before[1] == p[1] then { p[1], iz } else { ix, p[2] }
			local last = if before[1] == p[1] then { ix, p[2] } else { p[1], iz }
			points[i] = first
			table.insert(points, i + 1, { ix, iz })
			table.insert(points, i + 2, last)
			break
		end
	end
	return points
end

-- The bridges to the neighbours, given for the north half: which wall, the z range and where the far end lies.
-- `steps` are blocks on the neighbour's roof, so that the way back up needs no jetpack.
type Bridge = { x: number, far: number, z0: number, z1: number, roof: number }
local BRIDGES: { [string]: Bridge } = {
	ORVANE = { x = -132, far = -88, z0 = -209.4, z1 = -201.6, roof = 44 }, -- Garden pavilion
	TESSUM = { x = 112, far = 92, z0 = -210, z1 = -202.5, roof = 48 }, -- Office south
}
local TURNED = { KALLUM = "ORVANE", BRISK = "TESSUM" }

local function bridgeOf(t: Layout.Tower): Bridge
	local own = BRIDGES[t.name]
	if own then
		return own
	end
	local b = BRIDGES[(TURNED :: any)[t.name]]
	return { x = -b.x, far = -b.far, z0 = -b.z1, z1 = -b.z0, roof = b.roof }
end

local function bridge(k: Kit.Kit, t: Layout.Tower, glow: Rgb)
	local b = bridgeOf(t)
	local way = if b.far > b.x then 1 else -1
	local x0, x1 = math.min(b.x, b.far), math.max(b.x, b.far)
	local METAL: Kit.Options = { material = "Metal" }
	k.box("Bridges", "bridge deck", x0, 54.4, b.z0, x1, 55.96, b.z1, PIER, METAL)
	k.box("Bridges", "bridge light", x0 + 0.5, 53.9, b.z0 + 3, x1 - 0.5, 54.4, b.z1 - 3, glow, Common.LINE)
	for _, z in { b.z0, b.z1 - 0.4 } do
		k.box("Bridges", "bridge rail", x0, 59, z, x1, 59.5, z + 0.4, BAND, METAL)
		for x = x0 + 1, x1 - 1, (x1 - x0 - 2) / 4 do
			k.box("Bridges", "bridge post", x - 0.2, 55.96, z + 0.05, x + 0.2, 59, z + 0.35, BAND, METAL)
		end
	end
	-- Steps on the neighbour's roof, under the far end.
	local rise = 55.96 - b.roof
	local n = math.max(1, math.ceil(rise / 4) - 1)
	for i = 1, n do
		local at = b.far + way * (i - 1) * 3
		local high = b.roof + rise * (n + 1 - i) / (n + 1)
		k.box(
			"Bridges",
			"roof step",
			math.min(at, at + way * 3),
			b.roof,
			b.z0,
			math.max(at, at + way * 3),
			high,
			b.z1,
			BAND
		)
	end
end

-- The storeys to fight on: floors, two stairs from every floor to the next, walls with windows and balconies.
local function inside(k: Kit.Kit, t: Layout.Tower, glow: Rgb, light: Rgb)
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local holes: { { Rect } } = {}
	for level = 2, #LEVELS do
		holes[level] = {}
		if t.notch then
			local n = t.notch
			table.insert(holes[level], { n[1] - WALL, n[2] - WALL, n[3] + WALL, n[4] + WALL })
		end
	end
	-- Two stairs, one to the north and one to the south of the middle; each flight turns back.
	for flight = 1, #LEVELS - 2 do
		local y0, y1 = LEVELS[flight], LEVELS[flight + 1]
		for _, side in { -1, 1 } do
			local z = cz + side * (if flight % 2 == 1 then 24 else 12)
			local way = (if flight % 2 == 1 then 1 else -1) * -side
			local low = cx - way * 14
			k.stair("tower stair", { low, z }, { way, 0 }, y0, y1 - y0, 28, 12, INNER, PIER)
			table.insert(holes[flight + 1], { cx - 14, z - 5, cx + 14, z + 5 })
			-- A low wall along the open well: cover, and nobody walks off by chance.
			local edge = z + side * 5
			k.box("Inside", "well wall", cx - 14, y1, edge - 0.5, cx + 14, y1 + 3.4, edge + 0.5, INBODY)
		end
	end
	for level = 2, #LEVELS do
		local y = LEVELS[level]
		local thick = if level == 3 or level == 5 then 2 else 1
		local inset = if level == 5 then 0.1 else WALL
		local whole = { x0 + inset, z0 + inset, x1 - inset, z1 - inset }
		for _, r in rest(whole, holes[level]) do
			k.box("Inside", "floor", r[1], y - thick, r[2], r[3], y, r[4], FLOOR)
		end
	end
	for level = 1, #LEVELS - 1 do
		local y, top = LEVELS[level], LEVELS[level + 1]
		-- Columns and one short wall that changes side from floor to floor: the view bends.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = cx + sx * 22, cz + sz * 18
				k.box("Inside", "column", x - 2, y, z - 2, x + 2, top - 2, z + 2, INBODY)
				k.box(
					"Inside",
					"column light",
					x - 2.15,
					y + 8,
					z - 2.15,
					x + 2.15,
					y + 8.5,
					z + 2.15,
					glow,
					Common.LINE
				)
			end
		end
		do
			-- The core of every floor: a room with a door in every side, never two in one line.
			local function piece(x0_, z0_, x1_, z1_)
				k.box("Inside", "core wall", x0_, y, z0_, x1_, top - 1.2, z1_, INNER)
				k.box(
					"Inside",
					"core light",
					x0_ - 0.15,
					y + 9,
					z0_ - 0.15,
					x1_ + 0.15,
					y + 9.4,
					z1_ + 0.15,
					glow,
					Common.LINE
				)
			end
			for _, e in { -1, 1 } do
				local x = cx + e * 29.13
				piece(x - 1, cz - 31, x + 1, cz + e * 14 - 6)
				piece(x - 1, cz + e * 14 + 6, x + 1, cz + 31)
				local z = cz + e * 32
				piece(cx - 30.13, z - 1, cx - e * 12 - 6, z + 1)
				piece(cx - e * 12 + 6, z - 1, cx + 30.13, z + 1)
			end
		end
		if level == 1 then
			k.box("Inside", "lobby spine", cx - 15, y, cz - 2.5, cx + 15, top - 1.2, cz + 2.5, INBODY)
		end
		for _, sz in { -1, 1 } do
			k.box(
				"Inside",
				"ceiling light",
				cx - 20,
				top - 2.4,
				cz + sz * 33 - 0.6,
				cx + 20,
				top - 2.05,
				cz + sz * 33 + 0.6,
				LIT,
				Common.LINE
			)
		end
	end
	-- Two lamps on the lobby floor, one on each side of the spine, and one higher up.
	for _, at in { { 1, -18 }, { 1, 18 }, { 3, 0 } } do
		local y = LEVELS[at[1]]
		local z = cz + at[2]
		local lamp =
			k.box("Inside", "lamp", cx - 1.5, y + 11, z - 1.5, cx + 1.5, y + 11.5, z + 1.5, LIT, Common.LINE)
		k.light(lamp, light, 44, 1.1)
	end
end

-- The outer walls of the upper storeys, on the footprint.
local function walls(k: Kit.Kit, t: Layout.Tower, glow: Rgb)
	local V = k.V
	local points = outline(t)
	local b = bridgeOf(t)
	local area = 0
	for i, a in points do
		local q = points[i % #points + 1]
		area += a[1] * q[2] - q[1] * a[2]
	end
	local turn = if area > 0 then 1 else -1
	local normals = {}
	for i, a in points do
		local q = points[i % #points + 1]
		local dx, dz = q[1] - a[1], q[2] - a[2]
		local long = math.sqrt(dx * dx + dz * dz)
		normals[i] = { turn * dz / long, -turn * dx / long }
	end
	for i, a in points do
		local q = points[i % #points + 1]
		local n = normals[i]
		local long = math.abs(q[1] - a[1]) + math.abs(q[2] - a[2])
		local mx, mz = (a[1] + q[1]) / 2, (a[2] + q[2]) / 2
		local frame = k.CF.new(mx, 0, mz) * k.CF.Angles(0, math.atan2(n[1], n[2]), 0)
		local put = Common.put(k, frame)
		local half = long / 2
		local before = normals[(i - 2) % #points + 1]
		k.box(
			"Walls",
			"corner",
			a[1] - (n[1] + before[1]) - 1,
			54,
			a[2] - (n[2] + before[2]) - 1,
			a[1] - (n[1] + before[1]) + 1,
			89.2,
			a[2] - (n[2] + before[2]) + 1,
			PIER,
			{ material = "Metal", far = true }
		)
		if long < 16 then
			put("Walls", "wall", -half + 2, half - 2, 54, 89, -WALL, -0.02, BODY, Common.FAR_METAL)
			continue
		end
		local bays = math.floor(long / 11 + 0.5)
		local wide = (long - 4) / bays
		put("Walls", "slab edge", -half + 2, half - 2, 54, 56, -WALL, 0.3, BAND, Common.FAR_STONE)
		put("Walls", "header", -half + 2, half - 2, 66, 70.02, -WALL, 0.2, BAND, Common.FAR_STONE)
		put("Walls", "header", -half + 2, half - 2, 80, 85.9, -WALL, 0.25, BAND, Common.FAR_STONE)
		put("Walls", "accent", -half + 2, half - 2, 82.6, 83.4, 0.25, 0.45, glow, Common.FAR_LINE)
		for bay = 0, bays do
			local u = -half + 2 + bay * wide
			local u0, u1 = math.max(-half + 2, u - 1.2), math.min(half - 2, u + 1.2)
			for _, y in { { 56, 66 }, { 70.02, 80 } } do
				put("Walls", "pier", u0, u1, y[1], y[2], -WALL, 0, BODY, Common.FAR_METAL)
			end
		end
		for bay = 0, bays - 1 do
			local u0, u1 = -half + 2 + bay * wide + 1.2, -half + 2 + (bay + 1) * wide - 1.2
			local mid = frame:PointToWorldSpace(V.new((u0 + u1) / 2, 0, 0))
			local atBridge = math.abs(mid.X - b.x) < 1 and mid.Z > b.z0 - 3 and mid.Z < b.z1 + 3
			for level, y in { 56, 70 } do
				local kind = (bay + level + i) % 4
				local open = atBridge and level == 1
				if kind == 1 and not open then
					put(
						"Balconies",
						"balcony",
						u0 - 0.6,
						u1 + 0.6,
						y - 1,
						y - 0.03,
						0.3,
						4.5,
						PIER,
						{ material = "Metal" }
					)
					put(
						"Balconies",
						"balcony rail",
						u0 - 0.6,
						u1 + 0.6,
						y + 3,
						y + 3.5,
						4.1,
						4.5,
						BAND,
						{ material = "Metal" }
					)
					put("Balconies", "balcony light", u0, u1, y - 0.8, y - 0.4, 4.5, 4.7, glow, Common.LINE)
				elseif kind == 3 and not open then
					put("Walls", "sill", u0, u1, y, y + 3.4, -WALL + 0.3, -0.2, INNER, { material = "Metal" })
				elseif not open then
					-- A closed bay: calm wall between the openings, a thin slot of light in it.
					put("Walls", "closed bay", u0, u1, y, y + 10, -WALL + 0.3, -0.5, BODY, Common.FAR_METAL)
					put("Walls", "bay slot", u0 + 2, u1 - 2, y + 7, y + 7.6, -0.5, -0.3, glow, Common.LINE)
				end
			end
		end
		-- Air plant on the roof terrace: it breaks the view along the ledge.
		for n_ = -1, 1 do
			local u = n_ * long / 4 + 9
			put("Walls", "air plant", u - 3, u + 3, 86, 93.5, -11, -4, BODY, Common.FAR_METAL)
			put("Walls", "plant slot", u - 2, u + 2, 90, 90.6, -4, -3.8, glow, Common.LINE)
		end
		-- The parapet of the roof terrace, with a way off in the middle.
		for _, e in { { -half + 2, -4 }, { 4, half - 2 } } do
			put("Walls", "parapet", e[1], e[2], 86.03, 89, -1.2, 0, BAND, Common.FAR_STONE)
		end
	end
end

-- One stretch of the shaft: a dark core, pale floor bands, steel piers, tall glass with some windows lit.
function Family.shaft(k: Kit.Kit, rect: Rect, from: number, y1: number, glow: Rgb, seed: number)
	-- Starts a little below the terrace, so that nothing shares its floor plane.
	local y0 = from - 0.23
	local x0, z0, x1, z1 = rect[1], rect[2], rect[3], rect[4]
	k.box("Shaft", "core", x0 + 1.4, y0 + 0.04, z0 + 1.4, x1 - 1.4, y1, z1 - 1.4, BODY, Common.FAR_METAL)
	for _, at in { { x0, z0 }, { x1 - 2.4, z0 }, { x0, z1 - 2.4 }, { x1 - 2.4, z1 - 2.4 } } do
		k.box("Shaft", "corner", at[1], y0, at[2], at[1] + 2.4, y1 + 1, at[2] + 2.4, PIER, Common.FAR_METAL)
		k.box(
			"Shaft",
			"corner light",
			at[1] + (if at[1] == x0 then -0.3 else 2.0),
			y0 + 0.07,
			at[2] + (if at[2] == z0 then -0.3 else 2.0),
			at[1] + (if at[1] == x0 then 0.4 else 2.7),
			y1 - 1,
			at[2] + (if at[2] == z0 then 0.4 else 2.7),
			glow,
			Common.FAR_LINE
		)
	end
	for face, side in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, rect, side)
		local put = Common.put(k, frame)
		local u0, u1 = -half + 2.4, half - 2.4
		local bays = math.max(2, math.floor((u1 - u0) / 11 + 0.5))
		local wide = (u1 - u0) / bays
		for y = y0 + 12, y1 - 4, 14 do
			put("Shaft", "floor band", u0, u1, y, y + 2, -1.4, -0.4, BAND, Common.FAR_STONE)
		end
		put("Shaft", "cap", u0, u1, y1 - 2.5, y1 + 0.4, -1.4, 0.1, BAND, Common.FAR_STONE)
		for bay = 0, bays do
			if bay > 0 and bay < bays then
				local u = u0 + bay * wide
				put("Shaft", "pier", u - 0.9, u + 0.9, y0, y1 - 2.5, -1.4, 0, PIER, Common.FAR_METAL)
			end
		end
		for bay = 0, bays - 1 do
			local a, z = u0 + bay * wide + 1.8, u0 + (bay + 1) * wide - 1.8
			put("Shaft", "glass", a, z, y0 + 1, y1 - 3, -1.4, -1.15, GLASS, {
				material = "Glass",
				solid = false,
				shine = 0.15,
			})
			for floor = 0, math.floor((y1 - y0 - 14) / 14) do
				local y = y0 + 2 + floor * 14
				local roll = Common.dice(seed + face, bay, floor)
				if roll < 0.2 then
					put(
						"Windows",
						"window",
						a + 0.5,
						z - 0.5,
						y + 1,
						y + 7,
						-1.15,
						-0.95,
						if roll < 0.07 then glow else LIT,
						Common.LINE
					)
				end
			end
		end
	end
end

-- The roof terrace's signs, the name low on all four sides where the street sees it.
local function streetNames(k: Kit.Kit, t: Layout.Tower, glow: Rgb)
	for _, side in { "+x", "-x", "+z", "-z" } do
		local frame = Common.face(k, t.box, side)
		Family.name(k, frame, t.name, 93, 46, -1.4, glow, false)
		local put = Common.put(k, frame)
		for _, u in { -18, 18 } do
			put("Marks", "sign leg", u - 0.5, u + 0.5, 86.04, 89.5, -1.3, -0.3, PIER, Common.METAL)
		end
	end
end

-- Everything that all towers share.
function Family.build(k: Kit.Kit, t: Layout.Tower, glow: Rgb, light: Rgb)
	Common.footLight(k, t, glow)
	inside(k, t, glow, light)
	walls(k, t, glow)
	bridge(k, t, glow)
	streetNames(k, t, glow)
end

-- The footprint of the shaft.
function Family.shaftRect(t: Layout.Tower): Rect
	local i = Family.INSET
	return { t.box[1] + i, t.box[2] + i, t.box[3] - i, t.box[4] - i }
end

return Family
