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
	-- A panel: its size.
	wide: number?,
	high: number?,
	thick: number?, -- and the width of its tubes, for one seen from far
	-- A shop sign of the lower street: drawn in thin pale tubes. Every other kind hangs only there.
	street: boolean?,
}

local BOARD = { 16, 15, 22 }
local STEEL = { 46, 42, 46 }
local OUT = 2.6 -- the back of a board stands this far from the wall, so that ledges fit behind it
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

-- Pictures of the hung panels, our own: straight tubes from corner to corner in a square from -1 to 1. Each polyline
-- is one stroke of the animation; a leading 2 gives it the second colour.
local DRAWN: { { { number } } } = {
	-- the fish
	{
		{ 1, -0.9, 0, -0.55, 0.5, 0.25, 0.5, 0.55, 0, 0.25, -0.5, -0.55, -0.5, -0.9, 0 },
		{ 2, 0.55, 0, 1, 0.5, 1, -0.5, 0.55, 0 },
		{ 2, -0.55, 0.12, -0.35, 0.12 },
		{ 2, -0.15, -0.8, 0.45, -0.8 },
	},
	-- a key
	{
		{ 1, -1, 0.45, -0.3, 0.45, -0.3, -0.45, -1, -0.45, -1, 0.45 },
		{ 1, -0.3, 0, 1, 0 },
		{ 2, 0.55, 0, 0.55, -0.45 },
		{ 2, 0.95, 0, 0.95, -0.35 },
	},
	-- a lantern
	{
		{ 2, -0.35, 1, 0.35, 1 },
		{ 1, -0.65, 0.6, 0.65, 0.6, 0.65, -0.5, -0.65, -0.5, -0.65, 0.6 },
		{ 1, -0.22, 0.6, -0.22, -0.5 },
		{ 1, 0.22, 0.6, 0.22, -0.5 },
		{ 2, -0.4, -0.75, 0.4, -0.75 },
		{ 2, 0, -0.75, 0, -1 },
	},
	-- a bolt between two marks
	{
		{ 1, 0.3, 1, -0.45, 0, 0.05, 0, -0.3, -1, 0.5, 0.15, -0.02, 0.15, 0.3, 1 },
		{ 2, -1, 0.5, -0.65, 0.5 },
		{ 2, 0.65, -0.5, 1, -0.5 },
	},
	-- a bell
	{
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
	-- a kite and its tail
	{
		{ 1, 0, 1, 0.65, 0.3, 0, -0.45, -0.65, 0.3, 0, 1 },
		{ 1, 0, 1, 0, -0.45 },
		{ 1, -0.65, 0.3, 0.65, 0.3 },
		{ 2, 0, -0.45, 0.3, -0.65, -0.05, -0.82, 0.25, -1 },
	},
	-- sun over water
	{
		{ 2, -0.4, 0.15, -0.4, 0.6, -0.1, 0.9, 0.1, 0.9, 0.4, 0.6, 0.4, 0.15 },
		{ 1, -1, -0.2, -0.6, 0.1, -0.2, -0.2, 0.2, 0.1, 0.6, -0.2, 1, 0.1 },
		{ 1, -0.8, -0.75, -0.4, -0.45, 0, -0.75, 0.4, -0.45, 0.8, -0.75 },
	},
}

-- The second colour of a picture.
local PARTNER: { [string]: string } = { amber = "teal", pink = "amber", mint = "white", white = "orange" }

-- The faces of a blade: which way its two sides look, by the face of the wall it stands on.
local SIDES = {
	["+z"] = { "-x", "+x" },
	["-z"] = { "+x", "-x" },
	["+x"] = { "+z", "-z" },
	["-x"] = { "-z", "+z" },
}

-- The tubes of the lower street, by hue. Pale on purpose: a thin pale part shows a white core, a coloured rim and a
-- narrow halo; a pure hue blooms thick. No pink and no violet: those hues belong to portals.
local PALE: { [string]: { number } } = {
	red = { 185, 100, 95 },
	orange = { 180, 120, 85 },
	amber = { 175, 145, 100 },
	cyan = { 110, 165, 170 },
	blue = { 105, 140, 185 },
	green = { 115, 165, 130 },
	white = { 165, 160, 150 },
}
local THIN = 0.15
local PRINT = 72 -- the brightest channel of a screen's dim picture

local function hueName(hue: number, saturation: number): string
	local h = hue * 360
	if saturation < 0.3 then
		return "white"
	elseif h < 15 or h >= 245 then
		return "red"
	elseif h < 29 then
		return "orange"
	elseif h < 65 then
		return "amber"
	elseif h < 165 then
		return "green"
	elseif h < 200 then
		return "cyan"
	end
	return "blue"
end

-- Calms the Neon of one sign of the lower street: its tubes pale and thin, a screen's picture dim.
local function calm(k: any, circuit: any)
	for _, p in circuit:GetDescendants() do
		if not p:IsA("BasePart") or p.Material ~= k.r.Enum.Material.Neon then
			continue
		end
		local hue, saturation, value = p.Color:ToHSV()
		if p.Name == "screen picture" then
			local flat = k.C.fromHSV(hue, math.min(saturation, 0.5), value)
			local most = PRINT / 255
			local by = math.min(1, most / math.max(flat.R, flat.G, flat.B))
			p.Color = k.C.new(flat.R * by, flat.G * by, flat.B * by)
			continue
		end
		-- A tube drawn with its own width keeps it (some go right through their board).
		if not p:GetAttribute("TubeWidth") then
			local size = { p.Size.X, p.Size.Y, p.Size.Z }
			local longest = math.max(size[1], size[2], size[3])
			for i, side in size do
				if side < longest then
					size[i] = math.min(side, THIN)
				end
			end
			p.Size = k.V.new(size[1], size[2], size[3])
		end
		local rgb = PALE[hueName(hue, saturation)]
		p.Color = k.C.fromRGB(rgb[1], rgb[2], rgb[3])
	end
end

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
	-- The upper city's shop signs keep their block letters; everything else is a sign of the lower street.
	local street = kind ~= "shop" or o.street == true
	-- Pink and violet belong to portals: a sign that asks for pink is red, in its tubes and in all the light it throws.
	if colourName == "pink" and street then
		colour = { 150, 55, 42 }
	end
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

	-- One straight tube from point to point on the face, `thick` square, its middle `d` out of the wall.
	local function line(
		u0: number,
		v0: number,
		u1: number,
		v1: number,
		d: number,
		thick: number,
		stroke: number,
		rgb: any?,
		deep: number?
	): any
		local half = (deep or thick) / 2
		local du, dv = u1 - u0, v1 - v0
		local length = math.sqrt(du * du + dv * dv)
		if dv == 0 or du == 0 then
			local u, v = math.abs(du) / 2 + thick / 2, math.abs(dv) / 2 + thick / 2
			local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
			local p = tube(mu - u, mv - v, d - half, mu + u, mv + v, d + half, stroke, rgb)
			p:SetAttribute("TubeWidth", thick)
			p:SetAttribute("Through", deep ~= nil)
			return p
		end
		local x0, y0, z0 = world(u0, v0, d)
		local x1, y1, z1 = world(u1, v1, d)
		local x, y, z = world(0, 0, 0)
		local ox, _, oz = world(0, 0, 1)
		local right = k.V.new(x1 - x0, y1 - y0, z1 - z0).Unit
		local up = k.V.new(ox - x, 0, oz - z):Cross(right)
		local middle = k.V.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		local p = k.part(
			"LiveSigns",
			"tube",
			{ length + thick, thick, half * 2 },
			k.CF.fromMatrix(middle, right, up),
			rgb or colour,
			{ material = "Neon", shadow = false }
		)
		p.CanCollide, p.CanTouch = false, false
		p:SetAttribute("Mat", "sign")
		p:SetAttribute("Detail", true)
		p.Parent = circuit
		parts += 1
		glow(p, stroke)
		p:SetAttribute("TubeWidth", thick)
		p:SetAttribute("Through", deep ~= nil)
		return p
	end
	-- Rows of "#" as a line picture: tubes through the middles of the cells, not blocks. `top` is the upper edge.
	local function drawn(
		rows: { string },
		left: number,
		top: number,
		size: number,
		d: number,
		thick: number,
		stroke: number,
		rgb: any?
	)
		local function on(c: number, r: number): boolean
			return rows[r] ~= nil and string.sub(rows[r], c, c) == "#"
		end
		local function at(c: number, r: number): (number, number)
			return left + (c - 0.5) * size, top - (r - 0.5) * size
		end
		local n = 0
		local function join(c0: number, r0: number, c1: number, r1: number)
			local u0, v0 = at(c0, r0)
			local u1, v1 = at(c1, r1)
			n += 1
			-- Each a hair further out, so that crossing tubes share no face.
			line(u0, v0, u1, v1, d + (n % 5) * 0.008, thick, stroke, rgb)
		end
		for r = 1, #rows do
			for c = 1, #rows[r] do
				if not on(c, r) then
					continue
				end
				local tied = on(c - 1, r) or on(c + 1, r) or on(c, r - 1) or on(c, r + 1)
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
						tied = true
					elseif on(c + side, r - 1) and not on(c + side, r) and not on(c, r - 1) then
						tied = true
					end
				end
				if not tied then
					local u, v = at(c, r)
					line(u, v, u, v, d, thick, stroke, rgb)
				end
			end
		end
	end

	local strokes = 1
	local wide, high = 8, 4
	local front = OUT + DEEP
	-- The light the sign throws (src/client/CityLight/Spill), in the full colour, not the pale one of its tubes.
	local function source(plate: any)
		if not street then
			return
		end
		local hue = k.C.fromRGB(colour[1], colour[2], colour[3]):ToHSV()
		plate:SetAttribute("SpillColor", k.C.fromHSV(hue, 0.65, 1))
		plate:AddTag("GlowSource")
	end
	-- Board, rim frame and two brackets with wall plates.
	local function board(w: number, h: number)
		wide, high = w, h
		local plate = box("board", -w / 2, -h / 2, OUT, w / 2, h / 2, front, BOARD, "SmoothPlastic")
		source(plate)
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
		source(box("board", -w / 2, -h / 2, -0.25, w / 2, h / 2, 0.25, BOARD, "SmoothPlastic"))
		for _, e in { -1, 1 } do
			local v, u = e * h / 2, e * w / 2
			box("frame", -w / 2 - 0.25, v - 0.15, -0.33, w / 2 + 0.25, v + 0.15, 0.33, STEEL, "Metal")
			box("frame", u - 0.15, -h / 2 + 0.15, -0.35, u + 0.15, h / 2 - 0.15, 0.35, STEEL, "Metal")
		end
		-- One picture, through the board, so that one tube serves both faces.
		local picture = DRAWN[seed % #DRAWN + 1]
		local hv = h / 2 * 0.8
		local hu = math.min(w / 2 * 0.82, hv * 1.5)
		hv = math.min(hv, hu * 1.5)
		local second = (Palette.neon :: any)[PARTNER[colourName] or "white"]
		strokes = #picture
		local n = 0
		for i, run in picture do
			for j = 2, #run - 3, 2 do
				n += 1
				-- A hair deeper each, so that joined tubes share no face.
				line(
					run[j] * hu,
					run[j + 1] * hv,
					run[j + 2] * hu,
					run[j + 3] * hv,
					0,
					o.thick or 0.2,
					i,
					if run[1] == 2 then second else nil,
					0.84 + (n % 6) * 0.012
				)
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
			local left = -long / 2 + (letter - 1) * 4 * size
			if street then
				drawn(rows, left, 2.5 * size, size, front + 0.07, 0.16, letter)
			else
				pixels(rows, left, 2.5 * size, size, front, function(u0, v0, u1, v1)
					tube(u0, v0, front, u1, v1, front + TUBE, letter)
				end)
			end
		end
		rim(long + 1.6, 4.4, Palette.neon.ember)
	elseif kind == "blade" then
		-- Stands out from the wall, read from both sides along the street.
		local word = o.name or "KETTA"
		local size = 0.6
		local h = #word * 6 * size + 0.8
		local d0, d1 = 1, 4.4
		wide, high = 1.4, h
		source(box("board", -0.3, -h / 2, d0, 0.3, h / 2, d1, BOARD, "SmoothPlastic"))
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
			-- The same joined strokes as on a shop sign, on the two faces that look along the street.
			local own, wall = at, flat
			for _, side in { -1, 1 } do
				local x, y, z = world(side * 0.3, 0, mid)
				at = { face = (SIDES :: any)[own.face][(side + 3) / 2], x = x, y = y, z = z }
				flat = at.face == "+z" or at.face == "-z"
				drawn(rows, -1.5 * size, top, size, 0.09, 0.16, letter)
				at, flat = own, wall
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
				local p = box("screen picture", u0, v0, front, u1, v1, front + 0.2, shades[mark], "Neon")
				glow(p, 1)
				p:SetAttribute(Names.page, page)
				p:SetAttribute(Names.pages, #PICTURES)
				p.Transparency = if page == 1 then 0 else 1
			end)
		end
	elseif kind == "arrow" then
		-- Three diamonds that grow along the way to go.
		board(10, 4.6)
		strokes = 3
		for i, half in { 0.6, 1, 1.5 } do
			local u = -4.2 + (i - 1) * 2.4 + half
			local d = front + 0.07
			line(u - half, 0, u, half, d, 0.16, i)
			line(u, half, u + half, 0, d + 0.01, 0.16, i)
			line(u + half, 0, u, -half, d, 0.16, i)
			line(u, -half, u - half, 0, d + 0.01, 0.16, i)
		end
	else
		-- A hover car of ours over its own shadow line.
		board(8, 6)
		strokes = 3
		local d = front + 0.07
		for n, s in
			{
				{ -2.8, -0.6, -2.2, 0.4, 1 },
				{ -2.2, 0.4, -0.9, 0.5, 1 },
				{ -0.9, 0.5, -0.1, 1.6, 1 },
				{ -0.1, 1.6, 1.5, 1.6, 1 },
				{ 1.5, 1.6, 2.8, 0.2, 1 },
				{ 2.8, 0.2, 2.6, -0.6, 1 },
				{ -2.8, -0.6, 2.6, -0.6, 1 },
				{ -2, -1.4, -0.8, -1.4, 2 },
				{ 0.8, -1.4, 2, -1.4, 2 },
				{ -3, -2.2, 3, -2.2, 3 },
			}
		do
			line(s[1], s[2], s[3], s[4], d + (n % 4) * 0.008, 0.16, s[5])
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

	if street then
		calm(k, circuit)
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
