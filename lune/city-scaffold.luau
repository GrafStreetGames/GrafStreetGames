-- GREYBOX. Builds the two-level city scaffold from tools/city/scaffold_plan.json. The real map replaces it.
-- Usage: lune run city-scaffold [output file]. The default output is assets/maps/City.rbxm.
local Geometry = require("../tools/city/geometry")
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")
local serde = require("@lune/serde")
local V, C, I, CF = r.Vector3, r.Color3, r.Instance, r.CFrame
local plan = serde.decode("json", fs.readFile("tools/city/scaffold_plan.json"))
local output = process.args[1] or "assets/maps/City.rbxm"
local cos, sin, rad, sqrt, abs = math.cos, math.sin, math.rad, math.sqrt, math.abs
local UP, SLAB = plan.levels.upper, 3
local UNDER = UP - SLAB
local GALLERY, PLAZA, RING, TERRACE =
	plan.levels.gallery, plan.levels.plaza, plan.levels.ring, plan.levels.terrace
-- Radii of the round plaza: glass roof, inner ring, open gap, promenade, raised terraces.
local R_GLASS, R_RING, R_RIM, R_STREET, R_T0, R_T1 = 44, 62, 84, 108, 112, 132
local R_GALLERY, R_ARCADE = 52, 78

local root = I.new("Model")
root.Name = "City"
root:SetAttribute("Greybox", true)
local folders, count, lights = {}, 0, 0
local function folder(name)
	if not folders[name] then
		local f = I.new("Folder")
		f.Name = name
		f.Parent = root
		folders[name] = f
	end
	return folders[name]
end
local function part(where, name, size, cf, rgb, options)
	local o = options or {}
	local p = I.new(o.class or "Part")
	p.Name = name
	p.Anchored, p.Locked = true, true
	p.Size = V.new(size[1], size[2], size[3])
	p.CFrame = cf
	p.Color = C.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Material = r.Enum.Material[o.material or "Concrete"]
	p.TopSurface, p.BottomSurface = r.Enum.SurfaceType.Smooth, r.Enum.SurfaceType.Smooth
	local solid = o.solid ~= false
	p.CanCollide = solid
	if not solid then
		p.CanQuery, p.CanTouch = false, false
	end
	p.CastShadow = o.shadow ~= false
	p.Transparency = o.clear or 0
	p.Reflectance = o.shine or 0
	p.Parent = folder(where)
	count += 1
	return p
end
local function box(where, name, x0, y0, z0, x1, y1, z1, rgb, options)
	local cf = CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return part(where, name, { abs(x1 - x0), y1 - y0, abs(z1 - z0) }, cf, rgb, options)
end
local function light(parent, rgb, range, bright)
	local l = I.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = C.fromRGB(rgb[1], rgb[2], rgb[3]), range, bright, false
	l.Parent = parent
	lights += 1
end
-- Lamps of the under layer hang low and have a short range, so that little glows through into the upper city.
local function lampLight(parent, rgb, bright)
	light(parent, rgb, 42, bright)
end
local function text(parent, words, rgb)
	local t = I.new("TextLabel")
	t.Size = r.UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Text = words
	t.TextColor3 = C.fromRGB(rgb[1], rgb[2], rgb[3])
	t.Parent = parent
	return t
