--!strict
-- The inside of the four point halls, made of the headquarters kit's pieces (tools/city/parts/Headquarters.luau):
-- its lamps, its great centrepieces and its styles, with one company colour for each point.
local r = require("@lune/roblox")

local Headquarters = require("../../city/parts/Headquarters")
local Look = require("../look")

local CF = r.CFrame

type Rgb = { number }

local SignUnit = require("../../city/parts/SignUnit")

local Lobby = {}

-- Each point is its own company's house: its own dark wall and floor, its own tube colour, its own mark. The walls
-- are dark enough for the pools of white light to matter and pale enough to see an enemy against.
export type Hall = { style: Headquarters.Style, company: string, deck: Rgb, rail: Rgb }

local function hall(
	company: string,
	wall: Rgb,
	floor: Rgb,
	inlay: Rgb,
	stone: Rgb,
	ceiling: Rgb,
	deck: Rgb,
	rail: Rgb,
	material: string?
): Hall
	local s = table.clone(Headquarters.styles.ORVANE)
	s.accent = Look.companies[company].tube
	s.wall, s.upper, s.floor, s.inlay, s.stone, s.ceiling = wall, wall, floor, inlay, stone, ceiling
	s.wallMaterial = material or "SmoothPlastic"
	s.metal = { 150, 156, 168 }
	s.light = { 228, 234, 246 }
	s.bright = 1
	return { style = s, company = company, deck = deck, rail = rail }
end

local HALLS: { [string]: Hall } = {
	-- A: warm wood. C: deep blue. D: dark green stone. E: dark red.
	A = hall(
		"TESSUM",
		{ 112, 78, 54 },
		{ 92, 76, 66 },
		{ 160, 100, 40 },
		{ 138, 110, 88 },
		{ 58, 44, 36 },
		{ 98, 70, 52 },
		{ 78, 56, 42 },
		"Wood"
	),
	C = hall(
		"ORVANE",
		{ 46, 68, 112 },
		{ 66, 80, 108 },
		{ 36, 112, 152 },
		{ 90, 112, 154 },
		{ 30, 40, 64 },
		{ 64, 82, 118 },
		{ 46, 60, 92 }
	),
	D = hall(
		"ESTUA",
		{ 46, 78, 62 },
		{ 70, 86, 76 },
		{ 126, 144, 46 },
		{ 96, 124, 104 },
		{ 32, 46, 40 },
		{ 68, 92, 78 },
		{ 48, 68, 58 }
	),
	-- E's floor, stone and galleries are near black: any paler red reads as salmon, too close to the pads' pink.
	E = hall(
		"CALDUS",
		{ 108, 46, 48 },
		{ 46, 32, 34 },
		{ 104, 30, 30 },
		{ 54, 46, 48 },
		{ 30, 20, 22 },
		{ 48, 30, 32 },
		{ 36, 24, 26 }
	),
}

-- What stands in the middle, told apart from any door.
local CENTRE: { [string]: string } = { A = "blade", C = "ring", D = "stack", E = "cube" }

function Lobby.hall(name: string): Hall
	return HALLS[name]
end

-- The company's mark in tubes on a great dark board, its middle at (0, y) of `face`, the board's back at z = 0 and
-- its front towards -z.
local function drawSign(k: any, face: any, group: string, name: string, y: number)
	local h = HALLS[name]
	local t = Headquarters.tools(k, face, h.style)
	t.box("Sign", "sign board", -11, 11, y - 4.2, y + 4.2, -0.6, 0.4, { 16, 18, 24 }, "weak", t.opt.stone)
	Headquarters.tubes(t, Look.companies[h.company].mark, 0, y, -0.6, 1.3, h.style.accent, "Sign")
	for _, x in { -8, 8 } do
		t.box("Sign", "tube", x - 0.1, x + 0.1, y - 3, y + 3, -0.82, -0.6, h.style.accent, nil, t.opt.neon)
	end
end

function Lobby.sign(k: any, face: any, group: string, name: string, y: number)
	SignUnit.draw(k, "mark", function()
		drawSign(k, face, group, name, y)
	end)
end

-- `frame`: on the floor, in the middle of the point, -z the side that faces the plaza.
function Lobby.centre(k: any, frame: any, name: string)
	local s = HALLS[name].style
	local t = Headquarters.tools(k, frame, s)
	local kind = CENTRE[name]
	if kind ~= "cube" then
		Headquarters.centrepiece(k, t, s, kind, 0)
		return
	end
	-- One great cube standing on a corner of its own square, on a low plinth, a line of light round its middle.
	t.box("Centre", "plinth", -10, 10, 0, 2, -10, 10, s.stone, "reinforced", t.opt.stone)
	-- Matte and dark: bright metal blew out to a white slab under the lamps.
	local turn = CF.Angles(0, math.rad(45), 0)
	for _, piece in { { 2, 9 }, { 11.4, 8.6 } } do
		t.part(
			"Centre",
			"block",
			{ 12, piece[2], 12 },
			CF.new(0, piece[1] + piece[2] / 2, 0) * turn,
			{ 66, 58, 62 },
			"reinforced",
			t.opt.stone
		)
	end
	t.part("Centre", "joint light", { 10.6, 0.4, 10.6 }, CF.new(0, 11.2, 0) * turn, s.accent, nil, t.opt.neon)
end

-- A ceiling lamp of the kit. `drop` hangs it on a rod.
function Lobby.lamp(
	k: any,
	frame: any,
	name: string,
	x: number,
	y: number,
	z: number,
	size: number,
	range: number,
	bright: number,
	drop: number?
)
	local s = HALLS[name].style
	Headquarters.tools(k, frame, s).lamp(x, y, z, size, range, bright, false, drop)
end

-- A thin line of the company's colour round a column, in a dark groove, with a pale core.
function Lobby.band(put: any, x: number, z: number, half: number, y: number, accent: Rgb)
	local neon = { material = "Neon", solid = false, shadow = false }
	local function wrap(name: string, out: number, high: number, rgb: Rgb, options: any)
		local r = half + out
		put(name, x - r, y - high / 2, z - r, x + r, y + high / 2, z + r, rgb, options)
	end
	wrap("groove", 0.05, 0.7, { 24, 26, 34 }, { material = "SmoothPlastic", solid = false })
	wrap("light", 0.09, 0.18, accent, neon)
	wrap("light core", 0.11, 0.06, { 236, 244, 255 }, neon)
end

-- A reception desk, `wide` by `deep`: cover by architecture.
function Lobby.desk(put: any, x: number, z: number, wide: number, deep: number, s: Headquarters.Style)
	local hw, hd = wide / 2, deep / 2
	put("desk", x - hw, 28, z - hd, x + hw, 31.6, z + hd, s.stone, { material = "SmoothPlastic" }, "normal")
	put(
		"desk top",
		x - hw - 0.2,
		31.6,
		z - hd - 0.2,
		x + hw + 0.2,
		32,
		z + hd + 0.2,
		s.wood,
		{ material = "Wood" },
		"normal"
	)
end

return Lobby
