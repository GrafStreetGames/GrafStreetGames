--!strict
-- Animated neon signs in voxels for the city kit. One call places one sign: dark board, frame, brackets into the
-- wall, glowing strokes and the colour it throws on the wall. Everything of it goes into one Folder <unit>/LiveSigns
-- /<id>, outside the SLIM cells, so that it is one electrical unit (src/server/Signs/SignPower).
--   local LiveSigns = require("../../parts/LiveSigns")
--   LiveSigns.place(k, "shop", { face = "+x", x = wallX, y = centreY, z = centreZ }, { colour = "amber" })
-- (x, y, z) is the middle of the sign on the outer plane of the wall. All names are invented.
local Palette = require("../../look/palette")

local Names = require("../../../src/shared/Signs/Names")

export type Kind = "shop" | "blade" | "screen" | "arrow" | "tube" | "panel"
export type Face = "+x" | "-x" | "+z" | "-z"
export type Mount = { face: Face, x: number, y: number, z: number }
export type Options = {
	colour: string?, -- a name of tools/look/palette.neon
	name: string?, -- shop and blade: invented, from the letters below
	pattern: string?, -- "steady", "sequence", "chase" or "buzz"
	light: boolean?, -- a real light on the wall: the budget allows few
	-- On a breakable wall: the structure's model and the PieceId of the wall behind the sign. The sign then is a
	-- "facade" piece of that structure: it falls with the wall and comes back with the building.
	structure: any?,
	host: string?,
	-- A panel: its size, and whether the whole plate glows behind dark marks instead of the marks themselves.
	wide: number?,
	high: number?,
	lit: boolean?,
}

local BOARD = { 16, 15, 22 }
local STEEL = { 46, 42, 46 }
local OUT = 2.33 -- the back of a board stands this far from the wall, so that ledges fit behind it
-- Nothing of a sign stands out further than a wall run steps round (Relief.max in tools/city/relief.luau).
local DEEP = 0.5
local TUBE = 0.3 -- how far strokes stand before the board
local SPILL = 4 -- how far the glow on the wall runs past the sign
local PIXELS = 8 -- per stud, on the sheet
local GLOW_CLEAR = 0.65 -- how faint it is

local LETTERS: { [string]: { string } } = {
	A = { ".#.", "#.#", "###", "#.#", "#.#" },
	D = { "##.", "#.#", "#.#", "#.#", "##." },
	E = { "###", "#..", "##.", "#..", "###" },
	I = { "###", ".#.", ".#.", ".#.", "###" },
	K = { "#.#", "#.#", "##.", "#.#", "#.#" },
	L = { "#..", "#..", "#..", "#..", "###" },
	M = { "#.#", "###", "###", "#.#", "#.#" },
	O = { "###", "#.#", "#.#", "#.#", "###" },
	R = { "##.", "#.#", "##.", "#.#", "#.#" },
	T = { "###", ".#.", ".#.", ".#.", ".#." },
	U = { "#.#", "#.#", "#.#", "#.#", "###" },
	V = { "#.#", "#.#", "#.#", "#.#", ".#." },
	X = { "#.#", "#.#", ".#.", "#.#", "#.#" },
	Z = { "###", "..#", ".#.", "#..", "###" },
}

-- Screens show these two in turn. Letters are colours: a amber, c cyan, p pink, l lime.
local PICTURES = {
	{
		"............",
		".....aaaa...",
		"....aaaaaa..",
		"....aaaaaa..",
		".....aaaa...",
		"....cc......",
		"cccccccccccc",
		"..cccc..cccc",
	},
	{
		".l........l.",
		".ll......ll.",
		"..llpppppl..",
		"...ppppppp..",
		"...pp.pp.p..",
		"...ppppppp..",
		"....ppppp...",
		".....ppp....",
	},
}

