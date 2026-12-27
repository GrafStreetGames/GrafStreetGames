--!strict
-- Slim towers of the same family on the roofs behind the four: nobody plays in them, they close the skyline. They
-- carry the same facade as the four: corner posts, piers, recessed glass, floor bands, a louvred plant floor, windows
-- lit in runs, roof machinery and a mark of their own.
local Common = require("./common")
local Kit = require("../../kit")

type Rgb = { number }
type Tone = { glass: Rgb, post: Rgb, band: Rgb }

local PALE: Tone = { glass = { 70, 104, 132 }, post = { 126, 136, 152 }, band = { 204, 200, 192 } }
local CHARCOAL: Tone = { glass = { 62, 74, 96 }, post = { 84, 92, 110 }, band = { 160, 162, 170 } }
local BOARD, PLANT = { 20, 22, 30 }, { 96, 102, 116 }
local LIT = { { 224, 174, 104 }, { 184, 140, 92 }, { 146, 122, 98 } }

-- One mark per building: simple voxel patterns of our own.
local MARKS = {
	{ "##..#", "##.##", "..##.", ".##..", "##..." },
	{ "..#..", ".###.", "##.##", ".....", "#####" },
	{ "#####", "....#", "###.#", "#...#", "#.###" },
	{ "#...#", ".#.#.", "..#..", "##.##", "##.##" },
	{ "###..", "#....", "#.###", "....#", "..###" },
	{ ".###.", ".....", "#####", ".....", ".###." },
	{ "#.#.#", "#.#.#", "#.#..", "#....", "#...." },
	{ "..##.", "..##.", "##...", "##.##", "...##" },
}

-- Given for the north half: middle, size, the roof it stands on and how high it goes. All within 440 studs of the
-- middle of the map: further out lies the sky traffic.
type Spot = { x: number, z: number, w: number, d: number, base: number, top: number, dark: boolean? }
local SPOTS: { [string]: { Spot } } = {
	ORVANE = {
		{ x = -298, z = -170, w = 48, d = 52, base = 54, top = 250, dark = true },
		{ x = -156, z = -312, w = 54, d = 52, base = 102, top = 284 },
	},
	TESSUM = {
		{ x = 298, z = -245, w = 46, d = 44, base = 96, top = 250 },
		{ x = 298, z = -150, w = 46, d = 52, base = 62, top = 206 },
	},
}
local TURNED = { KALLUM = "ORVANE", BRISK = "TESSUM" }
local SIDES = { "+x", "-x", "+z", "-z" }

