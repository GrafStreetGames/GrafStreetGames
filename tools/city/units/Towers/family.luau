--!strict
-- The one family of the four towers (user's order: they look alike, a logo and a name tell them apart). Each has an
-- open lobby on the promenade, storeys to fight on above it with windows and balconies to leave by, a roof terrace,
-- and a shaft on one facade grid. A tower adds only its accent colour, its mark, its crown and one movement.
local Common = require("./common")
local Interior = require("./interior")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Neighbours = require("./neighbours")
local Palette = require("../../palette")

type Rgb = Palette.Rgb
type Rect = { number } -- x0, z0, x1, z1

local Family = {}

local BODY, PIER, BAND = { 62, 72, 92 }, { 126, 136, 152 }, { 214, 210, 200 }
-- Indoors no sky light arrives: walls and floors are light, so that a player stands out against whatever is behind.
local INBODY, FLOOR, INNER = { 180, 182, 190 }, { 164, 162, 156 }, { 172, 178, 188 }
local WARMWALL, CEILING = { 178, 132, 94 }, { 184, 186, 194 }
-- Skirting, ribs and floor joints: darker than the wall and the floor, so that the rooms have a grain.
local RIB, JOINT = { 116, 126, 146 }, { 120, 120, 124 }
-- The floor of the core room says what the storey is for: lobby, offices, servers, canteen.
local ZONE = {
	{ rgb = { 180, 174, 164 }, material = "Marble" },
	{ rgb = { 116, 136, 166 }, material = "Fabric" },
	{ rgb = { 132, 140, 152 }, material = "DiamondPlate" },
	{ rgb = { 188, 144, 104 }, material = "WoodPlanks" },
}
local GLASS, BOARD = { 70, 112, 138 }, { 18, 20, 26 }
-- Lit windows in three strengths of pale amber, never white.
local AMBER = { { 232, 184, 112 }, { 188, 142, 90 }, { 148, 122, 96 } }
local STEP, FLANK, BACKLIT = { 196, 190, 180 }, { 160, 164, 176 }, { 112, 98, 86 }
local WARMLIGHT, SOFTLIGHT = { 255, 222, 182 }, { 232, 212, 180 }
local SMOOTH = { material = "SmoothPlastic" } :: Kit.Options
local WALLING = { material = "Concrete" } :: Kit.Options
local TRIM = { material = "Metal", solid = false, shadow = false } :: Kit.Options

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
	local rows = {}
	for row = 1, 5 do
		local dots = {}
		for i = 1, #text do
			table.insert(dots, FONT[string.sub(text, i, i)][row])
		end
		table.insert(rows, table.concat(dots, "."))
	end
	Common.blocks(rows, function(a, b, first, last)
		put(
			"Marks",
			"letter",
			-w / 2 + a * cell,
			-w / 2 + b * cell,
			y + h / 2 - last * cell,
			y + h / 2 - first * cell,
			d + 0.8,
			d + 1.4,
			rgb,
			line
		)
	end)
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

-- The storeys to fight on: floors, two stairs from every floor to the next, a core room with a use of its own on
-- every floor, a ceiling grid and lines on the floor that lead to the stairs and the windows.
local function inside(k: Kit.Kit, t: Layout.Tower, glow: Rgb, mark: { string })
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local V, CF = k.V, k.CF
	local holes: { { Rect } } = {}
	local cut: { Rect } = {}
	if t.notch then
		local n = t.notch
		table.insert(cut, { n[1] - WALL, n[2] - WALL, n[3] + WALL, n[4] + WALL })
	end
	for level = 1, #LEVELS do
		holes[level] = table.clone(cut)
	end
	-- A flat piece of a ceiling or floor, given from the middle of the tower, with the notch and the holes left out.
	local function flat(name, rect: Rect, y0, y1, rgb, options, without: { Rect })
		for _, r in rest({ cx + rect[1], cz + rect[2], cx + rect[3], cz + rect[4] }, without) do
			k.box("Inside", name, r[1], y0, r[2], r[3], y1, r[4], rgb, options)
		end
	end
	-- Two stairs, one to the north and one to the south of the middle; each flight turns back.
	for flight = 1, #LEVELS - 2 do
		local y0, y1 = LEVELS[flight], LEVELS[flight + 1]
		for _, side in { -1, 1 } do
			local z = cz + side * (if flight % 2 == 1 then 24 else 12)
			local way = (if flight % 2 == 1 then 1 else -1) * -side
			local low = cx - way * 14
			k.stair("tower stair", { low, z }, { way, 0 }, y0, y1 - y0, 28, 12, STEP, FLANK)
			-- A hair narrower than the stair, so the slab's edge does not share a plane with the stair's side.
			table.insert(holes[flight + 1], { cx - 14, z - 4.95, cx + 14, z + 4.95 })
			-- A low wall along the open well: cover, and nobody walks off by chance.
			local edge = z + side * 5
			k.box(
				"Inside",
				"well wall",
				cx - 14,
				y1,
				edge - 0.5,
				cx + 14,
				y1 + 3.4,
				edge + 0.5,
				INBODY,
				WALLING
			)
			-- Hand rails on posts along both flanks, and a line in the tower's colour that climbs with the stair.
			local a, b = V.new(low, y0, z), V.new(low + way * 28, y1, z)
			local slope = CF.lookAt((a + b) / 2, b)
			local long = (b - a).Magnitude
			for _, e in { -1, 1 } do
				local function along(name, size, offset, rgb, options)
					k.part("Inside", name, size, slope * offset, rgb, options)
				end
				along("hand rail", { 0.5, 0.4, long }, CF.new(e * 5.5, 4.9, 0), BAND, Common.METAL)
				for i = 0, 1 do
					local u = -long / 2 + 1.5 + i * (long - 3)
					along("rail post", { 0.35, 1.5, 0.35 }, CF.new(e * 5.5, 3.96, u), PIER, Common.METAL)
				end
				along("flank line", { 0.12, 0.35, long - 2 }, CF.new(e * 6.06, 2.2, 0), glow, Common.LINE)
			end
			-- The line on the floor to the foot of the stair.
			for _, e in { -1, 1 } do
				local from, to = low - cx - way * 13, low - cx
				flat(
					"guide line",
					{ math.min(from, to), z - cz + e * 4.6 - 0.2, math.max(from, to), z - cz + e * 4.6 + 0.2 },
					y0,
					y0 + 0.22,
					glow,
					Common.LINE,
					holes[flight]
				)
			end
		end
	end
	for _, p in k.unit:GetDescendants() do
		if p.Name == "tower stair" or p.Name == "tower stair side" then
			p.Material = k.r.Enum.Material.Slate
		end
	end
	-- The floor in two parts: a ring of stone slabs along the windows, and the core room in its own surface.
	local room = { cx - 30.13, cz - 33, cx + 30.13, cz + 33 }
	for level = 2, #LEVELS do
		local y = LEVELS[level]
		local thick = if level == 3 or level == 5 then 2 else 1
		local inset = if level == 5 then 0.1 else WALL
		local whole = { x0 + inset, z0 + inset, x1 - inset, z1 - inset }
		local zone = ZONE[level]
		local without = table.clone(holes[level])
		if zone then
			table.insert(without, room)
		end
		for _, r in rest(whole, without) do
			k.box("Inside", "floor", r[1], y - thick, r[2], r[3], y, r[4], FLOOR, WALLING)
		end
		if zone then
			for _, r in rest(room, holes[level]) do
				-- The surface is a thin layer on the slab, so that the ceiling below stays pale.
				local skin = y - 0.1
				k.box("Inside", "floor", r[1], y - thick, r[2], r[3], skin, r[4], CEILING, WALLING)
				k.box(
					"Inside",
					"floor",
					r[1],
					skin,
					r[2],
					r[3],
					y,
					r[4],
					zone.rgb,
					{ material = zone.material }
				)
			end
		end
	end
	-- The lobby lies on the promenade: its stone is laid on top of it.
	for _, r in rest(room, holes[1]) do
		local y = LEVELS[1]
		k.box("Inside", "floor zone", r[1], y, r[2], r[3], y + 0.15, r[4], ZONE[1].rgb, {
			material = ZONE[1].material,
			solid = false,
		})
	end
	for level = 1, #LEVELS - 1 do
		local y, top = LEVELS[level], LEVELS[level + 1]
		local ceiling = top - (if level + 1 == 3 or level + 1 == 5 then 2 else 1)
		-- Columns and one short wall that changes side from floor to floor: the view bends.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = cx + sx * 22, cz + sz * 18
				k.box("Inside", "column", x - 1.7, y, z - 1.7, x + 1.7, ceiling + 0.3, z + 1.7, INBODY, {
					material = "Marble",
				})
				k.box(
					"Inside",
					"column base",
					x - 2.3,
					y - 0.08,
					z - 2.3,
					x + 2.3,
					y + 1.4,
					z + 2.3,
					RIB,
					TRIM
				)
				local high = ceiling - 1.6
				k.box(
					"Inside",
					"column cap",
					x - 2.3,
					high,
					z - 2.3,
					x + 2.3,
					high + 0.6,
					z + 2.3,
					glow,
					Common.LINE
				)
			end
		end
		do
			-- The core of every floor: a room with a door in every side, never two in one line. One wall is warm. A dark
			-- skirting and upright ribs on the corridor side break the walls up.
			local function piece(x0_, z0_, x1_, z1_, rgb, material: string)
				k.box("Inside", "core wall", x0_, y, z0_, x1_, top - 1.2, z1_, rgb, { material = material })
				k.box("Inside", "skirting", x0_ - 0.2, y, z0_ - 0.2, x1_ + 0.2, y + 2.3, z1_ + 0.2, RIB, TRIM)
			end
			local function rib(x: number, z: number, alongX: boolean)
				local hx, hz = if alongX then 0.45 else 0.3, if alongX then 0.3 else 0.45
				k.box("Inside", "rib", x - hx, y + 2.3, z - hz, x + hx, ceiling - 0.6, z + hz, RIB, TRIM)
			end
			for _, e in { -1, 1 } do
				local x = cx + e * 29.13
				piece(x - 1, cz - 31, x + 1, cz + e * 14 - 6, INNER, "Concrete")
				piece(x - 1, cz + e * 14 + 6, x + 1, cz + 31, INNER, "Concrete")
				local out = cx + e * 30.13
				local dz = if e < 0 then 12 else -15
				-- A lit display wall towards the corridor, so that whoever stands there is seen against light.
				k.box(
					"Inside",
					"lit panel",
					out,
					y + 2.6,
					cz + dz - 6,
					out + e * 0.15,
					y + 7.5,
					cz + dz + 6,
					BACKLIT,
					Common.LINE
				)
				k.box(
					"Inside",
					"panel bar",
					out,
					y + 2.5,
					cz + dz - 0.2,
					out + e * 0.3,
					y + 7.7,
					cz + dz + 0.2,
					RIB,
					TRIM
				)
				for _, at in { -26, -10, 6, 22 } do
					if math.abs(at - e * 14) >= 7 and math.abs(at - dz) >= 6.5 then
						rib(out + e * 0.3, cz + at, false)
					end
				end
				for _, at in { dz - 6.4, dz + 6.4 } do
					if math.abs(at - e * 14) > 6.5 then
						rib(out + e * 0.3, cz + at, false)
					end
				end
				local z = cz + e * 32
				if level == 1 then
					-- The lobby stays open to north and south: piers where the walls of the storeys stand.
					for _, at in { -23, 23 } do
						k.box(
							"Inside",
							"lobby pier",
							cx + at - 1.2,
							y - 0.04,
							z - 1.2,
							cx + at + 1.2,
							top - 1.3,
							z + 1.2,
							INBODY,
							{
								material = "Marble",
							}
						)
						k.box(
							"Inside",
							"column base",
							cx + at - 1.6,
							y - 0.08,
							z - 1.6,
							cx + at + 1.6,
							y + 1.4,
							z + 1.6,
							RIB,
							TRIM
						)
					end
					continue
				end
				local rgb, material = INNER, "Concrete"
				if e < 0 then
					rgb, material = WARMWALL, "WoodPlanks"
				end
				piece(cx - 30.13, z - 1, cx - e * 12 - 6, z + 1, rgb, material)
				piece(cx - e * 12 + 6, z - 1, cx + 30.13, z + 1, rgb, material)
				local face, mid = z + e, cx + e * 13
				k.box(
					"Inside",
					"lit panel",
					mid - 9,
					y + 2.6,
					face,
					mid + 9,
					y + 7.5,
					face + e * 0.15,
					BACKLIT,
					Common.LINE
				)
				k.box(
					"Inside",
					"panel bar",
					mid - 0.2,
					y + 2.5,
					face,
					mid + 0.2,
					y + 7.7,
					face + e * 0.3,
					RIB,
					TRIM
				)
				for _, at in { -26, -10, 6, 22 } do
					if math.abs(at + e * 12) >= 7 and math.abs(at - e * 13) >= 9.5 then
						rib(cx + at, face + e * 0.3, true)
					end
				end
				for _, at in { e * 13 - 9.4, e * 13 + 9.4 } do
					rib(cx + at, face + e * 0.3, true)
				end
			end
		end
		if level == 1 then
			k.box(
				"Inside",
				"lobby spine",
				cx - 15,
				y - 0.06,
				cz - 2.5,
				cx + 15,
				top - 1.2,
				cz + 2.5,
				WARMWALL,
				{ material = "WoodPlanks" }
			)
		end
		-- Joints in the floor of the ring, and a border round the core room.
		local function joint(rect: Rect, high: number)
			flat("floor joint", rect, y, y + high, JOINT, Common.SMOOTH, holes[level])
		end
		for _, sx in if level == 1 then {} else { -1, 1 } do
			joint({ sx * 36 - 0.2, -44, sx * 36 + 0.2, 44 }, 0.15)
			for _, at in { -18, 18 } do
				joint(
					{ math.min(sx * 31.7, sx * 44), at - 0.2, math.max(sx * 31.7, sx * 44), at + 0.2 },
					0.16
				)
			end
			joint({ -31.7, sx * 34 - 0.5, 31.7, sx * 34 + 0.5 }, 0.17)
		end
		-- The ceiling: dark beams in two heights, so that they never share a plane, and soft panels of light.
		for _, x in { -38, -17, 17, 38 } do
			flat(
				"ceiling beam",
				{ x - 0.5, -44, x + 0.5, 44 },
				ceiling - 0.7,
				ceiling,
				CEILING,
				Common.SMOOTH,
				cut
			)
		end
		for _, z in { -38, 0, 38 } do
			if z ~= 0 or level > 1 then
				flat(
					"ceiling beam",
					{ -44, z - 0.5, 44, z + 0.5 },
					ceiling - 0.55,
					ceiling,
					CEILING,
					Common.SMOOTH,
					cut
				)
			end
		end
		local function panel(rect: Rect)
			flat("ceiling panel", rect, ceiling - 0.2, ceiling, SOFTLIGHT, Common.LINE, holes[level + 1])
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				panel({ sx * 33 - 2, sz * 17 - 7, sx * 33 + 2, sz * 17 + 7 })
			end
			panel({ -13, sx * 41 - 0.7, 13, sx * 41 + 0.7 })
			-- Over the core room, where the storey is used.
			panel({ sx * 21 - 6, -5, sx * 21 + 6, -3.4 })
		end
	end
	-- Six warm lamps, all the light a tower may have: two under the ceiling of the second, third and fourth floor, over
	-- opposite halves of the core room, so that it is bright and both faces of its walls get light. They cast no shadow,
	-- so each pair also lights the floor beneath and the corridor. The lowest pair reaches less far, so that little
	-- falls into the under layer.
	for index, y in { 53.4, 68.05, 83.4 } do
		for _, side in { -1, 1 } do
			local x, z = cx + side * 21, cz + side * (if index % 2 == 1 then 27 else -27)
			local lamp =
				k.box("Inside", "lamp", x - 2, y, z - 2, x + 2, y + 0.4, z + 2, WARMLIGHT, Common.LINE)
			k.light(lamp, WARMLIGHT, if index == 1 then 52 else 60, if index == 1 then 0.9 else 1.15)
		end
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
			put("Walls", "wall", -half + 2, half - 2, 54, 89, -WALL + 0.8, -0.02, BODY, Common.FAR_METAL)
			put("Walls", "liner", -half + 2, half - 2, 54, 89, -WALL, -WALL + 0.8, INNER, SMOOTH)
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
			local u0, u1 = math.max(-half + 2.05, u - 1.2), math.min(half - 2.05, u + 1.2)
			put("Walls", "pier", u0, u1, 56, 80, -WALL + 0.03, 0, BODY, Common.FAR_METAL)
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
				elseif kind == 3 and not open then
					put("Walls", "sill", u0, u1, y, y + 3.4, -WALL + 0.3, -0.2, INNER, { material = "Metal" })
				elseif not open then
					-- A closed bay: a pale wall inside, tinted glazing with a frame outside.
					put("Walls", "liner", u0, u1, y, y + 10, -WALL + 0.3, -1.1, INNER, WALLING)
					put(
						"Walls",
						"glazing",
						u0,
						u1,
						y,
						y + 10,
						-1.1,
						-0.5,
						GLASS,
						{ material = "Glass", shine = 0.15 }
					)
				end
				if kind == 1 or kind == 3 or open then
					-- An opening that can be used: a lit head in the tower's colour over it.
					put("Balconies", "open head", u0, u1, y + 9.3, y + 9.9, 0, 0.35, glow, Common.SMOOTH)
				end
				if kind == 1 and not open then
					for u = u0, u1 - 0.3, u1 - u0 - 0.3 do
						put(
							"Balconies",
							"rail post",
							u,
							u + 0.3,
							y - 0.03,
							y + 3,
							4.15,
							4.45,
							BAND,
							Common.METAL
						)
					end
				end
			end
		end
		-- Air plant on the roof terrace: it breaks the view along the ledge.
		for _, n_ in { -1, 1 } do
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

export type Face = { corner: { number }?, slot: string? }

local SLOT, SLOTDEEP = 4.5, 7.5 -- half width and depth of the upright slot in one face

-- One stretch of the shaft: a dark core, pale floor bands, steel piers, tall glass with runs of lit windows, a louvred
-- plant floor under its roof, one lit edge and perhaps a deep upright slot.
function Family.shaft(k: Kit.Kit, rect: Rect, from: number, y1: number, glow: Rgb, seed: number, look: Face?)
	-- Starts a little below the terrace, so that nothing shares its floor plane.
	local y0 = from - 0.23
	local foot = if from == Family.ROOF then y0 else from + 1.02
	local x0, z0, x1, z1 = rect[1], rect[2], rect[3], rect[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local slot = look and look.slot
	if slot then
		local frame, half = Common.face(k, rect, slot)
		local deep = 2 * (if slot == "+x" or slot == "-x" then (x1 - x0) / 2 else (z1 - z0) / 2)
		local put = Common.put(k, frame)
		put(
			"Shaft",
			"core",
			-half + 1.4,
			-SLOT,
			y0 + 0.04,
			y1 - 0.22,
			-deep + 1.4,
			-1.4,
			BODY,
			Common.FAR_METAL
		)
		put(
			"Shaft",
			"core",
			SLOT,
			half - 1.4,
			y0 + 0.04,
			y1 - 0.22,
			-deep + 1.4,
			-1.4,
			BODY,
			Common.FAR_METAL
		)
		put(
			"Shaft",
			"core",
			-SLOT,
			SLOT,
			y0 + 0.04,
			y1 - 0.24,
			-deep + 1.4,
			-SLOTDEEP,
			BODY,
			Common.FAR_METAL
		)
		put(
			"Shaft",
			"slot line",
			-0.5,
			0.5,
			y0 + 2,
			y1 - 6,
			-SLOTDEEP,
			-SLOTDEEP + 0.2,
			glow,
			Common.FAR_LINE
		)
		for y = y0 + 26, y1 - 14, 42 do
			put("Shaft", "slot deck", -SLOT, SLOT, y, y + 2, -SLOTDEEP, -0.6, PIER, Common.FAR_METAL)
		end
		for _, u in { -SLOT - 0.8, SLOT } do
			put("Shaft", "slot jamb", u, u + 0.8, y0, y1 - 2.5, -1.4, 0.3, BAND, Common.FAR_STONE)
		end
	else
		k.box(
			"Shaft",
			"core",
			x0 + 1.4,
			y0 + 0.04,
			z0 + 1.4,
			x1 - 1.4,
			y1 - 0.22,
			z1 - 1.4,
			BODY,
			Common.FAR_METAL
		)
	end
	for _, at in { { x0, z0 }, { x1 - 2.4, z0 }, { x0, z1 - 2.4 }, { x1 - 2.4, z1 - 2.4 } } do
		k.box("Shaft", "corner", at[1], foot, at[2], at[1] + 2.4, y1 + 1, at[2] + 2.4, PIER, Common.FAR_METAL)
		local sx, sz = if at[1] == x0 then -1 else 1, if at[2] == z0 then -1 else 1
		local corner = look and look.corner
		if corner and corner[1] == sx and corner[2] == sz then
			k.box(
				"Shaft",
				"corner light",
				at[1] + (if sx < 0 then -0.3 else 2.0),
				foot + 0.3,
				at[2] + (if sz < 0 then -0.3 else 2.0),
				at[1] + (if sx < 0 then 0.4 else 2.7),
				y1 - 1,
				at[2] + (if sz < 0 then 0.4 else 2.7),
				glow,
				Common.FAR_LINE
			)
		end
	end
	for face, side in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, rect, side)
		local put = Common.put(k, frame)
		local u0, u1 = -half + 2.4, half - 2.4
		-- The runs of wall on this face: two of them round the slot.
		local runs = if side == slot then { { u0, -SLOT - 0.8 }, { SLOT + 0.8, u1 } } else { { u0, u1 } }
		for _, run in runs do
			local a, b = run[1], run[2]
			local bays = math.max(1, math.floor((b - a) / 11 + 0.5))
			local wide = (b - a) / bays
			put("Shaft", "glass", a, b, y0 + 1, y1 - 8.5, -1.4, -1.15, GLASS, {
				material = "Glass",
				solid = false,
				shine = 0.15,
			})
			for y = y0 + 12, y1 - 13, 14 do
				put("Shaft", "floor band", a, b, y, y + 2, -1.15, -0.4, BAND, Common.FAR_STONE)
			end
			-- The louvred plant floor.
			put("Shaft", "plant floor", a, b, y1 - 8.5, y1 - 2.5, -1.4, -0.9, BOARD, Common.FAR_METAL)
			for i = 0, 1 do
				local y = y1 - 7.4 + i * 2.8
				put("Shaft", "louvre", a, b, y, y + 0.7, -0.9, 0.35, PIER, Common.METAL)
			end
			put("Shaft", "cap", a, b, y1 - 2.5, y1 + 0.4, -1.4, 0.1, BAND, Common.FAR_STONE)
			for bay = 0, bays - 1 do
				local u = a + bay * wide
				if bay > 0 then
					put("Shaft", "pier", u - 0.9, u + 0.9, y0, y1 - 2.5, -1.15, 0, PIER, Common.FAR_METAL)
				end
				if from == Family.ROOF then
					put(
						"Shaft",
						"mullion",
						u + wide / 2 - 0.2,
						u + wide / 2 + 0.2,
						y0 + 1,
						y1 - 8.5,
						-1.15,
						-0.55,
						BODY,
						Common.METAL
					)
				end
			end
			-- Lit windows come in runs of one to three bays, floor by floor.
			local row = 0
			for y = y0 + 1.6, y1 - 15, 7 do
				row += 1
				local roll = Common.dice(seed + face, row, a)
				if roll < 0.3 then
					local first = math.floor(Common.dice(row, seed, face) * bays)
					local long = math.min(bays - first, 1 + math.floor(Common.dice(face, row, seed) * 3))
					put(
						"Windows",
						"window",
						a + first * wide + 1.2,
						a + (first + long) * wide - 1.2,
						y,
						y + 4,
						-1.15,
						-0.95,
						AMBER[math.floor(roll * 50) % 3 + 1],
						Common.LINE
					)
				end
			end
		end
		-- Pale fins above the roof edge: the top of the stretch reads as built, not as cut off.
		do
			local u = u0 + 1 + (face % 2) * (u1 - u0 - 3)
			put("Shaft", "fin", u, u + 1, y1 + 0.4, y1 + 5, -1.2, -0.2, BAND, Common.FAR_STONE)
		end
	end
	return cx, cz
end

-- The shaft in stretches that step back. A stage is its top and how far its four sides (x0, z0, x1, z1) have come in.
export type Stage = { top: number, inset: { number }, slot: boolean? }
function Family.stack(
	k: Kit.Kit,
	t: Layout.Tower,
	rect: Rect,
	stages: { Stage },
	glow: Rgb,
	seed: number,
	slot: string?
)
	local from = Family.ROOF
	local mx, mz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local corner = { if mx < 0 then 1 else -1, if mz < 0 then 1 else -1 }
	for i, stage in stages do
		Family.shaft(k, Family.inset(rect, stage.inset), from, stage.top, glow, seed + i * 7, {
			corner = corner,
			slot = if stage.slot then slot else nil,
		})
		from = stage.top
	end
end

function Family.inset(rect: Rect, by: { number }): Rect
	return { rect[1] + by[1], rect[2] + by[2], rect[3] - by[3], rect[4] - by[4] }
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
function Family.build(k: Kit.Kit, t: Layout.Tower, glow: Rgb, mark: { string })
	Common.footLight(k, t, glow)
	inside(k, t, glow, mark)
	Neighbours(k, t.name, glow)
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