-- Marks of the hung panels, in a square from -1 to 1: none of them is a letter of any script we know of.
local MARKS = {
	{ { -1, 0.55, 1, 1 }, { -0.2, -1, 0.25, 0.55 }, { -1, -1, -0.2, -0.55 } },
	{ { -1, -1, -0.55, 1 }, { -0.55, 0.55, 1, 1 }, { 0.1, -0.5, 1, -0.05 } },
	{ { -1, 0.6, 1, 1 }, { -1, -0.2, 0.4, 0.2 }, { -0.4, -1, 1, -0.6 } },
	{ { 0.55, -1, 1, 1 }, { -1, 0.1, 0.1, 0.55 }, { -1, -1, -0.55, -0.3 } },
	{ { -1, -0.2, 1, 0.2 }, { -0.7, 0.2, -0.25, 1 }, { 0.25, -1, 0.7, -0.2 } },
	{ { -1, -1, 1, -0.6 }, { -0.2, -0.6, 0.2, 1 }, { 0.5, 0.2, 1, 0.65 } },
}

local LiveSigns = {}

function LiveSigns.place(k: any, kind: Kind, at: Mount, options: Options?): any
	local o: Options = options or {}
	local colourName = o.colour
		or ({
			shop = "amber",
			blade = "cyanHot",
			screen = "white",
			arrow = "orange",
			tube = "pink",
			panel = "amber",
		} :: any)[kind]
	local colour = assert((Palette.neon :: any)[colourName], `no neon colour {colourName}`)
	local pattern = o.pattern
		or ({
			shop = "sequence",
			blade = "chase",
			screen = "steady",
			arrow = "sequence",
			tube = "buzz",
			panel = "steady",
		} :: any)[kind]
	local id = `{kind}:{math.round(at.x * 10)},{math.round(at.y * 10)},{math.round(at.z * 10)}:{at.face}`

	local circuit = k.I.new("Folder")
	circuit.Name = id
	local home = k.unit:FindFirstChild("LiveSigns")
	if o.structure then
		local host = assert(o.structure:FindFirstChild(o.host), `{id}: no wall piece {o.host}`)
		home = k.I.new("Model")
		home.Name = (string.gsub(id, ",", "_")) -- RestsOn lists are split at commas
		home:SetAttribute("PieceId", home.Name)
		home:SetAttribute("Role", "facade")
		home:SetAttribute("Storey", host:GetAttribute("Storey"))
		home:SetAttribute("RestsOn", o.host)
		home.Parent = o.structure
	elseif not home then
		home = k.I.new("Folder")
		home.Name = "LiveSigns"
		home.Parent = k.unit
	end
	circuit.Parent = home
	local parts = 0

	-- u runs right seen from the street, v up, d out of the wall.
	local function world(u: number, v: number, d: number): (number, number, number)
		if at.face == "+z" then
			return at.x + u, at.y + v, at.z + d
		elseif at.face == "-z" then
			return at.x - u, at.y + v, at.z - d
		elseif at.face == "+x" then
			return at.x + d, at.y + v, at.z - u
		end
		return at.x - d, at.y + v, at.z + u
	end
	local flat = at.face == "+z" or at.face == "-z"
	local function box(
		name: string,
		u0: number,
		v0: number,
		d0: number,
		u1: number,
		v1: number,
		d1: number,
		rgb: any,
		material: string,
		clear: number?
	): any
		local x, y, z = world((u0 + u1) / 2, (v0 + v1) / 2, (d0 + d1) / 2)
		local size = if flat then { u1 - u0, v1 - v0, d1 - d0 } else { d1 - d0, v1 - v0, u1 - u0 }
		local p = k.part(
			"LiveSigns",
			name,
			size,
			k.CF.new(x, y, z),
			rgb,
			{ material = material, shadow = false, clear = clear }
		)
		-- Players and portals pass (they respect CanCollide), bullets hit.
		p.CanCollide, p.CanTouch = false, false
		-- The destruction contract: bullets on it are noted, and it is no part of the wall's volume.
		p:SetAttribute("Mat", "sign")
		p:SetAttribute("Detail", true)
		p.Parent = circuit
		parts += 1
		return p
	end
	local function glow(item: any, stroke: number)
		item:SetAttribute(Names.id, id)
		item:SetAttribute(Names.stroke, stroke)
		item:AddTag(Names.glowTag)
	end
	local function tube(
		u0: number,
		v0: number,
		d0: number,
		u1: number,
		v1: number,
		d1: number,
		stroke: number,
		rgb: any?
	): any
		local p = box("tube", u0, v0, d0, u1, v1, d1, rgb or colour, "Neon")
		glow(p, stroke)
		return p
	end
	-- Rows of "#" as voxels, runs merged. `top` is the upper edge.
	local function pixels(
		rows: { string },
		left: number,
		top: number,
		size: number,
		d: number,
		each: (number, number, number, number, string) -> ()
	)
		for row, line in rows do
			local column = 1
			while column <= #line do
				local mark = string.sub(line, column, column)
				local run = 1
				while string.sub(line, column + run, column + run) == mark do
					run += 1
				end
				if mark ~= "." then
					local u = left + (column - 1) * size
					local v = top - row * size
					each(u, v, u + run * size, v + size, mark)
				end
				column += run
			end
		end
	end

	local strokes = 1
	local wide, high = 8, 4
	local front = OUT + DEEP
	-- Board, rim frame and two brackets with wall plates.
	local function board(w: number, h: number)
		wide, high = w, h
		box("board", -w / 2, -h / 2, OUT, w / 2, h / 2, front, BOARD, "SmoothPlastic")
		for _, e in { -1, 1 } do
			local v = e * h / 2
			box(
				"frame",
				-w / 2 - 0.3,
				v - 0.15,
				OUT - 0.1,
				w / 2 + 0.3,
				v + 0.15,
				front + 0.15,
				STEEL,
				"Metal"
			)
			local u = e * w / 2
			box(
				"frame",
				u - 0.15,
				-h / 2 + 0.15,
				OUT - 0.1,
				u + 0.15,
				h / 2 - 0.15,
				front + 0.15,
				STEEL,
				"Metal"
			)
			local arm = e * (w / 2 - 1.2)
			box("bracket", arm - 0.2, -h / 4 - 0.2, 0.15, arm + 0.2, -h / 4 + 0.2, OUT, STEEL, "Metal")
			box("plate", arm - 0.5, -h / 4 - 0.6, -0.1, arm + 0.5, -h / 4 + 0.6, 0.15, STEEL, "Metal")
		end
	end
	-- A thin lit line inside the frame.
	local function rim(w: number, h: number, rgb: any)
		for _, e in { -1, 1 } do
			local v = e * (h / 2 - 0.4)
			tube(-w / 2 + 0.3, v - 0.1, front, w / 2 - 0.3, v + 0.1, front + 0.2, 0, rgb)
		end
	end

	if kind == "panel" then
		-- A hung sign, read from both sides: (x, y, z) is its middle and nothing reaches back to a wall. The marks are
		-- invented and go through the board, so that one part serves both faces.
		local w, h = o.wide or 5, o.high or 3
		wide, high = w, h
		local seed = math.floor(math.abs(at.x * 13 + at.y * 7 + at.z * 3))
		local upright = h > w
		local long, short = if upright then h else w, if upright then w else h
		strokes = math.max(1, math.floor(long / short + 0.3))
		if o.lit then
			tube(-w / 2, -h / 2, -0.25, w / 2, h / 2, 0.25, 0)
		else
			box("board", -w / 2, -h / 2, -0.25, w / 2, h / 2, 0.25, BOARD, "SmoothPlastic")
		end
		for _, e in { -1, 1 } do
			local v, u = e * h / 2, e * w / 2
			box("frame", -w / 2 - 0.25, v - 0.15, -0.33, w / 2 + 0.25, v + 0.15, 0.33, STEEL, "Metal")
			box("frame", u - 0.15, -h / 2 + 0.15, -0.35, u + 0.15, h / 2 - 0.15, 0.35, STEEL, "Metal")
		end
		local cell = long / strokes
		local half = math.min(short, cell) * 0.34
		for i = 1, strokes do
			local mid = -long / 2 + (i - 0.5) * cell
			local cu, cv = if upright then 0 else mid, if upright then -mid else 0
			for n, bar in MARKS[(seed + i * 3) % #MARKS + 1] do
				-- A hair deeper each, so that crossing bars share no face.
				local d = 0.42 + n * 0.025
				local u0, v0 = cu + bar[1] * half, cv + bar[2] * half
				local u1, v1 = cu + bar[3] * half, cv + bar[4] * half
				if o.lit then
					box("mark", u0, v0, -d, u1, v1, d, BOARD, "SmoothPlastic")
				else
					tube(u0, v0, -d, u1, v1, d, i)
				end
			end
		end
	elseif kind == "shop" then
		local word = o.name or "VOLU"
		local size = 0.5
		local long = (#word * 4 - 1) * size
		board(long + 1.6, 4.4)
		strokes = #word
		for letter = 1, #word do
			local rows = assert(LETTERS[string.sub(word, letter, letter)], `no letter in {word}`)
			pixels(
				rows,
				-long / 2 + (letter - 1) * 4 * size,
				2.5 * size,
				size,
				front,
				function(u0, v0, u1, v1)
					tube(u0, v0, front, u1, v1, front + TUBE, letter)
				end
			)
		end
		rim(long + 1.6, 4.4, Palette.neon.ember)
	elseif kind == "blade" then
		-- Stands out from the wall, read from both sides along the street.
		local word = o.name or "KETTA"
		local size = 0.6
		local h = #word * 6 * size + 0.8
		local d0, d1 = 0.4, 2.77
		wide, high = 1.4, h
		box("board", -0.3, -h / 2, d0, 0.3, h / 2, d1, BOARD, "SmoothPlastic")
		for _, v in { -h / 2, h / 2 } do
			box("frame", -0.45, v - 0.2, d0 - 0.1, 0.45, v + 0.2, d1 + 0.1, STEEL, "Metal")
			local arm = v - math.sign(v) * 1.2
			box("bracket", -0.2, arm - 0.2, 0.15, 0.2, arm + 0.2, d0, STEEL, "Metal")
			box("plate", -0.5, arm - 0.6, -0.1, 0.5, arm + 0.6, 0.15, STEEL, "Metal")
		end
		strokes = #word
		local mid = (d0 + d1) / 2
		for letter = 1, #word do
			local rows = assert(LETTERS[string.sub(word, letter, letter)], `no letter in {word}`)
			local top = h / 2 - 0.7 - (letter - 1) * 6 * size
			for _, side in { -1, 1 } do
				local near, far = math.min(side * 0.3, side * 0.55), math.max(side * 0.3, side * 0.55)
				pixels(rows, -1.5 * size, top, size, 0, function(u0, v0, u1, v1)
					-- Turned with the side, so that it reads rightwards from either one.
					local a, b = mid - u0 * side, mid - u1 * side
					tube(near, v0, math.min(a, b), far, v1, math.max(a, b), letter)
				end)
			end
		end
		tube(-0.1, -h / 2 + 0.2, d1 + 0.1, 0.1, h / 2 - 0.2, d1 + 0.3, 0)
	elseif kind == "screen" then
		local size = 0.75
		board(12 * size + 1.4, 8 * size + 1.4)
		local shades: { [string]: any } = {
			a = Palette.neon.amber,
			c = Palette.neon.teal,
			p = Palette.neon.pink,
			l = Palette.neon.lime,
		}
		for page, rows in PICTURES do
			pixels(rows, -6 * size, 4 * size, size, front, function(u0, v0, u1, v1, mark)
				local p = tube(u0, v0, front, u1, v1, front + 0.2, 1, shades[mark])
				p:SetAttribute(Names.page, page)
				p:SetAttribute(Names.pages, #PICTURES)
				p.Transparency = if page == 1 then 0 else 1
			end)
		end
	elseif kind == "arrow" then
		board(10, 4.6)
		strokes = 3
		local chevron = { "#..", ".#.", "..#", ".#.", "#.." }
		for i = 1, 3 do
			pixels(chevron, -4 + (i - 1) * 2.9, 1.5, 0.6, front, function(u0, v0, u1, v1)
				tube(u0, v0, front, u1, v1, front + TUBE, i)
			end)
		end
	else
		-- Thin tubes on a lattice: a cup with steam and a line under it.
		board(8, 6)
		strokes = 3
		local d0, d1 = front + 0.1, front + 0.35
		for _, s in
			{
				{ -2.4, -1.4, -2.15, 0.6, 1 },
				{ 1.15, -1.4, 1.4, 0.6, 1 },
				{ -2.15, -1.4, 1.15, -1.15, 1 },
				{ -2.4, 0.6, 1.4, 0.85, 1 },
				{ 1.4, 0, 2.5, 0.25, 1 },
				{ 2.25, -0.9, 2.5, 0, 1 },
				{ 1.4, -0.9, 2.25, -0.65, 1 },
				{ -1.4, 1.3, -1.15, 2.3, 2 },
				{ -0.4, 1.5, -0.15, 2.5, 2 },
				{ 0.6, 1.3, 0.85, 2.3, 2 },
				{ -2.8, -2.3, 2.8, -2.05, 3 },
			}
		do
			tube(s[1], s[2], d0, s[3], s[4], d1, s[5])
			box("clip", s[1] + 0.05, s[2] + 0.05, front, s[1] + 0.2, s[2] + 0.2, d0, STEEL, "Metal")
		end
		rim(8, 6, Palette.neon.ember)
	end

	-- A hung panel has no wall to throw its colour on.
	if kind ~= "panel" then
		-- Coloured light on the wall, without a light source: one soft shadow in the sign's colour on an unseen sheet.
		local reach = SPILL
		local sheet = box(
			"spill",
			-wide / 2 - reach,
			-high / 2 - reach,
			0.12,
			wide / 2 + reach,
			high / 2 + reach,
			0.17,
			BOARD,
			"SmoothPlastic",
			1
		)
		sheet.CanQuery = false
		local tint = if kind == "screen" then { 120, 190, 230 } else colour
		local faces = { ["+x"] = "Right", ["-x"] = "Left", ["+z"] = "Back", ["-z"] = "Front" }
		local gui = k.I.new("SurfaceGui")
		gui.Face = k.r.Enum.NormalId[faces[at.face]]
		gui.LightInfluence, gui.Brightness = 0, 2
		gui.SizingMode, gui.PixelsPerStud = k.r.Enum.SurfaceGuiSizingMode.PixelsPerStud, PIXELS
		local core = k.I.new("Frame")
		core.Name = "Core"
		core.AnchorPoint = k.r.Vector2.new(0.5, 0.5)
		core.Position = k.r.UDim2.fromScale(0.5, 0.5)
		-- As wide as the sign: the blur has the margin around it to fade out in, before the sheet ends.
		core.Size = k.r.UDim2.new(1, -2 * reach * PIXELS, 1, -2 * reach * PIXELS)
		core.BorderSizePixel, core.BackgroundTransparency = 0, 1
		core.Parent = gui
		local soft = k.I.new("UIShadow")
		soft.Color = k.C.fromRGB(
			math.min(255, tint[1] * 1.6),
			math.min(255, tint[2] * 1.6),
			math.min(255, tint[3] * 1.6)
		)
		soft.BlurRadius, soft.Spread = k.r.UDim.new(0, 22), k.r.UDim2.fromOffset(10, 10)
		soft.Transparency = GLOW_CLEAR
		soft.Parent = core
		gui.Parent = sheet
		glow(gui, 0)
		if o.light then
			local lamp = k.light(sheet, { tint[1], tint[2], tint[3] }, 18, 1.2)
			glow(lamp, 0)
		end
	end

	circuit:SetAttribute(Names.id, id)
	circuit:SetAttribute(Names.kind, kind)
	circuit:SetAttribute(Names.pattern, pattern)
	circuit:SetAttribute(Names.strokes, strokes)
	local x, y, z = world(0, 0, OUT)
	circuit:SetAttribute(Names.centre, k.V.new(x, y, z))
	circuit:SetAttribute(Names.parts, parts)
	circuit:AddTag(Names.circuitTag)
	return circuit
end

return LiveSigns
