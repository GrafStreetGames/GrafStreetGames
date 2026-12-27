--!strict
-- SKETCH ONLY. The switchable block layouts. `now` is the present city. `trial` only tests the tools: it is not a
-- proposal. A new layout is one more entry here.
local Draw = require("./draw")

export type Mark = { name: string, at: { number }, radius: number }
export type Layout = {
	title: string,
	-- Units or groups of the present model that go, by name. "*" drops everything beyond `keep` studs above y 26.
	drop: { string },
	keep: number?,
	half: { number }, -- half the playable width (x) and length (z)
	bases: { { number } }, -- x, y, z of the two bases
	marks: { Mark }, -- the control points: x, y, z on their floor
	masses: { Draw.Mass }, -- as given
	turned: { Draw.Mass }?, -- given for the north half, also built turned by 180 degrees
	halls: { Draw.Hall }?, -- as given
	turnedHalls: { Draw.Hall }?,
	raise: { min: number, max: number }?, -- tops added on the present blocks
	decks: { { number } }?, -- x0, z0, x1, z1, y
	dummies: { { number } }?, -- x, y, z, team
	portals: { { any } }?, -- x, y, z, face
	far: boolean?, -- a closed far skyline in place of the present one
}

local Dummies = {
	{ -8, 28, -92, 1 },
	{ 34, 28, -92, 2 },
	{ 60, 40, -106, 1 },
	{ 92, 28, -30, 2 },
	{ 8, 28, -176, 1 },
	{ -4, 28, -200, 2 },
}

local NOW: Layout = {
	title = "NOW",
	drop = {},
	half = { 438, 478 },
	bases = { { 0, 28, -450 }, { 0, 28, 450 } },
	marks = {
		{ name = "A", at = { -384, 28, 0 }, radius = 28 },
		{ name = "B", at = { 0, -24, 0 }, radius = 48 },
		{ name = "C", at = { 384, 28, 0 }, radius = 28 },
	},
	masses = {},
	-- Players for scale on the plaza and in the street: the same in every layout.
	dummies = Dummies,
}

local function with(more: { { number } }): { { number } }
	local all = table.clone(Dummies)
	table.move(more, 1, #more, #all + 1, all)
	return all
end

local TRIAL: Layout = {
	title = "TRIAL",
	drop = { "Towers", "Beyond", "Far" },
	half = NOW.half,
	bases = NOW.bases,
	marks = {
		NOW.marks[1],
		NOW.marks[2],
		NOW.marks[3],
		{ name = "D", at = { 0, 84, -186 }, radius = 18 },
		{ name = "E", at = { 0, 84, 186 }, radius = 18 },
	},
	-- The wall round the plaza. West is lower, so that the sun reaches the east side and the slot at z = 0.
	masses = {
		{ rect = { -236, -236, -124, -124 }, y0 = 89, y1 = 350, style = "slab", tone = "coal" },
		{ rect = { -126, -250, -70, -146 }, y0 = 62, y1 = 250, style = "step", tone = "teal", legs = true },
		{ rect = { 70, -250, 114, -146 }, y0 = 62, y1 = 320, style = "band", tone = "sand", legs = true },
		{ rect = { 114, -236, 236, -114 }, y0 = 89, y1 = 420, style = "frame", tone = "slate" },
		{ rect = { 146, -114, 262, -44 }, y0 = 62, y1 = 300, style = "band", tone = "rust", legs = true },
		{ rect = { 146, 44, 262, 122 }, y0 = 62, y1 = 380, style = "step", tone = "sand", legs = true },
		{ rect = { 122, 122, 236, 236 }, y0 = 89, y1 = 300, style = "slab", tone = "coal" },
		{ rect = { 70, 146, 124, 250 }, y0 = 62, y1 = 240, style = "frame", tone = "teal", legs = true },
		{ rect = { -114, 146, -70, 250 }, y0 = 62, y1 = 280, style = "slab", tone = "slate", legs = true },
		{ rect = { -236, 114, -114, 236 }, y0 = 89, y1 = 200, style = "band", tone = "pale" },
		{ rect = { -262, -124, -146, -44 }, y0 = 62, y1 = 170, style = "frame", tone = "slate", legs = true },
		{ rect = { -262, 44, -146, 114 }, y0 = 62, y1 = 190, style = "slab", tone = "coal", legs = true },
	},
	turnedHalls = {
		-- The span over the approach to the plaza, and the storeys under the two north towers.
		{
			rect = { -66, -232, 66, -140 },
			floors = { 84, 100 },
			top = 126,
			atrium = { -36, -204, 36, -168 },
			bridges = { 100 },
			tone = "slate",
		},
		{
			rect = { -228, -228, -132, -132 },
			floors = { 28, 42, 56, 70 },
			top = 86,
			atrium = { -198, -194, -162, -166 },
			tone = "slate",
		},
		{
			rect = { 118, -230, 230, -118 },
			floors = { 28, 42, 56, 70 },
			top = 86,
			atrium = { 150, -198, 198, -150 },
			tone = "slate",
		},
	},
	raise = { min = 90, max = 230 },
	decks = { { -150, -60, 150, -48, 150 }, { -10, 140, 2, 250, 170 } },
	portals = {
		{ -52, 84, -229, "+z" },
		{ 52, 84, -143, "-z" },
		{ -52, 84, 143, "+z" },
		{ 52, 84, 229, "-z" },
	},
	dummies = with({
		{ 6, 84, -178, 1 },
		{ 12, 84, -192, 1 },
		{ -20, 84, -182, 2 },
		{ -30, 84, -212, 2 },
		{ 2, 100, -190, 1 },
		{ -44, 100, -176, 2 },
		{ 40, 84, -210, 1 },
		{ -8, 84, -160, 2 },
	}),
	far = true,
}

return { now = NOW, trial = TRIAL } :: { [string]: Layout }
