--!strict
-- Picture signs of thin tubes in straight runs on a dark box, our own motifs. No words.
local r = require("@lune/roblox")

local Wall = require("./Wall")

local V, CF = r.Vector3, r.CFrame

local SignUnit = require("../../city/parts/SignUnit")

local Picture = {}

local TUBE = 0.22

local COLOURS: { [string]: { number } } = {
	cyan = { 40, 200, 240 },
	amber = { 255, 160, 40 },
	mint = { 80, 232, 164 },
	red = { 255, 84, 62 },
	pale = { 226, 238, 244 },
	lime = { 206, 232, 70 },
}

-- Polylines in a square from -1 to 1, x to the right, y up. A leading 2 takes the second colour.
local MOTIFS = {
	{
		name = "fish",
		main = "amber",
		second = "pale",
		lines = {
			{ 1, -0.9, 0, -0.55, 0.5, 0.25, 0.5, 0.55, 0, 0.25, -0.5, -0.55, -0.5, -0.9, 0 },
			{ 2, 0.55, 0, 1, 0.5, 1, -0.5, 0.55, 0 },
			{ 2, -0.55, 0.12, -0.35, 0.12 },
		},
	},
	{
		name = "key",
		main = "mint",
		second = "pale",
		lines = {
			{ 1, -1, 0.45, -0.3, 0.45, -0.3, -0.45, -1, -0.45, -1, 0.45 },
			{ 1, -0.3, 0, 1, 0 },
			{ 2, 0.55, 0, 0.55, -0.45 },
			{ 2, 0.95, 0, 0.95, -0.35 },
		},
	},
	{
		name = "lamp",
		main = "amber",
		second = "red",
		lines = {
			{ 2, -0.35, 1, 0.35, 1 },
			{ 1, -0.65, 0.6, 0.65, 0.6, 0.65, -0.5, -0.65, -0.5, -0.65, 0.6 },
			{ 1, -0.22, 0.6, -0.22, -0.5 },
			{ 1, 0.22, 0.6, 0.22, -0.5 },
			{ 2, 0, -0.5, 0, -1 },
		},
	},
	{
		name = "bolt",
		main = "lime",
		second = "cyan",
		lines = {
			{ 1, 0.3, 1, -0.45, 0, 0.05, 0, -0.3, -1, 0.5, 0.15, -0.02, 0.15, 0.3, 1 },
			{ 2, -1, 0.5, -0.65, 0.5 },
			{ 2, 0.65, -0.5, 1, -0.5 },
		},
	},
	{
		name = "bell",
		main = "pale",
		second = "amber",
		lines = {
			{
				1,
				-0.85,
				-0.5,
				-0.55,
				-0.2,
				-0.55,
				0.4,
				-0.25,
				0.7,
				0.25,
				0.7,
				0.55,
				0.4,
				0.55,
				-0.2,
				0.85,
				-0.5,
				-0.85,
				-0.5,
			},
			{ 2, 0, 0.7, 0, 0.98 },
			{ 2, -0.2, -0.82, 0.2, -0.82 },
		},
	},
	{
		name = "kite",
		main = "red",
		second = "pale",
		lines = {
			{ 1, 0, 1, 0.65, 0.3, 0, -0.45, -0.65, 0.3, 0, 1 },
			{ 1, 0, 1, 0, -0.45 },
			{ 1, -0.65, 0.3, 0.65, 0.3 },
			{ 2, 0, -0.45, 0.3, -0.65, -0.05, -0.82, 0.25, -1 },
		},
	},
	{
		name = "wave",
		main = "cyan",
		second = "amber",
		lines = {
			{ 2, -0.4, 0.15, -0.4, 0.6, -0.1, 0.9, 0.1, 0.9, 0.4, 0.6, 0.4, 0.15 },
			{ 1, -1, -0.2, -0.6, 0.1, -0.2, -0.2, 0.2, 0.1, 0.6, -0.2, 1, 0.1 },
			{ 1, -0.8, -0.75, -0.4, -0.45, 0, -0.75, 0.4, -0.45, 0.8, -0.75 },
		},
	},
	{
		name = "cup",
		main = "pale",
		second = "cyan",
		lines = {
			{ 1, -0.7, 0.25, -0.5, -0.8, 0.4, -0.8, 0.6, 0.25, -0.7, 0.25 },
			{ 1, 0.55, 0, 0.95, 0, 0.95, -0.4, 0.45, -0.45 },
			{ 2, -0.3, 0.45, -0.3, 0.7, -0.1, 0.9 },
			{ 2, 0.2, 0.45, 0.2, 0.7, 0.4, 0.9 },
		},
	},
	{
		name = "gear",
		main = "cyan",
		second = "pale",
		lines = {
			{
				1,
				-0.3,
				0.65,
				0.3,
				0.65,
				0.65,
				0.3,
				0.65,
				-0.3,
				0.3,
				-0.65,
				-0.3,
				-0.65,
				-0.65,
				-0.3,
				-0.65,
				0.3,
				-0.3,
				0.65,
			},
			{ 1, 0, 0.65, 0, 1 },
			{ 1, 0, -0.65, 0, -1 },
			{ 1, 0.65, 0, 1, 0 },
			{ 1, -0.65, 0, -1, 0 },
			{ 2, -0.2, -0.2, -0.2, 0.2, 0.2, 0.2, 0.2, -0.2, -0.2, -0.2 },
		},
	},
	{
		name = "cat",
		main = "amber",
		second = "mint",
		lines = {
			{
				1,
				-0.8,
				0.95,
				-0.35,
				0.5,
				0.35,
				0.5,
				0.8,
				0.95,
				0.8,
				-0.35,
				0.35,
				-0.8,
				-0.35,
				-0.8,
				-0.8,
				-0.35,
				-0.8,
				0.95,
			},
			{ 2, -0.45, 0.05, -0.2, 0.05 },
			{ 2, 0.2, 0.05, 0.45, 0.05 },
			{ 2, -0.15, -0.35, 0, -0.5, 0.15, -0.35 },
		},
	},
	{
		name = "moth",
		main = "mint",
		second = "lime",
		lines = {
			{ 1, 0, 0.3, -1, 0.85, -0.75, -0.05, 0, -0.1, -0.6, -0.75, 0, -0.45 },
			{ 1, 0, 0.3, 1, 0.85, 0.75, -0.05, 0, -0.1, 0.6, -0.75, 0, -0.45 },
			{ 2, 0, 0.5, 0, -0.6 },
			{ 2, -0.3, 0.9, 0, 0.5, 0.3, 0.9 },
		},
	},
	{
		name = "die",
		main = "red",
		second = "pale",
		lines = {
			{ 1, -0.75, 0.75, 0.75, 0.75, 0.75, -0.75, -0.75, -0.75, -0.75, 0.75 },
			{ 2, -0.45, 0.4, -0.25, 0.4 },
			{ 2, -0.1, 0, 0.1, 0 },
			{ 2, 0.25, -0.4, 0.45, -0.4 },
		},
	},
}

