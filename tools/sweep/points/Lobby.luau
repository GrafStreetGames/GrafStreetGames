--!strict
-- The inside of the four point halls, made of the headquarters kit's pieces (tools/city/parts/Headquarters.luau):
-- its lamps, its great centrepieces and its styles, with one company colour for each point.
local r = require("@lune/roblox")

local Headquarters = require("../../city/parts/Headquarters")

local CF = r.CFrame

type Rgb = { number }

local Lobby = {}

-- Pale stone, so that a player in dark clothes reads against it at 60 studs.
local function style(
	accent: Rgb,
	wall: Rgb,
	floor: Rgb,
	inlay: Rgb,
	stone: Rgb,
	ceiling: Rgb
): Headquarters.Style
	local s = table.clone(Headquarters.styles.ORVANE)
	s.accent, s.wall, s.upper, s.floor, s.inlay, s.stone, s.ceiling =
		accent, wall, wall, floor, inlay, stone, ceiling
	s.metal = { 200, 204, 212 }
	s.light = { 255, 232, 204 }
	s.bright = 1
	return s
end

local STYLES: { [string]: Headquarters.Style } = {
	-- A: orange on warm sandstone. C: cyan on cool grey. D: green on pale slate. E: red on rose stone.
	A = style(
		{ 255, 150, 30 },
		{ 158, 142, 122 },
		{ 126, 112, 98 },
		{ 196, 116, 34 },
		{ 150, 134, 120 },
		{ 130, 96, 70 }
	),
	C = style(
		{ 40, 200, 240 },
		{ 138, 150, 166 },
		{ 108, 118, 132 },
		{ 38, 138, 172 },
		{ 126, 138, 158 },
		{ 118, 100, 86 }
	),
	D = style(
		{ 80, 232, 164 },
		{ 142, 156, 148 },
		{ 112, 124, 118 },
		{ 48, 146, 108 },
		{ 128, 146, 138 },
		{ 116, 100, 82 }
	),
	E = style(
		{ 255, 84, 62 },
		{ 162, 142, 138 },
		{ 124, 108, 108 },
		{ 182, 64, 52 },
		{ 150, 126, 124 },
		{ 114, 88, 76 }
	),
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