end
local function label(words, x, y, z, size, rgb, far)
	local p = box(
		"Labels",
		words,
		x - 1,
		y - 1,
		z - 1,
		x + 1,
		y + 1,
		z + 1,
		rgb,
		{ clear = 1, solid = false, shadow = false }
	)
	local b = I.new("BillboardGui")
	b.Size = r.UDim2.fromScale(size * math.max(1, #words * 0.55), size)
	b.MaxDistance, b.LightInfluence = far, 0
	text(b, words, rgb).TextStrokeTransparency = 0.3
	b.Parent = p
end

local STONE, STONE2, EDGE = { 214, 210, 200 }, { 186, 184, 178 }, { 234, 231, 223 }
local STEEL, GREEN = { 44, 47, 54 }, { 74, 122, 62 }
local WARM, RED, WORK = { 255, 176, 104 }, { 255, 104, 66 }, { 214, 228, 255 }
local GLOW = { material = "Neon", solid = false, shadow = false }
local DECOR = { solid = false, shadow = false }
local WAY = { ["+x"] = { 1, 0 }, ["-x"] = { -1, 0 }, ["+z"] = { 0, 1 }, ["-z"] = { 0, -1 } }
local FLIP = { ["+x"] = "-x", ["-x"] = "+x", ["+z"] = "-z", ["-z"] = "+z" }
local FACE = { ["+x"] = "Right", ["-x"] = "Left", ["+z"] = "Back", ["-z"] = "Front" }

-- Merge equal cells of a grid into large boxes. The key also says which cells belong together.
local function cells(size, x0, z0, nx, nz, key, emit)
	local used, k = {}, table.create(nx * nz, false)
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			k[j * nx + i + 1] = key(x0 + (i + 0.5) * size, z0 + (j + 0.5) * size) or false
		end
	end
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local at = j * nx + i + 1
			local value = k[at]
			if value and not used[at] then
				local w, d = 1, 1
				while i + w < nx and w < 200 and k[at + w] == value and not used[at + w] do
					w += 1
				end
				local grows = true
				while grows and j + d < nz and d < 200 do
					for q = 0, w - 1 do
						local n = at + d * nx + q
						if k[n] ~= value or used[n] then
							grows = false
							break
						end
					end
					if grows then
						d += 1
					end
				end
				for a = 0, d - 1 do
					for b = 0, w - 1 do
						used[at + a * nx + b] = true
					end
				end
				emit(value, x0 + i * size, z0 + j * size, x0 + (i + w) * size, z0 + (j + d) * size)
			end
		end
	end
end
local function radius(x, z)
	return sqrt(x * x + z * z)
end
-- Angle between a point and the nearest of the four axes directions given in degrees.
local function off(x, z, degrees)
	local a = (math.deg(math.atan2(z, x)) - degrees) % 360
	return math.min(a, 360 - a)
end
-- Smooth curve from turned segments. Neighbours differ a little in height, so that no two tops share a plane.
local function curve(where, name, r0, r1, y0, y1, a0, a1, step, rgb, options, skip)
	local n = math.floor((a1 - a0) / step + 0.5)
	for i = 0, n - 1 do
		local mid = a0 + (i + 0.5) * step
		if not (skip and skip(mid)) then
			local a, lift = rad(mid), (i % 2) * 0.05
			local at = V.new((r0 + r1) / 2 * cos(a), (y0 + y1 + lift) / 2, (r0 + r1) / 2 * sin(a))
			local long = 2 * r1 * math.tan(rad(step) / 2) + 0.1
			part(
				where,
				name,
				{ r1 - r0, y1 - y0 + lift, long },
				CF.new(at.X, at.Y, at.Z) * CF.Angles(0, -a, 0),
				rgb,
				options
			)
		end
	end
end
local function near(mid, list, width)
	for _, a in list do
		local d = (mid - a) % 360
		if math.min(d, 360 - d) < width then
			return true
		end
	end
	return false
end

-- Turn the north half into both halves.
local blocks, towers, stairs, gates, runs, signs = {}, {}, {}, {}, {}, {}
local function turned(b)
	return { -b[3], -b[4], -b[1], -b[2] }
end
for _, b in plan.blocks do
	for _, bx in { b.box, turned(b.box) } do
		table.insert(blocks, { name = b.name, box = bx, top = b.top, bottom = b.bottom or 0, look = b.look })
	end
end
local TWIN = { ORVANE = "KALLUM", TESSUM = "BRISK" }
for _, t in plan.towers do
	table.insert(towers, { name = t.name, box = t.box, notch = t.notch, top = t.top, wall = t.wall })
	table.insert(towers, {
		name = TWIN[t.name],
		box = turned(t.box),
		notch = t.notch and turned(t.notch),
		top = t.top,
		wall = FLIP[t.wall],
	})
end
for _, s in plan.stairs do
	table.insert(stairs, { name = s.name, low = s.low, way = s.way, wide = s.wide })
	table.insert(
		stairs,
		{ name = s.name, low = { -s.low[1], -s.low[2] }, way = { -s.way[1], -s.way[2] }, wide = s.wide }
	)
end
for _, g in plan.gates do
	for i = 1, 2 do
		local k = if i == 1 then 1 else -1
		table.insert(gates, {
			x = k * g.at[1],
			z = k * g.at[2],
			face = if i == 1 then g.face else FLIP[g.face],
			number = g.numbers[i],
			upper = g.upper or UP,
			lower = g.lower or 0,
		})
	end
end
for _, w in plan.wallRuns do
	table.insert(runs, w)
	table.insert(runs, { face = FLIP[w.face], at = -w.at, from = -w.to, to = -w.from })
end
for _, s in plan.signs do
	table.insert(signs, s)
	table.insert(signs, { at = { -s.at[1], -s.at[2] }, face = FLIP[s.face], rgb = s.rgb })
end

-- Rectangles of the stairwells, and what is cut out of the ground.
local wells = {}
for _, s in stairs do
	local hx, hz = s.way[1] * 56, s.way[2] * 56
	local wx, wz = if s.way[1] == 0 then s.wide / 2 else 0, if s.way[2] == 0 then s.wide / 2 else 0
	local x0, z0, x1, z1 = s.low[1] - wx, s.low[2] - wz, s.low[1] + hx + wx, s.low[2] + hz + wz
	s.box = {
		math.min(x0, x1, s.low[1] + wx, s.low[1] + hx - wx),
		math.min(z0, z1, s.low[2] + wz, s.low[2] + hz - wz),
		math.max(x0, x1, s.low[1] + wx, s.low[1] + hx - wx),
		math.max(z0, z1, s.low[2] + wz, s.low[2] + hz - wz),
	}
	table.insert(wells, s.box)
end
local function inside(b, x, z, m)
	return x > b[1] - m and x < b[3] + m and z > b[2] - m and z < b[4] + m
end
local function rift(x, z)
	local d = radius(x, z)
	return d > 152 and d < 178 and math.min(off(x, z, 0), off(x, z, 180)) < 34 and abs(abs(z) - 30) > 9
end
-- The old service tunnel: plaza, chamber with a bend, bridge across the rift, ramp to the street.
local function tunnel(x, z)
	if x < 0 then
		x, z = -x, -z
	end
	if x > 74 and x < 124 then
		return abs(z) < 10
	end
	if x >= 124 and x < 150 then
		return z > -10 and z < 26
	end
	return x >= 150 and x < 226 and z > 6 and z < 26
end
local function rampHole(x, z)
	if x < 0 then
		x, z = -x, -z
	end
	return x > 194 and x < 226 and z > 6 and z < 26
end
local function dug(x, z)
	return radius(x, z) < R_ARCADE or tunnel(x, z)
end
local function around(test, x, z, m)
	return test(x + m, z)
		or test(x - m, z)
		or test(x, z + m)
		or test(x, z - m)
		or test(x + m, z + m)
		or test(x - m, z - m)
		or test(x + m, z - m)
		or test(x - m, z + m)
end

-- Under layer: ground, tunnel, walls of the pits.
local X0, Z0, NX, NZ = -438, -478, 438, 478
local WET, ROAD, GRIME = { 50, 55, 64 }, { 76, 77, 82 }, { 88, 84, 84 }
cells(2, X0, Z0, NX, NZ, function(x, z)
	if radius(x, z) < R_STREET or rift(x, z) or rampHole(x, z) then
		return nil
	end
	-- Wet lanes along the streets.
	return if (x + 440) % 80 < 26 and (z + 480) % 56 < 30 then "wet" else "road"
end, function(kind, x0, z0, x1, z1)
	box("UnderFloor", kind, x0, -10, z0, x1, 0, z1, if kind == "wet" then WET else ROAD, {
		material = if kind == "wet" then "SmoothPlastic" else "Concrete",
		shine = if kind == "wet" then 0.06 else 0,
	})
end)
cells(2, -110, -110, 110, 110, function(x, z)
	local d = radius(x, z)
	return d > R_GALLERY and d < R_STREET and "gallery"
end, function(kind, x0, z0, x1, z1)
	box("UnderFloor", kind, x0, GALLERY - 2, z0, x1, GALLERY, z1, GRIME, { material = "Concrete" })
end)
cells(2, -230, -110, 230, 110, function(x, z)
	return dug(x, z) and not (abs(x) > 186) and "plaza"
end, function(kind, x0, z0, x1, z1)
	box("UnderFloor", kind, x0, PLAZA - 3, z0, x1, PLAZA, z1, { 46, 46, 54 }, { material = "Concrete" })
end)
cells(2, -240, -120, 240, 120, function(x, z)
	if dug(x, z) then
		return nil
	end
	if not rift(x, z) and around(rift, x, z, 3) then
		return "rift wall"
	end
	return not rift(x, z) and around(dug, x, z, 3) and "pit wall"
end, function(kind, x0, z0, x1, z1)
	box("UnderWalls", kind, x0, if kind == "rift wall" then -70 else PLAZA, z0, x1, -10, z1, { 62, 56, 56 })
end)
for _, s in { -1, 1 } do
	-- Parapets of the tunnel bridge over the rift, ramp back to the street, walls of the ramp cut.
	box("UnderWalls", "bridge parapet", s * 151, PLAZA, s * 6, s * 179, PLAZA + 3, s * 7, { 78, 70, 66 })
	box("UnderWalls", "bridge parapet", s * 151, PLAZA, s * 25, s * 179, PLAZA + 3, s * 26, { 78, 70, 66 })
	local a, b = V.new(s * 186, PLAZA, s * 16), V.new(s * 226, 0, s * 16)
	part(
		"UnderFloor",
		"tunnel ramp",
		{ 20, 2, (b - a).Magnitude },
		CF.lookAt((a + b) / 2, b) * CF.new(0, -1, 0),
		{ 70, 66, 64 },
		{ material = "Concrete" }
	)
	box("UnderWalls", "ramp parapet", s * 193, 0, s * 4.5, s * 226, 3.5, s * 6, { 78, 70, 66 })
	box("UnderWalls", "ramp parapet", s * 193, 0, s * 26, s * 226, 3.5, s * 27.5, { 78, 70, 66 })
	box("UnderWalls", "ramp parapet", s * 191.5, 0, s * 4.5, s * 193, 3.5, s * 27.5, { 78, 70, 66 })
end
box(
	"Beyond",
	"lower city",
	-900,
	-128,
	-900,
	900,
	-124,
	900,
	{ 70, 78, 90 },
	{ material = "SmoothPlastic", solid = false, shadow = false }
)

-- Upper city floor: promenade with holes for the round opening, stairwells, objective openings and light grates.
local GRATE = "grate"
local function court(x, z)
	return math.min(radius(x - 384, z), radius(x + 384, z))
end
local solidLow, solidHigh = {}, {}
for _, b in blocks do
	if b.bottom < UNDER then
		table.insert(solidLow, b.box)
	end
	if b.top > UP then
		table.insert(solidHigh, b.box)
	end
end
for _, t in towers do
	table.insert(solidLow, t.box)
end
local function hit(list, x, z, m)
	for _, b in list do
		if inside(b, x, z, m) then
			return true
		end
	end
	return false
end
cells(2, X0, Z0, NX, NZ, function(x, z)
	local d = radius(x, z)
	if d < R_RIM or court(x, z) < 11 or hit(wells, x, z, 0) then
		return nil
	end
	if d < R_STREET then
		return "promenade"
	end
	if rift(x, z) then
		return GRATE
	end
	if
		d > 190
		and x % 72 > 30
		and x % 72 < 38
		and z % 64 > 20
		and z % 64 < 44
		and not hit(solidLow, x, z, 4)
		and not hit(wells, x, z, 4)
		and abs(z) < 366
	then
		return GRATE
	end
	return "paving"
end, function(kind, x0, z0, x1, z1)
	if kind == GRATE then
		box(
			"UpperFloor",
			kind,
			x0,
			UP - 1,
			z0,
			x1,
			UP,
			z1,
			{ 150, 146, 138 },
			{ material = "Glass", clear = 0.4, shadow = false }
		)
	else
		box("UpperFloor", kind, x0, UP - 1, z0, x1, UP, z1, STONE)
		box("UnderCeiling", "ceiling", x0, UNDER, z0, x1, UP - 1, z1, { 74, 72, 76 }, { shadow = false })
	end
end)

-- The inner ring with the glass roof.
local BRIDGES = { 0, 90, 180, 270 }
cells(2, -64, -64, 64, 64, function(x, z)
	local d = radius(x, z)
	return d > R_GLASS and d < R_RING and "inner ring"
end, function(kind, x0, z0, x1, z1)
	box("UpperFloor", kind, x0, RING - 2, z0, x1, RING, z1, STONE, {})
end)
local PITCH, open, panes = 8, 0, 0
for i = -6, 5 do
	for j = -6, 5 do
		local x, z = i * PITCH, j * PITCH
		local fx, fz = math.max(abs(x), abs(x + PITCH)), math.max(abs(z), abs(z + PITCH))
		local middle = x >= -16 and x < 16 and z >= -16 and z < 16
		if radius(fx, fz) < R_GLASS + 1 and not middle then
			panes += 1
			-- Open panes lie in four patches, the same on both halves.
			local cx, cz = x + 4, z + 4
			if
				(abs(cx) == 28 and abs(cz) == 12)
				or (abs(cx) == 12 and abs(cz) == 36)
				or (abs(cx) == 20 and abs(cz) == 20)
			then
				open += 1
			else
				local p = box(
					"GlassRoof",
					"pane",
					x + 0.5,
					RING - 0.8,
					z + 0.5,
					x + 7.5,
					RING - 0.2,
					z + 7.5,
					{ 158, 206, 216 },
					{ material = "Glass", clear = 0.6, shadow = false }
				)
				p:SetAttribute("Breakable", true)
			end
		end
	end
end
for i = -5, 5 do
	local a = i * PITCH
	local h = sqrt((R_GLASS + 0.4) ^ 2 - a * a)
	local spans = if abs(a) < 12 then { { -h, -12 }, { 12, h } } else { { -h, h } }
	for _, s in spans do
		box(
			"GlassRoof",
			"steel",
			a - 0.5,
			RING - 1.6,
			s[1],
			a + 0.5,
			RING - 0.35,
			s[2],
			STEEL,
			{ material = "Metal" }
		)
		box(
			"GlassRoof",
			"steel",
			s[1],
			RING - 1.7,
			a - 0.5,
			s[2],
			RING - 0.15,
			a + 0.5,
			STEEL,
			{ material = "Metal" }
		)
	end
end
-- Steel between the square panes and the round rim, and the frame around the column.
cells(1, -46, -46, 92, 92, function(x, z)
	if radius(x, z) > R_GLASS + 1.5 then
		return nil
	end
	local i, j = math.floor(x / PITCH) * PITCH, math.floor(z / PITCH) * PITCH
	local fx, fz = math.max(abs(i), abs(i + PITCH)), math.max(abs(j), abs(j + PITCH))
	if radius(fx, fz) < R_GLASS + 1 then
		return i >= -16 and i < 16 and j >= -16 and j < 16 and not (abs(x) < 12 and abs(z) < 12) and "steel"
	end
	return "steel"
end, function(kind, x0, z0, x1, z1)
	box("GlassRoof", kind, x0, RING - 1.4, z0, x1, RING - 0.4, z1, STEEL, { material = "Metal" })
end)
for i = 0, 7 do
	local a = rad(i * 45 + 22.5)
	part(
		"GlassRoof",
		"rib",
		{ 0.8, 0.5, 28 },
		CF.new(30 * cos(a), RING - 1.95, 30 * sin(a)) * CF.Angles(0, -a + rad(90), 0),
		STEEL,
		{ material = "Metal", solid = false }
	)
end

-- Smooth edges of all rings. They also hide the small steps of the floors behind them.
local STAIRS8 = {}
for i = 0, 7 do
	STAIRS8[i + 1] = i * 45 + 22.5
end
local DIAGONALS = { 45, 135, 225, 315 }
local function atBridge(mid)
	return near(mid, BRIDGES, 5)
end
curve("Edges", "rim", R_RIM - 1, R_RIM + 3, UNDER - 0.4, UP + 0.6, 0, 360, 5, EDGE, nil, nil)
curve("Edges", "ring outside", R_RING - 3, R_RING + 1, RING - 2.4, RING + 0.6, 0, 360, 7.5, EDGE, nil, nil)
curve(
	"Edges",
	"ring planter",
	R_GLASS + 0.5,
	R_GLASS + 4,
	RING - 2.4,
	RING + 1.8,
	0,
	360,
	7.5,
	EDGE,
	nil,
	function(mid)
		return near(mid, BRIDGES, 12) or near(mid, DIAGONALS, 8)
	end
)
curve(
	"Green",
	"ring hedge",
	R_GLASS + 1.2,
	R_GLASS + 3.3,
	RING + 1.8,
	RING + 3,
	0,
	360,
	7.5,
	GREEN,
	{ material = "Grass", solid = false },
	function(mid)
		return near(mid, BRIDGES, 12) or near(mid, DIAGONALS, 8)
	end
)
curve(
	"Edges",
	"gallery edge",
	R_GALLERY - 1,
	R_GALLERY + 2.5,
	GALLERY - 2.4,
	GALLERY + 0.4,
	0,
	360,
	7.5,
	{ 84, 78, 76 },
	nil,
	nil
)
curve(
	"UnderWalls",
	"arcade wall",
	R_ARCADE - 1,
	R_ARCADE + 2.5,
	PLAZA,
	GALLERY - 2,
	0,
	360,
	7.5,
	{ 66, 60, 60 },
	nil,
	function(mid)
		return near(mid, { 0, 180 }, 11)
	end
)
curve(
	"UnderWalls",
	"street edge",
	R_STREET - 1.5,
	R_STREET + 2.5,
	GALLERY,
	0.4,
	0,
	360,
	5,
	{ 84, 78, 76 },
	nil,
	function(mid)
		return near(mid, STAIRS8, 4)
	end
)
curve("UpperFloor", "inlay", 154, 157, UP - 0.5, UP + 0.2, 0, 360, 3, STONE2, DECOR, function(mid)
	local x, z = 155 * cos(rad(mid)), 155 * sin(rad(mid))
	return rift(x, z) or near(mid, BRIDGES, 4)
end)
for _, y in { 0, UP } do
	for _, d in { 150, 177 } do
		curve(
			"Edges",
			"rift edge",
			d,
			d + 3,
			y - 1.4,
			y + 0.5,
			0,
			360,
			3,
			if y == 0 then { 84, 78, 76 } else EDGE,
			nil,
			function(mid)
				return not rift(165 * cos(rad(mid)), 165 * sin(rad(mid)))
			end
		)
	end
	for _, a in { 34, 146, 214, 326 } do
		part(
			"Edges",
			"rift edge",
			{ 30, 2, 3 },
			CF.new(165 * cos(rad(a)), y - 0.38, 165 * sin(rad(a))) * CF.Angles(0, -rad(a), 0),
			if y == 0 then { 84, 78, 76 } else EDGE,
			{}
		)
	end
end
curve(
	"Glow",
	"rim light",
	R_RIM - 1.3,
	R_RIM - 0.8,
	UP - 0.9,
	UP - 0.5,
	0,
	360,
	5,
	{ 176, 150, 104 },
	GLOW,
	nil
)
curve(
	"Glow",
	"gallery light",
	R_GALLERY - 1.3,
	R_GALLERY - 0.8,
	GALLERY - 1.6,
	GALLERY - 1.2,
	0,
	360,
	7.5,
	{ 176, 100, 44 },
	GLOW,
	nil
)

-- Raised planted terraces on the promenade, cores of the under layer below them, and the sweeping high walk.
for _, a in BRIDGES do
	cells(2, -136, -136, 136, 136, function(x, z)
		local d, o = radius(x, z), off(x, z, a)
		return d > R_T0 + 1 and d < R_T1 - 1 and o < 27.4 and (if o < 15.4 then "both" else "upper")
	end, function(kind, x0, z0, x1, z1)
		box("Terraces", "terrace", x0, UP, z0, x1, TERRACE, z1, STONE, {})
		if kind == "both" then
			box("UnderWalls", "core", x0, 0, z0, x1, UNDER, z1, { 58, 54, 58 })
		end
	end)
	local sides = { { R_T0, R_T0 + 3 }, { R_T1 - 3, R_T1 } }
	for i, s in sides do
		curve("Terraces", "terrace wall", s[1], s[2], UP, TERRACE + 0.6, a - 28, a + 28, 7, EDGE, nil, nil)
		curve("UnderWalls", "core wall", s[1], s[2], 0, UNDER, a - 16, a + 16, 4, { 66, 60, 62 }, nil, nil)
	end
	for _, e in { -1, 1 } do
		-- Closed ends.
		local q = rad(a + e * 27.6)
		part(
			"Terraces",
			"terrace end",
			{ R_T1 - R_T0 - 1, TERRACE - UP - 0.1, 1.6 },
			CF.new(122 * cos(q), (UP + TERRACE) / 2 - 0.05, 122 * sin(q)) * CF.Angles(0, -q, 0),
			EDGE,
			{}
		)
		q = rad(a + e * 15.8)
		part(
			"UnderWalls",
			"core end",
			{ R_T1 - R_T0 - 1, UNDER - 0.1, 1.6 },
			CF.new(122 * cos(q), UNDER / 2, 122 * sin(q)) * CF.Angles(0, -q, 0),
			{ 66, 60, 62 },
			{}
		)
	end
end
for _, a in { 180, 0 } do
	curve("Terraces", "high walk", 117, 129, TERRACE - 2, TERRACE, a + 28, a + 62, 2.8333333, STONE, nil, nil)
	curve(
		"Terraces",
		"high walk edge",
		116,
		117.4,
		TERRACE - 2.4,
		TERRACE + 1.2,
		a + 28,
		a + 62,
		2.8333333,
		EDGE,
		nil,
		nil
	)
	curve(
		"Terraces",
		"high walk edge",
		128.6,
		130,
		TERRACE - 2.4,
		TERRACE + 1.2,
		a + 28,
		a + 62,
		2.8333333,
		EDGE,
		nil,
		nil
	)
	for _, m in { 36, 45, 54 } do
		local q = rad(a + m)
		part(
			"Terraces",
			"high walk pier",
			{ 3, TERRACE - 2 - UP, 3 },
			CF.new(123 * cos(q), (UP + TERRACE - 2) / 2, 123 * sin(q)) * CF.Angles(0, -q, 0),
			EDGE,
			{}
		)
	end
end

-- Stairs: an invisible smooth slope carries players, the visible steps lie just below it.
local function stair(name, low, way, y0, rise, run, wide, rgb, side, floating)
	local n = rise
	local d = V.new(way[1], 0, way[2])
	local base = V.new(low[1], y0, low[2])
	local tread = run / n
	for i = 1, n do
		local bottom = if floating then math.max(0, i - 2.5) else 0
		local mid = base + d * ((i - 0.5) * tread) + V.new(0, (bottom + i - 0.5) / 2, 0)
		part(
			"Stairs",
			name,
			{ wide - 2, i - 0.5 - bottom, tread },
			CF.lookAt(mid, mid + d),
			rgb,
			{ solid = false }
		)
	end
	local a, b = base, base + d * run + V.new(0, rise, 0)
	local long = (b - a).Magnitude
	if floating then
		-- A sloped slab, so that the open space under the flight stays open to players and shots.
		part(
			"Stairs",
			name .. " slope",
			{ wide - 2, 2, long },
			CF.lookAt((a + b) / 2, b) * CF.new(0, -1, 0),
			rgb,
			{ clear = 1, shadow = false }
		)
	else
		local mid = base + d * (run / 2) + V.new(0, rise / 2, 0)
		part(
			"Stairs",
			name .. " slope",
			{ wide - 2, rise, run },
			CF.lookAt(mid, mid - d),
			rgb,
			{ class = "WedgePart", clear = 1, shadow = false }
		)
	end
	for _, s in { -1, 1 } do
		local cf = CF.lookAt((a + b) / 2, b)
		part("Stairs", name .. " side", { 1, 6, long }, cf * CF.new(s * (wide / 2 - 0.5), 0.4, 0), side, {})
	end
end
for _, s in stairs do
	stair(s.name, s.low, s.way, 0, UP, 56, s.wide, STONE2, EDGE, false)
	-- Parapet around the stairwell above, open where the stairs arrive.
	local b, w = s.box, 1.5
	local wx, wz = s.way[1], s.way[2]
	local where, h = "Edges", UP + 3.2
	if wx == 0 then
		box(where, "well parapet", b[1] - w, UP, b[2], b[1], h, b[4], EDGE)
		box(where, "well parapet", b[3], UP, b[2], b[3] + w, h, b[4], EDGE)
		local z = if wz < 0 then b[4] else b[2] - w
		box(where, "well parapet", b[1] - w, UP, z, b[3] + w, h, z + w, EDGE)
	else
		box(where, "well parapet", b[1], UP, b[2] - w, b[3], h, b[2], EDGE)
		box(where, "well parapet", b[1], UP, b[4], b[3], h, b[4] + w, EDGE)
		local x = if wx < 0 then b[3] else b[1] - w
		box(where, "well parapet", x, UP, b[2] - w, x + w, h, b[4] + w, EDGE)
	end
end
for _, deg in STAIRS8 do
	local a = rad(deg)
	stair(
		"gallery stairs",
		{ 92 * cos(a), 92 * sin(a) },
		{ cos(a), sin(a) },
		GALLERY,
		8,
		17,
		12,
		{ 92, 84, 80 },
		{ 76, 70, 70 },
		false
	)
end
for _, deg in DIAGONALS do
	local a = rad(deg)
	stair(
		"plaza stairs",
		{ 28 * cos(a), 28 * sin(a) },
		{ cos(a), sin(a) },
		PLAZA,
		16,
		25,
		14,
		{ 92, 84, 80 },
		{ 76, 70, 70 },
		false
	)
end
-- Two long flights through the open gap: gallery straight up to the promenade.
for _, deg in { 135, 315 } do
	local a = rad(deg)
	local tx, tz = -sin(a), cos(a)
	stair(
		"gap stairs",
		{ 71 * cos(a) - 36 * tx, 71 * sin(a) - 36 * tz },
		{ tx, tz },
		GALLERY,
		36,
		72,
		10,
		STONE2,
		EDGE,
		true
	)
	part(
		"Stairs",
		"gap landing",
		{ 18, 1.5, 9 },
		CF.lookAt(
			V.new(75 * cos(a) + 40 * tx, UP - 0.7, 75 * sin(a) + 40 * tz),
			V.new(75 * cos(a) + 50 * tx, UP - 0.7, 75 * sin(a) + 50 * tz)
		),
		EDGE,
		{}
	)
end
for _, deg in BRIDGES do
	local a = rad(deg)
	stair(
		"ring bridge",
		{ 84 * cos(a), 84 * sin(a) },
		{ -cos(a), -sin(a) },
		UP,
		8,
		23,
		14,
		STONE2,
		EDGE,
		true
	)
	stair(
		"terrace stairs",
		{ 154 * cos(a), 154 * sin(a) },
		{ -cos(a), -sin(a) },
		UP,
		12,
		24,
		14,
		STONE2,
		EDGE,
		false
	)
end

-- Buildings: dark below, pale and glazed above.
local LOOK = {
	pale = { { 206, 202, 192 }, { 70, 92, 104 } },
	warm = { { 196, 170, 138 }, { 74, 84, 92 } },
	glass = { { 128, 150, 162 }, { 52, 74, 88 } },
}
local LOW = { { 92, 84, 84 }, { 80, 82, 92 }, { 100, 84, 74 } }
local busy = {}
local function mark(face, at)
	busy[face .. "/" .. at] = true
end
for _, g in gates do
	mark(g.face, if WAY[g.face][1] ~= 0 then g.x else g.z)
end
for _, w in runs do
	mark(w.face, w.at)
end
for i, b in blocks do
	local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
	if b.bottom < UNDER then
		box("UnderBlocks", b.name, x0, -9, z0, x1, UNDER, z1, LOW[math.floor((i - 1) / 2) % 3 + 1])
	end
	if b.top > UP then
		local look = LOOK[b.look]
		box("UpperBlocks", b.name, x0, UNDER, z0, x1, b.top, z1, look[1])
		local out = 0.3 + i % 7 * 0.05
		for y = UP + 20 + i % 5 * 0.3, b.top - 9, 12 do
			box(
				"UpperGlass",
				"band",
				x0 - out,
				y,
				z0 - out,
				x1 + out,
				y + 6,
				z1 + out,
				look[2],
				{ material = "Glass", solid = false, shadow = false }
			)
		end
		box(
			"UpperBlocks",
			"cornice",
			x0 - 1,
			b.top - 2,
			z0 - 1,
			x1 + 1,
			b.top + 1,
			z1 + 1,
			EDGE,
			{ solid = false }
		)
		-- Shop fronts at eye height, only on faces that carry no gate and no wall run.
		for face, n in WAY do
			local at = if n[1] ~= 0 then (if n[1] > 0 then x1 else x0) else (if n[2] > 0 then z1 else z0)
			local from, to = if n[1] ~= 0 then z0 else x0, if n[1] ~= 0 then z1 else x1
			if not busy[face .. "/" .. at] and abs(at) < 436 then
				local fit = math.max(1, math.floor((to - from - 4) / 22))
				local each = (to - from - 4) / fit
				for k = 0, fit - 1 do
					local a, c = from + 2 + k * each + 2, from + 2 + (k + 1) * each - 2
					local px = at + n[1] * 2 + n[2] * 0
					local pz = at + n[2] * 2
					local mx = if n[1] ~= 0 then px else (a + c) / 2
					local mz = if n[1] ~= 0 then (a + c) / 2 else pz
					local seen = not hit(solidHigh, mx, mz, 0)
						and radius(mx, mz) > R_RIM
						and abs(mx) < 436
						and abs(mz) < 470
					for _, t in towers do
						if inside(t.box, mx, mz, 0) then
							seen = false
						end
					end
					if seen and c - a > 4 then
						local o = { material = "Glass", solid = false, shadow = false }
						local rgb = if k % 3 == 1 then { 236, 204, 150 } else { 96, 132, 146 }
						if n[1] ~= 0 then
							box("UpperGlass", "shop", at - 0.25, UP + 1, a, at + 0.25, UP + 11, c, rgb, o)
						else
							box("UpperGlass", "shop", a, UP + 1, at - 0.25, c, UP + 11, at + 0.25, rgb, o)
						end
					end
				end
			end
		end
	end
end

-- Four towers: closed base below, open lobby on the promenade, dark grooved shaft with stepped shoulders.
local DARK, DARK2, GOLD = { 58, 60, 68 }, { 42, 44, 52 }, { 214, 160, 74 }
local LOBBY = 54
for _, t in towers do
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local rects = { t.box }
	if t.notch then
		-- The corner that would stand on the promenade is cut off.
		local n = t.notch
		if n[1] == x0 then
			rects = { { n[3], z0, x1, z1 }, { x0, z0, n[3], n[2] } }
		else
			rects = { { x0, z0, n[1], z1 }, { n[1], n[4], x1, z1 } }
		end
	end
	for _, q in rects do
		box("UnderBlocks", t.name, q[1], -9, q[2], q[3], UNDER, q[4], { 50, 50, 58 })
		box(
			"Towers",
			t.name .. " shaft",
			q[1],
			LOBBY,
			q[2],
			q[3],
			t.top - 90,
			q[4],
			DARK,
			{ material = "Metal" }
		)
	end
	-- Lobby: wall-run side and gate side closed, core in the middle, columns on the open sides.
	box(
		"Towers",
		"lobby core",
		cx - 28,
		UP - 0.5,
		cz - 22,
		cx + 28,
		LOBBY,
		cz + 22,
		{ 176, 150, 116 },
		{ material = "WoodPlanks" }
	)
	local wallX = if t.wall == "+x" then x1 - 3 else x0
	local wz0, wz1 = z0, z1
	if t.notch then
		if t.notch[2] == z0 then
			wz0 = t.notch[4]
		else
			wz1 = t.notch[2]
		end
	end
	box("Towers", "lobby wall", wallX, UP - 0.5, wz0, wallX + 3, LOBBY, wz1, EDGE)
	local other = if t.wall == "+x" then x0 else x1 - 3
	box(
		"Towers",
		"gate wall",
		other,
		UP - 0.5,
		if cz < 0 then z0 else cz - 40,
		other + 3,
		LOBBY,
		if cz < 0 then cz + 40 else z1,
		EDGE
	)
	-- The street side is a wall with one door, in line with the core.
	local back = if cz < 0 then z0 else z1 - 3
	box("Towers", "street wall", x0 + 3, UP - 0.5, back, cx - 11, LOBBY, back + 3, EDGE)
	box("Towers", "street wall", cx + 11, UP - 0.5, back, x1 - 3, LOBBY, back + 3, EDGE)
	box("Towers", "street door head", cx - 11, UP + 14, back, cx + 11, LOBBY, back + 3, EDGE)
	do
		local z = if cz < 0 then z1 - 3 else z0 + 3
		for x = x0 + 10, x1 - 10, (x1 - x0 - 20) / 3 do
			local cut = t.notch and inside(t.notch, x, z, 3)
			if not cut then
				box("Towers", "lobby column", x - 2, UP - 0.5, z - 2, x + 2, LOBBY, z + 2, EDGE)
			end
		end
	end
	local main = rects[1]
	local mx, mz, hx, hz =
		(main[1] + main[3]) / 2, (main[2] + main[4]) / 2, (main[3] - main[1]) / 2, (main[4] - main[2]) / 2
	for i, s in { { 8, t.top - 90, t.top - 45 }, { 18, t.top - 45, t.top - 15 }, { 30, t.top - 15, t.top } } do
		box(
			"Towers",
			t.name .. " shoulder",
			mx - hx + s[1],
			s[2],
			mz - hz + s[1],
			mx + hx - s[1],
			s[3],
			mz + hz - s[1],
			if i == 2 then DARK2 else DARK,
			{ material = "Metal" }
		)
	end
	for i = -2, 2 do
		box(
			"Towers",
			"groove",
			mx + i * hx * 0.36 - 3,
			LOBBY + 6,
			mz - hz - 1.5,
			mx + i * hx * 0.36 + 3,
			t.top - 90 - abs(i) * 14,
			mz + hz + 1.5,
			DARK2,
			{ material = "Metal", solid = false }
		)
		box(
			"Towers",
			"groove",
			mx - hx - 1.5,
			LOBBY + 6,
			mz + i * hz * 0.36 - 3,
			mx + hx + 1.5,
			t.top - 93 - abs(i) * 14,
			mz + i * hz * 0.36 + 3,
			DARK2,
			{ material = "Metal", solid = false }
		)
	end
	for _, y in { LOBBY + 1, t.top - 48 } do
		local g = if y > 100 then 8 else 0
		box(
			"Towers",
			"gold line",
			mx - hx + g - 0.6,
			y,
			mz - hz + g - 0.6,
			mx + hx - g + 0.6,
			y + 2,
			mz + hz - g + 0.6,
			GOLD,
			{ material = "Neon", solid = false, shadow = false }
		)
	end
	box(
		"Towers",
		"mast",
		mx - 1.5,
		t.top,
		mz - 1.5,
		mx + 1.5,
		t.top + 50,
		mz + 1.5,
		DARK2,
		{ material = "Metal", solid = false }
	)
	label(t.name, cx, t.top + 66, cz, 24, { 250, 250, 255 }, 1800)
end

-- Bases: two storeys with two doors on each level. A lobby wall hides the spawn room.
for _, s in { -1, 1 } do
	local team = if s < 0 then { 60, 140, 220 } else { 230, 110, 60 }
	local function b(name, x0, y0, z0, x1, y1, z1, rgb, o)
		return box("Bases", name, x0, y0, math.min(s * z0, s * z1), x1, y1, math.max(s * z0, s * z1), rgb, o)
	end
	for _, l in { { 0, UNDER, { 74, 72, 78 } }, { UP, 50, STONE } } do
		b("front", -44, l[1], 372, 44, l[2], 375, l[3])
		for _, q in { -1, 1 } do
			b("front", math.min(q * 64, q * 70), l[1], 372, math.max(q * 64, q * 70), l[2], 375, l[3])
			b(
				"door head",
				math.min(q * 44, q * 64),
				l[1] + 14,
				372,
				math.max(q * 44, q * 64),
				l[2],
				375,
				team
			)
			b("side", math.min(q * 67, q * 70), l[1], 375, math.max(q * 67, q * 70), l[2], 398, l[3])
		end
		b("lobby wall", -52, l[1], 404, 52, l[2], 407, l[3])
	end
	b("roof", -70, 50, 372, 70, 53, 480, EDGE)
	b("team band", -70.4, 54, 371.6, 70.4, 57, 390, team, { material = "SmoothPlastic" })
	b("back", -70, -9, 474, 70, 50, 480, STONE2)
	for _, x in { -30, -10, 10, 30 } do
		local p = b(
			if s < 0 then "North spawn" else "South spawn",
			x - 3,
			UP,
			452,
			x + 3,
			UP + 0.4,
			458,
			team,
			{ class = "SpawnLocation", material = "SmoothPlastic", solid = false }
		)
		p.Neutral, p.Duration = true, 0
	end
	for _, x in { -40, 40 } do
		light(
			b("ceiling lamp", x - 4, 49.4, 438, x + 4, 50, 442, { 220, 214, 200 }, GLOW),
			{ 255, 244, 226 },
			50,
			1.2
		)
		light(b("ceiling lamp", x - 4, 24.4, 440, x + 4, UNDER, 444, { 190, 120, 60 }, GLOW), WARM, 50, 1.4)
	end
end

-- The column in the middle and the hologram above it. Own motif: three nested open cubes in a ring of small ones.
box("Column", "column", -12, PLAZA, -12, 12, 58, 12, { 92, 94, 104 }, { material = "Metal" })
box("Column", "projector", -7, 58, -7, 7, 61, 7, DARK2, { material = "Metal" })
box("Column", "projector glow", -5, 61, -5, 5, 61.6, 5, { 60, 170, 190 }, GLOW)
local HOLO = V.new(0, 122, 0)
for i, h in { { 26, 1.6, { 60, 190, 214 } }, { 16, 1.3, { 236, 176, 84 } }, { 8, 1.1, { 214, 240, 246 } } } do
	local cf = CF.new(HOLO.X, HOLO.Y, HOLO.Z) * CF.Angles(rad(35 + i * 20), rad(i * 27), rad(45 - i * 8))
	local e, w = h[1] / 1.2, h[2]
	local o = { material = "Neon", clear = 0.2, solid = false, shadow = false }
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			part("Hologram", "cube", { 2 * e - w, w, w }, cf * CF.new(0, a * e, b * e), h[3], o)
			part("Hologram", "cube", { w, 2 * e + w, w }, cf * CF.new(a * e, 0, b * e), h[3], o)
			part("Hologram", "cube", { w, w, 2 * e - w }, cf * CF.new(a * e, b * e, 0), h[3], o)
		end
	end
end
for i = 0, 29 do
	local a = rad(i * 12)
	local w = 1.4 + (i % 3) * 0.8
	part(
		"Hologram",
		"orbit",
		{ w, w, w },
		CF.new(44 * cos(a), HOLO.Y + 10 * sin(a), 44 * sin(a)) * CF.Angles(0, -a, 0),
		if i % 5 == 0 then { 236, 176, 84 } else { 60, 190, 214 },
		{ material = "Neon", clear = 0.2, solid = false, shadow = false }
	)
end
part(
	"Hologram",
	"beam",
	{ 34, 9, 9 },
	CF.new(0, 79, 0) * CF.Angles(0, 0, rad(90)),
	{ 120, 214, 230 },
	{ material = "Neon", clear = 0.93, solid = false, shadow = false }
)

-- Portal gate: heavy pale frame, stepped recess, clean panel, thin light line, number with the way to its twin.
local function gate(g, y, upper)
	local n = WAY[g.face]
	local function at(along, height, depth)
		return CF.new(
			g.x + n[1] * depth + abs(n[2]) * along,
			y + height,
			g.z + n[2] * depth + abs(n[1]) * along
		)
	end
	local function piece(name, along, height, depth0, depth1, w, h, rgb, o)
		local size = if n[1] ~= 0 then { depth1 - depth0, h, w } else { w, h, depth1 - depth0 }
		return part("PortalGates", name, size, at(along, height, (depth0 + depth1) / 2), rgb, o)
	end
	for _, s in { -1, 1 } do
		piece("frame", s * 9.5, 8, 0, 3, 3, 16, EDGE, {})
		piece("step", s * 7.5, 6.5, 0, 1.6, 1, 13, { 150, 152, 158 }, { material = "Metal" })
		piece("light line", s * 7.9, 6.4, 1.6, 1.8, 0.25, 12.4, { 190, 220, 224 }, GLOW)
	end
	local head = piece("frame", 0, 14.5, 0, 3, 16, 3, EDGE, {})
	piece("step", 0, 12.75, 0, 1.6, 14, 0.5, { 150, 152, 158 }, { material = "Metal" })
	piece("light line", 0, 12.8, 1.6, 1.8, 15.6, 0.25, { 190, 220, 224 }, GLOW)
	local p = piece(
		"Panel " .. g.number .. (if upper then " upper" else " lower"),
		0,
		6.25,
		0,
		0.4,
		14,
		12.5,
		{ 126, 142, 152 },
		{ material = "SmoothPlastic", shadow = false }
	)
	p:AddTag("PortalSurface")
	-- The tag the portal code reads. Its rays ignore parts without collision, so the panel collides.
	p:AddTag("PortalWall")
	p:SetAttribute("Width", 14)
	p:SetAttribute("Height", 12)
	p:SetAttribute("Height", 12.5)
	p:SetAttribute("Front", V.new(n[1], 0, n[2]))
	p:SetAttribute("Pair", g.number)
	p:SetAttribute("Moving", false)
	p:SetAttribute("Level", if upper then "upper" else "under")
	local gui = I.new("SurfaceGui")
	gui.Face = r.Enum.NormalId[FACE[g.face]]
	gui.CanvasSize = r.Vector2.new(640, 120)
	gui.LightInfluence = if upper then 1 else 0
	text(
		gui,
		g.number .. (if upper then " ▼" else " ▲"),
		if upper then { 40, 44, 52 } else { 240, 236, 226 }
	)
	gui.Parent = head
	if not upper then
		head.Color = C.fromRGB(150, 148, 144)
		light(p, WORK, 30, 1.1)
	end
end
for _, g in gates do
	gate(g, g.upper, true)
	gate(g, g.lower, false)
end
local function gateZone(x, z, m)
	for _, g in gates do
		local n = WAY[g.face]
		local out, along = (x - g.x) * n[1] + (z - g.z) * n[2], abs((x - g.x) * n[2]) + abs((z - g.z) * n[1])
		if out > -2 and out < 18 + m and along < 11 + m then
			return true
		end
	end
	return false
end

-- Wall runs on both levels: two thin lines.
for i, w in runs do
	for _, y in { 4, 11, UP + 4, UP + 11 } do
		local a, b = math.min(w.from, w.to), math.max(w.from, w.to)
		local o = { material = "Neon", solid = false, shadow = false }
		local p = if WAY[w.face][1] ~= 0
			then box("WallRuns", `W{i}`, w.at - 0.15, y, a, w.at + 0.15, y + 0.4, b, { 196, 140, 40 }, o)
			else box("WallRuns", `W{i}`, a, y, w.at - 0.15, b, y + 0.4, w.at + 0.15, { 196, 140, 40 }, o)
	end
	-- A marker of the run: flat, flush, invisible, and not solid. The building behind takes the wall run, shots and
	-- portals. A solid marker would take a portal itself and leave that building closed behind it.
	local a, b = math.min(w.from, w.to), math.max(w.from, w.to)
	local n = WAY[w.face]
	for level, y0 in { under = 1, upper = UP + 1 } do
		local at = w.at + (n[1] + n[2]) * 0.1
		local o = { clear = 1, solid = false, shadow = false }
		local p = if n[1] ~= 0
			then box("WallRuns", `Run {i} {level}`, at - 0.1, y0, a, at + 0.1, y0 + 12, b, EDGE, o)
			else box("WallRuns", `Run {i} {level}`, a, y0, at - 0.1, b, y0 + 12, at + 0.1, EDGE, o)
		p:AddTag("WallRun")
		p:SetAttribute("Front", V.new(n[1], 0, n[2]))
		p:SetAttribute("Level", level)
	end
end
local function runZone(x, z, m)
	for _, w in runs do
		local n = WAY[w.face]
		local out = if n[1] ~= 0 then (x - w.at) * n[1] else (z - w.at) * n[2]
		local along = if n[1] ~= 0 then z else x
		if
			out > -1
			and out < 4 + m
			and along > math.min(w.from, w.to) - m
			and along < math.max(w.from, w.to) + m
		then
			return true
		end
	end
	return false
end

-- Columns that carry the upper city, on a grid. Each third one has a work light.
local function lowerFree(x, z, m)
	if
		hit(solidLow, x, z, m)
		or hit(wells, x, z, m + 4)
		or around(rift, x, z, m)
		or around(rampHole, x, z, m + 2)
		or gateZone(x, z, m)
		or runZone(x, z, m)
	then
		return false
	end
	return abs(x) < 434 - m and not (abs(x) < 72 and abs(z) > 366 - m)
end
local lamps = 0
local function column(x, y0, z, half, top)
	box("Columns", "column", x - half, y0, z - half, x + half, top, z + half, { 84, 80, 80 })
	return x, z
end
local function workLight(x, y, z, half, rgb)
	lamps += 1
	local w = half + 0.3
	lampLight(
		box(
			"Glow",
			"work light",
			x - w,
			y,
			z - w,
			x + w,
			y + 0.6,
			z + w,
			{ rgb[1] * 0.75, rgb[2] * 0.7, rgb[3] * 0.65 },
			GLOW
		),
		rgb,
		2.3
	)
end
for i = 0, 15 do
	local a = rad(i * 22.5 + 11.25)
	local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
	column(x, GALLERY, z, 3, UNDER)
	if i % 2 == 0 then
		workLight(x, 3, z, 3, WARM)
	end
	x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
	column(x, PLAZA, z, 2, GALLERY - 2)
	column(x, GALLERY, z, 2, RING - 2)
	if i % 2 == 1 then
		workLight(x, -13, z, 2, if i % 4 == 1 then RED else WARM)
	end
end
local grid = {}
for i = -10, 10 do
	for j = -9, 9 do
		local x, z = i * 42, j * 42 + (if i % 2 == 0 then 0 else 14) * (if i > 0 then 1 else -1)
		if radius(x, z) > 162 and lowerFree(x, z, 8) and court(x, z) > 20 then
			table.insert(grid, { x, z })
		end
	end
end
for i, g in grid do
	column(g[1], 0, g[2], 3, UNDER)
	workLight(g[1], 9, g[2], 3, if i % 5 == 0 then RED elseif i % 7 == 0 then WORK else WARM)
end
for _, s in { -1, 1 } do
	light(box("Glow", "tunnel lamp", s * 98, -10.6, -2, s * 102, -10, 2, { 180, 60, 36 }, GLOW), RED, 40, 2)
	light(
		box("Glow", "tunnel lamp", s * 135, -10.6, s * 6, s * 139, -10, s * 10, { 190, 120, 60 }, GLOW),
		WARM,
		40,
		2
	)
	light(
		box("Glow", "tunnel lamp", s * 182, -10.6, s * 14, s * 186, -10, s * 18, { 190, 120, 60 }, GLOW),
		WARM,
		40,
		2
	)
end

-- Lamps on the walls of the under layer, wherever the grid has left a dark stretch.
local lit = {}
for _, g in grid do
	table.insert(lit, g)
end
for _, b in blocks do
	if b.bottom < UNDER then
		for face, n in WAY do
			local q = b.box
			local from, to = if n[1] ~= 0 then q[2] else q[1], if n[1] ~= 0 then q[4] else q[3]
			for at = from + 12, to - 12, 24 do
				local x = if n[1] > 0 then q[3] elseif n[1] < 0 then q[1] else at
				local z = if n[2] > 0 then q[4] elseif n[2] < 0 then q[2] else at
				local dark = not hit(solidLow, x + n[1] * 5, z + n[2] * 5, 0)
					and not gateZone(x + n[1], z + n[2], 0)
					and not runZone(x + n[1], z + n[2], 3)
					and abs(x) < 430
					and abs(z) < 420
					and not (abs(x) < 72 and abs(z) > 366)
				for _, l in lit do
					if (l[1] - x) ^ 2 + (l[2] - z) ^ 2 < 32 ^ 2 then
						dark = false
					end
				end
				if dark then
					table.insert(lit, { x, z })
					local rgb = if #lit % 4 == 0 then WORK else WARM
					local lx, lz, hx, hz =
						x + n[1] * 0.8, z + n[2] * 0.8, 0.8 + abs(n[2]) * 1.7, 0.8 + abs(n[1]) * 1.7
					local lamp = box(
						"Glow",
						"wall lamp",
						lx - hx,
						8.4,
						lz - hz,
						lx + hx,
						9.2,
						lz + hz,
						{ rgb[1] * 0.75, rgb[2] * 0.7, rgb[3] * 0.65 },
						GLOW
					)
					lampLight(lamp, rgb, 2.3)
				end
			end
		end
	end
end

for i = 0, 15 do
	local a = rad(math.floor(i / 4) * 90 + ({ -11, -4, 4, 11 })[i % 4 + 1])
	local out = i % 2 == 0
	local d = if out then R_T1 + 1 else R_T0 - 1
	local lamp = part(
		"Glow",
		"core lamp",
		{ 2, 0.8, 5 },
		CF.new(d * cos(a), 9, d * sin(a)) * CF.Angles(0, -a, 0),
		{ 190, 124, 68 },
		GLOW
	)
	lampLight(lamp, WARM, 2.2)
end

-- Pipes under the ceiling along the old walls, and neon signs with a board and strokes.
for i, b in blocks do
	if b.bottom < UNDER and b.box[4] - b.box[2] > 40 and abs(b.box[1]) < 330 and abs(b.box[3]) < 330 then
		for _, x in { b.box[1] - 1.8, b.box[3] + 0.2 } do
			box(
				"Pipes",
				"pipe",
				x,
				UNDER - 2.4,
				b.box[2] + 1,
				x + 1.6,
				UNDER - 0.8,
				b.box[4] - 1,
				if i % 4 < 2 then { 112, 66, 48 } else { 70, 78, 84 },
				{ material = "Metal", solid = false }
			)
		end
	end
end
for i, s in signs do
	local n = WAY[s.face]
	local function piece(along, y, d0, d1, w, h, rgb, o)
		local size = if n[1] ~= 0 then { d1 - d0, h, w } else { w, h, d1 - d0 }
		local d = (d0 + d1) / 2
		return part(
			"Signs",
			"sign",
			size,
			CF.new(s.at[1] + n[1] * d + abs(n[2]) * along, y, s.at[2] + n[2] * d + abs(n[1]) * along),
			rgb,
			o
		)
	end
	light(
		piece(0, 16.5, 0, 0.8, 13, 8, { 26, 26, 32 }, DECOR),
		{ math.min(255, s.rgb[1] * 1.4), math.min(255, s.rgb[2] * 1.4), math.min(255, s.rgb[3] * 1.4) },
		32,
		2.4
	)
	piece(-3, 18.6, 0.8, 1.1, 5, 0.8, s.rgb, GLOW)
	piece(2 - i % 3, 16.4, 0.8, 1.1, 8, 0.8, s.rgb, GLOW)
	piece(-4.5, 14.4, 0.8, 1.1, 2, 0.8, s.rgb, GLOW)
	piece(4.8, 17.5, 0.8, 1.1, 0.8, 4, s.rgb, GLOW)
end

-- Trees in planters and people on the promenade.
local function upperFree(x, z, m)
	if
		hit(solidHigh, x, z, m)
		or hit(wells, x, z, m + 4)
		or gateZone(x, z, m)
		or runZone(x, z, m)
		or court(x, z) < 34 + m
	then
		return false
	end
	for _, t in towers do
		if inside(t.box, x, z, m) then
			return false
		end
	end
	return abs(x) < 434 - m and not (abs(x) < 72 and abs(z) > 366 - m)
end
local trees = 0
local function tree(x, y, z, small)
	trees += 1
	local w = if small then 2 else 3.5
	box("Green", "planter", x - w, y, z - w, x + w, y + 1.6, z + w, EDGE)
	box(
		"Green",
		"trunk",
		x - 0.6,
		y + 1.6,
		z - 0.6,
		x + 0.6,
		y + 9,
		z + 0.6,
		{ 104, 78, 56 },
		{ solid = false }
	)
	local g = 4 + trees % 3 * 0.5
	box(
		"Green",
		"leaves",
		x - g,
		y + 9,
		z - g,
		x + g,
		y + 12.5,
		z + g,
		GREEN,
		{ material = "Grass", solid = false }
	)
	box(
		"Green",
		"leaves",
		x - g + 1.5,
		y + 12.5,
		z - g + 1.5,
		x + g - 1.5,
		y + 15.5,
		z + g - 1.5,
		{ 96, 146, 76 },
		{ material = "Grass", solid = false }
	)
end
for i = 0, 15 do
	local a = rad(i * 22.5 + 11.25)
	tree(102 * cos(a), UP, 102 * sin(a), false)
	if i % 2 == 1 then
		tree(55 * cos(a), RING, 55 * sin(a), true)
	end
end
for _, a in BRIDGES do
	for _, o in { -19, -10, 10, 19 } do
		tree(122 * cos(rad(a + o)), TERRACE, 122 * sin(rad(a + o)), false)
	end
end
for _, g in grid do
	if upperFree(g[1], g[2], 7) and radius(g[1], g[2]) > 168 then
		tree(g[1], UP, g[2], false)
	end
end
local rng, people = 7, 0
local function random()
	rng = (rng * 16807) % 2147483647
	return rng / 2147483647
end
local COATS = {
	{ 236, 226, 206 },
	{ 150, 184, 206 },
	{ 226, 178, 150 },
	{ 176, 200, 160 },
	{ 232, 206, 120 },
	{ 200, 204, 212 },
}
local SKIN = { { 236, 196, 160 }, { 190, 138, 104 }, { 120, 84, 62 } }
local function person(x, y, z)
	people += 1
	local cf = CF.new(x, y, z) * CF.Angles(0, random() * 6.28, 0)
	local coat = COATS[people % #COATS + 1]
	local function b(w, h, d, py, rgb)
		part(
			"People",
			"person_greybox",
			{ w, h, d },
			cf * CF.new(0, py, 0),
			rgb,
			{ material = "SmoothPlastic", solid = false }
		)
	end
	b(1.2, 2, 0.8, 1, { 92, 98, 112 })
	b(1.6, 1.8, 0.9, 2.9, coat)
	b(1, 1, 1, 4.3, SKIN[people % 3 + 1])
	b(1.1, 0.35, 1.1, 4.95, { 64, 48, 40 })
end
local tries = 0
while people < 90 and tries < 4000 do
	tries += 1
	local x, z = (random() - 0.5) * 860, (random() - 0.5) * 720
	local d = radius(x, z)
	if d > 90 and d < 110 or d > 160 and upperFree(x, z, 5) and not hit(wells, x, z, 5) then
		person(x, UP, z)
		if random() > 0.5 then
			person(x + 1.8, UP, z + 1.2)
		end
	end
end
for i = 0, 11 do
	local a = rad(i * 30 + 9)
	person(56 * cos(a), RING, 56 * sin(a))
	person(126 * cos(rad(i * 90 + 6)), TERRACE, 126 * sin(rad(i * 90 + 6 + i // 4 * 3)))
end

-- Objectives: B on the plaza floor, A and C on the courts above, open to the street below.
local MARK = { 226, 170, 40 }
for name, o in { A = { -384, UP, 28 }, B = { 0, PLAZA, 48 }, C = { 384, UP, 28 } } do
	for i = 0, 47 do
		local a = rad(i * 7.5)
		part(
			"Objectives",
			name,
			{ 0.8, 0.4, o[3] * 0.1 },
			CF.new(o[1] + o[3] * cos(a), o[2] + 0.2, o[3] * sin(a)) * CF.Angles(0, -a, 0),
			MARK,
			GLOW
		)
	end
	label(name, o[1], if name == "B" then 84 else UP + 40, 0, 18, { 255, 206, 70 }, 1400)
end
for _, s in { -1, 1 } do
	for i = 0, 23 do
		local a = rad(i * 15)
		part(
			"Edges",
			"court opening",
			{ 2.5, 4.2 + (i % 2) * 0.05, 3.5 },
			CF.new(s * 384 + 11.6 * cos(a), UP - 1.2 + (i % 2) * 0.025, 11.6 * sin(a)) * CF.Angles(0, -a, 0),
			EDGE,
			{}
		)
	end
end

-- Shuttles stand still here. The thin lines show their routes.
local TEAL = { 36, 150, 150 }
local LOOP, LOOP_Y, CROSS_Y = 70, 58, 74
for i = 0, 35 do
	local a = rad(i * 10)
	part(
		"ShuttleRoutes",
		"loop",
		{ 0.4, 0.4, 7 },
		CF.new(LOOP * cos(a), LOOP_Y + 3, LOOP * sin(a)) * CF.Angles(0, -a, 0),
		TEAL,
		GLOW
	)
end
for _, z in { -30, 30 } do
	box("ShuttleRoutes", "cross", -312, CROSS_Y + 3, z - 0.2, 312, CROSS_Y + 3.4, z + 0.2, TEAL, GLOW)
end
local function shuttle(name, x, y, z, alongX, pair)
	local long, wide = 26, 16
	local hx, hz = if alongX then long / 2 else wide / 2, if alongX then wide / 2 else long / 2
	box("Shuttles", name, x - hx, y, z - hz, x + hx, y + 5, z + hz, { 226, 120, 60 }, { material = "Metal" })
	box(
		"Shuttles",
		name,
		x - hx + 3,
		y + 5,
		z - hz + 3,
		x + hx - 3,
		y + 7,
		z + hz - 3,
		{ 60, 66, 80 },
		{ material = "Metal" }
	)
	box("Shuttles", name .. " frame", x - 8, y - 0.6, z - 8, x + 8, y, z + 8, EDGE, {})
	local p = box(
		"Shuttles",
		"Panel under " .. name,
		x - 7,
		y - 0.9,
		z - 7,
		x + 7,
		y - 0.6,
		z + 7,
		{ 126, 142, 152 },
		{ material = "SmoothPlastic", solid = false, shadow = false }
	)
	p.CanQuery = true
	p:AddTag("PortalSurface")
	p:SetAttribute("Width", 14)
	p:SetAttribute("Height", 14)
	p:SetAttribute("Front", V.new(0, -1, 0))
	p:SetAttribute("Pair", pair)
	p:SetAttribute("Moving", true)
end
-- Turn twins share a pair number, like the gates. An assumption: the portals lane decides what a pair means.
shuttle("loop east", LOOP, LOOP_Y, 0, false, 13)
shuttle("loop west", -LOOP, LOOP_Y, 0, false, 13)
shuttle("cross north", -200, CROSS_Y, -30, true, 14)
shuttle("cross south", 200, CROSS_Y, 30, true, 14)

-- Far city around the map.
for i = 0, 35 do
	local a = rad(i * 10 + (i % 3) * 2)
	local d = 640 + (i % 4) * 60
	local w, h = 46 + (i * 17) % 50, 110 + (i * 53) % 230
	local x, z = d * cos(a), d * 1.05 * sin(a)
	local rgb = ({ { 176, 180, 182 }, { 120, 134, 146 }, { 186, 166, 142 }, { 84, 90, 102 } })[i % 4 + 1]
	box(
		"Beyond",
		"far tower",
		x - w / 2,
		-124,
		z - w / 2,
		x + w / 2,
		h,
		z + w / 2,
		rgb,
		{ solid = false, shadow = false }
	)
	for y = 40, h - 20, 40 do
		box(
			"Beyond",
			"far band",
			x - w / 2 - 0.5,
			y,
			z - w / 2 - 0.5,
			x + w / 2 + 0.5,
			y + 14,
			z + w / 2 + 0.5,
			{ 72, 92, 106 },
			{ material = "Glass", solid = false, shadow = false }
		)
	end
end

-- Free space in front of every portal surface, measured on the finished map.
local solids = Geometry.collect(root, function(p)
	return p.CanCollide
end)
for _, item in root:GetDescendants() do
	if item:IsA("BasePart") and item:HasTag("PortalSurface") then
		item:SetAttribute("ClearDepth", Geometry.clearDepth(solids, item, 60))
	end
end

fs.writeFile(output, r.serializeModel({ root }))
print(
	`GREYBOX {output}: {count} parts, {lights} lights, {trees} trees, {people} people, {open} of {panes} panes open, {#grid} street columns`
)
for name, f in folders do
	print(name, #f:GetChildren())
end