-- Which motifs hang where, so that none shows twice within 150.
local placed: { [any]: { { motif: number, at: any } } } = setmetatable({}, { __mode = "k" }) :: any

local function choose(c: Wall.Ctx, at: any): any
	local list = placed[c.k]
	if not list then
		list = {}
		placed[c.k] = list
	end
	local first = (c.seed * 5 + #list) % #MOTIFS
	local pick = first + 1
	for step = 0, #MOTIFS - 1 do
		local m = (first + step) % #MOTIFS + 1
		local free = true
		for _, p in list do
			if p.motif == m and (p.at - at).Magnitude < 150 then
				free = false
				break
			end
		end
		if free then
			pick = m
			break
		end
	end
	table.insert(list, { motif = pick, at = at })
	return MOTIFS[pick]
end

-- Draws a motif of half size `s` round `centre`; `right` and `up` span the face it lies on, all in the face's frame.
local function draw(c: Wall.Ctx, motif: any, centre: any, right: any, up: any, s: number)
	local normal = right:Cross(up)
	local n = 0
	for _, line in motif.lines do
		local rgb = COLOURS[if line[1] == 1 then motif.main else motif.second]
		for i = 2, #line - 3, 2 do
			n += 1
			-- A hair further out each, so that crossing tubes share no face.
			local out = normal * (TUBE / 2 + (n % 5) * 0.006)
			local a = centre + right * (line[i] * s) + up * (line[i + 1] * s) + out
			local b = centre + right * (line[i + 2] * s) + up * (line[i + 3] * s) + out
			local along = (b - a).Unit
			local at = CF.fromMatrix((a + b) / 2, along, normal:Cross(along))
			Wall.part(c, "tube", V.new((b - a).Magnitude + TUBE, TUBE, TUBE), at, Wall.colours.line, nil, rgb)
		end
	end
end

local function glow(c: Wall.Ctx, part: any, motif: any)
	c.k.light(part, COLOURS[motif.main], 14, 0.8)
end

-- A rim of tube round a face spanned by `right` and `up`, half sizes `w` and `h`.
local function rim(c: Wall.Ctx, centre: any, right: any, up: any, w: number, h: number, rgb: { number })
	local out = right:Cross(up) * (TUBE / 2)
	for _, side in { -1, 1 } do
		for _, edge in { { up * (side * h), right, 2 * w }, { right * (side * w), up, 2 * h } } do
			local offset, along, long = edge[1], edge[2], edge[3] :: number
			local at = CF.fromMatrix(centre + offset + out, along, right:Cross(up):Cross(along))
			Wall.part(c, "tube", V.new(long, TUBE, TUBE), at, Wall.colours.line, nil, rgb)
		end
	end
end

-- A flat sign 10 x 7, 1 deep, its foot at y.
local function drawFlat(c: Wall.Ctx, x: number, y: number, edge: { number }?)
	local motif = choose(c, (c.frame * CF.new(x, y, 0)).Position)
	local board = Wall.box(c, "sign box", x - 5, x + 5, y, y + 7, 0, 1, Wall.colours.board)
	glow(c, board, motif)
	rim(c, V.new(x, y + 3.5, -1), V.new(-1, 0, 0), V.new(0, 1, 0), 4.6, 3.1, edge or COLOURS[motif.second])
	-- The viewer's right is -x.
	draw(c, motif, V.new(x, y + 3.5, -1), V.new(-1, 0, 0), V.new(0, 1, 0), 2.7)
	Wall.take(c, x - 5, x + 5, y, y + 7)
end

function Picture.flat(c: Wall.Ctx, x: number, y: number, edge: { number }?)
	SignUnit.draw(c.k, "picture", function()
		drawFlat(c, x, y, edge)
	end)
end

-- A blade: a dark box square to the wall, a picture on both sides.
local function drawBlade(c: Wall.Ctx, x: number, y: number, high: number, out: number, edge: { number }?)
	local motif = choose(c, (c.frame * CF.new(x, y, 0)).Position)
	local colours = Wall.colours
	local board = Wall.box(c, "blade", x - 0.6, x + 0.6, y, y + high, 0.6, out + 0.6, colours.board)
	glow(c, board, motif)
	-- Two brackets hold it off the wall.
	for _, h in { y + 1.5, y + high - 2.1 } do
		Wall.box(c, "blade bracket", x - 0.3, x + 0.3, h, h + 0.6, 0, 0.6, colours.steel)
	end
	local middle = 0.6 + out / 2
	for _, side in { 1, -1 } do
		local centre = V.new(x + side * 0.6, y + high / 2, -middle)
		draw(c, motif, centre, V.new(0, 0, -side), V.new(0, 1, 0), out / 2 - 0.4)
		rim(
			c,
			centre,
			V.new(0, 0, -side),
			V.new(0, 1, 0),
			out / 2 - 0.25,
			high / 2 - 0.3,
			edge or COLOURS[motif.main]
		)
		-- Short bars above and below the picture fill the height.
		for _, v in { -high / 2 + 2, -high / 2 + 3.2, high / 2 - 3.2, high / 2 - 2 } do
			local at = CF.new(x + side * 0.7, y + high / 2 + v, -middle)
			Wall.part(
				c,
				"tube",
				V.new(TUBE, TUBE, out - 1.6),
				at,
				colours.line,
				nil,
				edge or COLOURS[motif.second]
			)
		end
	end
end

function Picture.blade(c: Wall.Ctx, x: number, y: number, high: number, out: number, edge: { number }?)
	SignUnit.draw(c.k, "blade", function()
		drawBlade(c, x, y, high, out, edge)
	end)
end

-- A company's 5 x 5 mark in tubes on a dark box, facing the street, its face `d` out.
local function drawMark(
	c: Wall.Ctx,
	rows: { string },
	rgb: { number },
	x: number,
	y: number,
	size: number,
	d: number
)
	local cell = size / 6
	Wall.box(c, "mark box", x - size / 2, x + size / 2, y, y + size, d - 0.6, d, Wall.colours.board)
	local function on(i: number, j: number): boolean
		return rows[j] ~= nil and rows[j]:sub(i, i) == "#"
	end
	local tube = math.max(TUBE, cell * 0.28)
	local n = 0
	local function join(i0: number, j0: number, i1: number, j1: number)
		n += 1
		local ax, ay = x - (i0 - 3) * cell, y + size / 2 - (j0 - 3) * cell
		local bx, by = x - (i1 - 3) * cell, y + size / 2 - (j1 - 3) * cell
		local a, b = V.new(ax, ay, -d - tube / 2), V.new(bx, by, -d - tube / 2)
		local long = (b - a).Magnitude
		local along = if long > 0.01 then (b - a).Unit else V.new(1, 0, 0)
		local at =
			CF.fromMatrix((a + b) / 2 - V.new(0, 0, (n % 5) * 0.006), along, V.new(0, 0, 1):Cross(along))
		Wall.part(c, "tube", V.new(long + tube, tube, tube), at, Wall.colours.line, nil, rgb)
	end
	for j = 1, 5 do
		for i = 1, 5 do
			if not on(i, j) then
				continue
			end
			local joined = on(i - 1, j) or on(i, j - 1)
			if on(i + 1, j) then
				joined = true
				if not on(i - 1, j) then
					local e = i
					while on(e + 1, j) do
						e += 1
					end
					join(i, j, e, j)
				end
			end
			if on(i, j + 1) then
				joined = true
				if not on(i, j - 1) then
					local e = j
					while on(i, e + 1) do
						e += 1
					end
					join(i, j, i, e)
				end
			end
			if not joined then
				join(i, j, i, j)
			end
		end
	end
end

function Picture.mark(
	c: Wall.Ctx,
	rows: { string },
	rgb: { number },
	x: number,
	y: number,
	size: number,
	d: number
)
	SignUnit.draw(c.k, "mark", function()
		drawMark(c, rows, rgb, x, y, size, d)
	end)
end

return Picture
