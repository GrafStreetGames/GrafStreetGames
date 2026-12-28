--!strict
-- The inside of the four point halls, made of the headquarters kit's pieces (tools/city/parts/Headquarters.luau):
-- its lamps, its great centrepieces and its styles, with one company colour for each point.
local r = require("@lune/roblox")

local Headquarters = require("../../city/parts/Headquarters")

local CF = r.CFrame

type Rgb = { number }

local Lobby = {}

-- The tower kit's cool greys (tools/sweep/look.luau). Only the company's thin tubes and the wood of the desks are
-- warm or coloured; the lamps are white and there are enough of them to see an enemy across the hall.
local function style(accent: Rgb): Headquarters.Style
	local s = table.clone(Headquarters.styles.ORVANE)
	s.accent = accent
	s.wall, s.upper, s.floor = { 98, 106, 118 }, { 98, 106, 118 }, { 108, 114, 124 }
	s.inlay, s.stone, s.ceiling = { 60, 66, 78 }, { 120, 126, 136 }, { 84, 88, 100 }
	s.metal = { 152, 160, 174 }
	s.light = { 224, 234, 255 }
	s.bright = 1
	return s
end

local STYLES: { [string]: Headquarters.Style } = {
	A = style({ 255, 150, 30 }),
	C = style({ 40, 200, 240 }),
	D = style({ 80, 232, 164 }),
	E = style({ 255, 84, 62 }),
}

-- What stands in the middle, told apart from any door.
local CENTRE: { [string]: string } = { A = "blade", C = "ring", D = "stack", E = "cube" }

function Lobby.style(name: string): Headquarters.Style
	return STYLES[name]
end

-- `frame`: on the floor, in the middle of the point, -z the side that faces the plaza.
function Lobby.centre(k: any, frame: any, name: string)
	local s = STYLES[name]
	local t = Headquarters.tools(k, frame, s)
	local kind = CENTRE[name]
	if kind ~= "cube" then
		Headquarters.centrepiece(k, t, s, kind, 0)
		return
	end
	-- One great cube standing on a corner of its own square, on a low plinth, a line of light round its middle.
	t.box("Centre", "plinth", -10, 10, 0, 2, -10, 10, s.stone, "reinforced", t.opt.stone)
	local turn = CF.Angles(0, math.rad(45), 0)
	for _, piece in { { 2, 9 }, { 11.4, 8.6 } } do
		t.part(
			"Centre",
			"block",
			{ 12, piece[2], 12 },
			CF.new(0, piece[1] + piece[2] / 2, 0) * turn,
			s.metal,
			"reinforced",
			t.opt.metal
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
	local s = STYLES[name]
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