local function one(k: Kit.Kit, s: Spot, tone: Tone, glow: Rgb, seed: number, mark: { string })
	local function box(name, hx, hz, y0, y1, rgb, options)
		k.box("Neighbours", name, s.x - hx, y0, s.z - hz, s.x + hx, y1, s.z + hz, rgb, options)
	end
	local hx, hz = s.w / 2, s.d / 2
	box("plinth", hx + 2, hz + 2, s.base, s.base + 9, tone.post, Common.FAR_METAL)
	local rise = s.top - s.base - 9
	local stages = { { 0.55, 0, 0 }, { 0.82, 6, 0 }, { 1, 9, 7 } }
	local from = s.base + 9
	for index, stage in stages do
		local to = s.base + 9 + rise * stage[1]
		local x, z = hx - stage[2], hz - stage[3]
		local rect = { s.x - x, s.z - z, s.x + x, s.z + z }
		box("core", x - 1.2, z - 1.2, from, to - 0.22, tone.glass, { material = "Glass", far = true })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local ax, az = s.x + sx * x, s.z + sz * z
				k.box(
					"Neighbours",
					"post",
					math.min(ax, ax - sx * 2.4),
					from,
					math.min(az, az - sz * 2.4),
					math.max(ax, ax - sx * 2.4),
					to + 1,
					math.max(az, az - sz * 2.4),
					tone.post,
					Common.FAR_METAL
				)
			end
		end
		-- One slab per floor is the band of all four sides.
		for y = from + 12, to - 13, 14 do
			box("floor band", x - 0.45, z - 0.45, y, y + 2, tone.band, Common.STONE)
		end
		box("plant floor", x - 0.9, z - 0.9, to - 8.5, to - 2.5, BOARD, Common.FAR_METAL)
		for i = 0, 1 do
			local y = to - 7.4 + i * 2.8
			box("louvre", x + 0.2, z + 0.2, y, y + 0.7, tone.post, Common.METAL)
		end
		box("cap", x + 0.1, z + 0.1, to - 2.5, to + 0.4, tone.band, Common.FAR_STONE)
		for face, side in SIDES do
			local frame, half = Common.face(k, rect, side)
			local put = Common.put(k, frame)
			local a, b = -half + 2.4, half - 2.4
			local bays = math.max(1, math.floor((b - a) / 11 + 0.5))
			local wide = (b - a) / bays
			for bay = 1, bays - 1 do
				local u = a + bay * wide
				put("Neighbours", "pier", u - 0.9, u + 0.9, from, to - 2.5, -1.2, 0, tone.post, Common.METAL)
			end
			-- Runs of panes on one floor: small ones, side by side. The sides towards the middle of the map get two.
			local n = frame.LookVector
			local seen = n.X * s.x + n.Z * s.z > 0
			local floors = math.floor((to - 14 - from) / 7)
			for run = 1, if seen then math.min(3, floors) else 1 do
				-- Each run of a face has its own floor.
				local row = (
					math.floor(Common.dice(seed + face, index, 1) * floors)
					+ (run - 1) * math.max(1, floors // 3)
				) % floors
				local bay = math.floor(Common.dice(run, seed, face + index) * bays)
				local y = from + 1.6 + row * 7
				local u = a + bay * wide + 1.3
				local panes = 3 + math.floor(Common.dice(face, run, seed + index) * 2)
				local rgb = LIT[(seed + face + run + index) % 3 + 1]
				-- Never across a pier.
				for p = 0, math.min(panes, math.floor((wide - 1.2) / 2.6)) - 1 do
					local at = u + p * 2.6
					if at + 2.2 < b - 0.5 then
						put("Neighbours", "window", at, at + 2.2, y, y + 4, -1.2, -1.0, rgb, Common.LINE)
					end
				end
			end
		end
		from = to
	end
	-- The roof: a deck with machines, fins, two aerials and a line of light in the colour of its district.
	local x, z = hx - 9, hz - 7
	box("crown", x - 4, z - 4, s.top, s.top + 6, BOARD, Common.FAR_METAL)
	box("crown cap", x - 3.4, z - 3.4, s.top + 6, s.top + 7, tone.band, Common.FAR_STONE)
	box("crown light", x - 3.8, z - 3.8, s.top + 4.6, s.top + 5.2, glow, Common.FAR_LINE)
	local function roof(name, x0, y0, z0, x1, y1, z1, rgb)
		k.box("Neighbours", name, s.x + x0, y0, s.z + z0, s.x + x1, y1, s.z + z1, rgb, Common.FAR_METAL)
	end
	local high = s.top + 7
	roof("machine", -x + 5, high, -z + 5, -1, high + 4, z - 6, PLANT)
	roof("machine", 2, high, -z + 6, x - 5, high + 2.5, -1, tone.post)
	for i = 0, 2 do
		roof("cooler", 2 + i * 2.6, high, 2, 3.4 + i * 2.6, high + 3, z - 5, PLANT)
	end
	roof("aerial", -3.7, high + 4, -0.6, -2.5, high + 26, 0.6, tone.band)
	roof("aerial", 4, high + 2.5, -z + 8, 4.8, high + 14, -z + 8.8, tone.band)
	-- Its mark on the two sides that face the map, above the plant floor's lower edge.
	local top = s.base + 9 + rise * stages[2][1]
	local rect = { s.x - x, s.z - z, s.x + x, s.z + z }
	for _, side in SIDES do
		local frame = Common.face(k, rect, side)
		local n = frame.LookVector
		if n.X * s.x + n.Z * s.z <= 0 then
			Common.emblem(k, frame * k.CF.new(0, 0, 0.5), math.max(top + 9, s.top - 18), 1.8, mark, glow)
		end
	end
end

return function(k: Kit.Kit, name: string, glow: Rgb)
	local turned = (TURNED :: any)[name]
	for index, s in SPOTS[turned or name] do
		local spot = table.clone(s)
		local own = if (turned or name) == "ORVANE" then index else index + 2
		if turned then
			spot.x, spot.z = -s.x, -s.z
			own += 4
		end
		one(k, spot, if s.dark then CHARCOAL else PALE, glow, index * 11 + #name, MARKS[own])
	end
end
