--!strict
-- SKETCH TOOL. Builds a block layout of the city's buildings beside the real map: never touches assets/.
-- Usage: lune run city-mass <layout> [--place]   (layouts: tools/city-mass/layouts.luau)
-- Writes build/mass/<layout>.csv for tools/city-mass/render.py, and with --place also build/city-mass-<layout>.rbxl.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Curved = require("../tools/city-mass/curved")
local Curves = require("../tools/city-mass/curves")
local Draw = require("../tools/city-mass/draw")
local Layouts = require("../tools/city-mass/layouts")
local Plan = require("../tools/city/layout")

local name = process.args[1] or "now"
local curved = Curved[name]
local layout: any = Layouts[name]
if curved then
	-- The curved versions take the present plaza and the under layer from layout 2.
	layout = {
		title = curved.title,
		drop = Layouts["2"].drop,
		keep = 111,
		half = { curved.edge, curved.edge },
		bases = curved.bases,
		marks = curved.marks,
		masses = {},
		dummies = Layouts.now.dummies,
	}
end
assert(layout, `no layout "{name}"`)

local city = roblox.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1] :: any
local total, left = 0, 0
local dropped: { [string]: boolean } = {}
for _, n in layout.drop do
	dropped[n] = true
end
for _, item in city:GetDescendants() do
	if not item:IsA("BasePart") then
		continue
	end
	total += 1
	local gone = false
	local up = item.Parent
	while up and up ~= city do
		gone = gone or dropped[up.Name]
		up = up.Parent
	end
	local at = item.CFrame.Position
	if dropped["*"] and at.Y > 26 and math.sqrt(at.X ^ 2 + at.Z ^ 2) > (layout.keep or 134) then
		gone = true
	end
	if gone then
		item:Destroy()
	else
		left += 1
	end
end

local model = roblox.Instance.new("Model") :: any
model.Name = "MassSketch"
local d = Draw.new(model)
local function turn(r: { number }): { number }
	return { -r[3], -r[4], -r[1], -r[2] }
end
local seed = 0
local function mass(m: Draw.Mass)
	seed += 1
	d.mass(m, seed)
end
for _, m in layout.masses do
	mass(m)
end
for _, m in layout.turned or {} do
	mass(m)
	mass({ rect = turn(m.rect), y0 = m.y0, y1 = m.y1, style = m.style, tone = m.tone, legs = m.legs })
end
for _, h in layout.halls or {} do
	d.hall(h)
end
for _, h in layout.turnedHalls or {} do
	d.hall(h)
	local other = table.clone(h)
	other.rect = turn(h.rect)
	other.atrium = h.atrium and turn(h.atrium)
	d.hall(other)
end
-- A building to fight through: up to three floors, and a mass above it that may hang over the street.
local fought: { any } = {}
local function building(b: Layouts.Building, r: { number }, up: Layouts.Upper?)
	local w, l = r[3] - r[1], r[4] - r[2]
	local cx, cz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local floors, top = b.floors or { 28, 42, 56 }, b.top or 70
	table.insert(fought, { rect = r, floors = floors, top = top })
	local ax, az = b.hole and b.hole[1] or w * 0.42, b.hole and b.hole[2] or l * 0.34
	d.hall({
		rect = r,
		floors = floors,
		top = top,
		atrium = { cx - ax / 2, cz - az / 2, cx + ax / 2, cz + az / 2 },
		bridges = b.bridges or (if w > 90 then { 42, 56 } else nil),
		tone = if up then up.tone else "slate",
		ramps = b.ramps,
	})
	if up then
		local o = up.over or { 0, 0, 0, 0 }
		mass({
			rect = { r[1] - o[1], r[2] - o[2], r[3] + o[3], r[4] + o[4] },
			y0 = top + 3,
			y1 = up.top,
			style = up.style,
			tone = up.tone,
		})
	end
end
for _, b in layout.buildings or {} do
	building(b, b.rect, b.up)
	building(b, turn(b.rect), b.twin or b.up)
end

-- Upper ground outside the round plaza, in strips, and the streets on it: dark, with thin painted edges.
if layout.ground then
	local hx, hz, r = layout.half[1], layout.half[2], 109
	local PAVE, STREET, PAINT = { 146, 142, 134 }, { 84, 86, 92 }, { 196, 160, 84 }
	d.box("ground", -hx, 25, -hz, hx, 27.9, -r, PAVE)
	d.box("ground", -hx, 25, r, hx, 27.9, hz, PAVE)
	for z = -r, r - 4, 4 do
		local x = math.sqrt(math.max(0, r * r - (math.max(math.abs(z), math.abs(z + 4)) - 4) ^ 2))
		d.box("ground", -hx, 25, z, -x, 27.9, math.min(z + 4, r), PAVE)
		d.box("ground", x, 25, z, hx, 27.9, math.min(z + 4, r), PAVE)
	end
	for _, given in layout.ground do
		for _, s in { given, turn(given) } do
			d.box("street", s[1], 27.8, s[2], s[3], 28, s[4], STREET)
			if s[3] - s[1] > s[4] - s[2] then
				d.box("paint", s[1], 28, s[2] + 3, s[3], 28.05, s[2] + 3.8, PAINT)
				d.box("paint", s[1], 28, s[4] - 3.8, s[3], 28.05, s[4] - 3, PAINT)
			else
				d.box("paint", s[1] + 3, 28, s[2], s[1] + 3.8, 28.05, s[4], PAINT)
				d.box("paint", s[3] - 3.8, 28, s[2], s[3] - 3, 28.05, s[4], PAINT)
			end
		end
	end
	-- The two bases: a deep porch under a mass, with a band in the team's colour.
	for i, b in layout.bases do
		local s = if i == 1 then 1 else -1
		local r0 = { -72, b[3] - 40, 72, b[3] + 40 }
		mass({ rect = r0, y0 = 60, y1 = 190, style = "frame", tone = "slate", legs = true })
		local z = b[3] + s * 40.5
		d.box(
			"team band",
			-60,
			52,
			z - 1,
			60,
			58,
			z + 1,
			if i == 1 then { 62, 118, 180 } else { 190, 104, 58 }
		)
	end
end
-- The city between the streets: every cell is two or three masses of different height, side by side. Cells named in
-- `open` have three floors to fight on at their foot.
if layout.grid then
	local styles = { "band", "slab", "step", "frame", "slab", "band", "step" }
	local tones = { "sand", "coal", "pale", "slate", "teal", "rust", "slate", "pale", "coal" }
	local n = 0
	for i, x in layout.grid.xs do
		for j, z in layout.grid.zs do
			local key = `{i},{j}`
			if table.find(layout.grid.skip or {}, key) then
				continue
			end
			local open = table.find(layout.grid.open or {}, key) ~= nil
			for half = 1, 2 do
				local cell = { x[1], z[1], x[2], z[2] }
				if half == 2 then
					cell = turn(cell)
				end
				local foot = 28
				if open then
					building({ rect = cell }, cell, nil)
					foot = 73
				end
				local w, l = cell[3] - cell[1], cell[4] - cell[2]
				local parts = if math.max(w, l) > 150 then 3 else 2
				local axis = if w > l then 1 else 2
				local at = cell[axis]
				for k = 1, parts do
					n += 1
					local q, q2 = (n * 0.618) % 1, (n * 0.4142) % 1
					local long = (cell[axis + 2] - cell[axis])
						/ parts
						* (if parts == 2 and k == 1 then 0.8 + q2 * 0.4 else 1)
					local stop = if k == parts then cell[axis + 2] else at + long
					local r = table.clone(cell)
					r[axis], r[axis + 2] = at, stop
					at = stop
					local cx, cz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
					local top = layout.grid.low + q * (layout.grid.high - layout.grid.low)
					-- Lower in the west, so that the low sun gets in; higher in the east, where it lands.
					if cx < -150 and math.abs(cz) < 230 then
						top = math.min(top, 110 + q * 60)
					elseif cx > 150 then
						top += 50
					end
					mass({
						rect = r,
						y0 = foot,
						y1 = top,
						style = styles[(n * 3) % #styles + 1],
						tone = tones[(n * 4) % #tones + 1],
					})
				end
			end
		end
	end
end
for _, k in layout.decks or {} do
	d.deck(k[1], k[2], k[3], k[4], k[5])
	d.deck(-k[3], -k[4], -k[1], -k[2], k[5])
end
for _, p in layout.portals or {} do
	d.portalPlace(p[1], p[2], p[3], p[4])
	d.portalPlace(-p[1], p[2], -p[3], (if p[4]:sub(1, 1) == "+" then "-" else "+") .. p[4]:sub(2))
end
for _, m in layout.marks do
	d.point(m.at[1], m.at[2], m.at[3], m.radius)
end
for _, p in layout.dummies or {} do
	d.player(p[1], p[2], p[3], p[4])
end
-- Higher tops on the present blocks. The strip in the west and east stays low for the sun.
if layout.raise then
	local styles, tones =
		{ "band", "slab", "frame", "step" }, { "slate", "pale", "coal", "teal", "rust", "slate" }
	for i, b in Plan.blocks do
		local r = b.box
		local w, l = r[3] - r[1], r[4] - r[2]
		if b.top < 50 or w < 40 or l < 40 or (r[2] < 60 and r[4] > -60) then
			continue
		end
		local q = (i * 0.618) % 1
		local top = b.top + layout.raise.min + q * (layout.raise.max - layout.raise.min)
		if r[1] < -200 then
			top = b.top + 40 + q * 90
		end
		mass({
			rect = { r[1] + 4, r[2] + 4, r[3] - 4, r[4] - 4 },
			y0 = b.top,
			y1 = top,
			style = styles[i % #styles + 1],
			tone = tones[i % #tones + 1],
		})
	end
end
-- Three closed rows of plain blocks, open due west and due east for the sun.
if layout.far then
	local hx, hz = layout.half[1], layout.half[2]
	for row, out in { 90, 260, 460 } do
		local n = 26 + row * 4
		for i = 0, n - 1 do
			local a = (i + (row % 2) * 0.5) * 2 * math.pi / n
			local x, z = math.cos(a), math.sin(a)
			local s = 1 / math.max(math.abs(x) / (hx + out), math.abs(z) / (hz + out))
			x, z = x * s, z * s
			local open = math.abs(z) < 90 + out * 0.2
			local w = 44 + (i * 17 + row * 5) % 26
			local top = (190 + (i * 97 + row * 31) % 230) * (0.8 + row * 0.25)
			if open then
				top = math.min(top, 60 + out * 0.2)
			end
			mass({
				rect = { x - w, z - w, x + w, z + w },
				y0 = -60,
				y1 = top,
				style = "far",
				tone = if row == 1 then "slate" else "teal",
			})
		end
	end
end
-- The curved versions: a round edge, pieces placed by centre, angle and distance.
local portals: { any }, prints: { any }, houses = layout.portals or {}, {}, #fought
if curved then
	local PAVE, STREET, PAINT = { 146, 142, 134 }, { 84, 86, 92 }, { 196, 160, 84 }
	local edge, r = curved.edge, 109
	for z = -edge, edge - 5, 5 do
		local near = math.min(math.abs(z), math.abs(z + 5))
		local x1 = math.sqrt(edge * edge - near * near)
		local x0 = math.sqrt(math.max(0, r * r - math.max(0, near) ^ 2))
		if x0 > 0 then
			d.box("ground", -x1, 25, z, -x0, 27.9, z + 5, PAVE)
			d.box("ground", x0, 25, z, x1, 27.9, z + 5, PAVE)
		else
			d.box("ground", -x1, 25, z, x1, 27.9, z + 5, PAVE)
		end
	end
	local function lower(x: number, z: number, u: any?): any?
		-- Low in the west, where the sun comes in at 21 degrees: it has to reach the middle of the plaza.
		if u and x < -60 and math.abs(z) < 150 then
			local top = 24 + (-x - 30) / 2.6
			if top < 100 then
				return nil
			end
			return { style = u.style, tone = u.tone, top = math.min(u.top, top) }
		end
		return u
	end
	for half = 1, 2 do
		local s = if half == 1 then 1 else -1
		local add = if half == 1 then 0 else 180
		local function middle(c)
			return { s * (if c then c[1] else 0), s * (if c then c[2] else 0) }
		end
		for _, given in curved.arcs do
			local a = table.clone(given)
			a.c, a.a0 = middle(given.c), given.a0 + add
			local mid = math.rad(a.a0 + a.n * a.step / 2)
			local ra = (a.r0 + a.r1) / 2
			local x, z = a.c[1] + ra * math.cos(mid), a.c[2] + ra * math.sin(mid)
			local u = lower(x, z, if half == 1 then given.up else given.twin)
			seed += 1
			if a.floors then
				Curves.hall(d, a, if u then u.tone else "slate")
				houses += 1
			end
			if u then
				Curves.mass(d, a, if a.floors then a.top + 3 else 28, u, seed)
			end
			local shape = {}
			for i = 1, a.n do
				local w = Curves.chord(a.r1, a.step) / 2
				local at = { a.c[1], a.c[2], a.a0 + (i - 0.5) * a.step }
				if a.floors then
					table.insert(
						fought,
						{ rect = { -w, a.r0, w, a.r1 }, at = at, floors = a.floors, top = a.top, id = seed }
					)
				end
				table.insert(shape, { rect = { -w, a.r0, w, a.r1 }, at = at })
				if i == 1 and a.head0 then
					local q = a.head0
					table.insert(shape, {
						tri = { w, a.r0, w, a.r1, w + q.w, if q.wide == "out" then a.r1 else a.r0 },
						at = at,
					})
				end
				if i == a.n and a.head1 then
					local q = a.head1
					table.insert(shape, {
						tri = { -w, a.r0, -w, a.r1, -w - q.w, if q.wide == "out" then a.r1 else a.r0 },
						at = at,
					})
				end
			end
			table.insert(prints, shape)
			if a.pad and half == 1 then
				local at = math.rad(a.a0 + (a.pad[1] - 0.5) * a.step)
				local rr = if a.pad[2] == "out" then a.r1 else a.r0
				table.insert(portals, { a.c[1] + rr * math.cos(at), 28, a.c[2] + rr * math.sin(at), "" })
			end
		end
		for _, b in curved.straights do
			local c = middle(b.c)
			local frame = Curves.frame(c, b.a + add)
			local turnBy = b.turn or 0
			-- Turned by itself, round its own middle.
			local own = frame
				* roblox.CFrame.new(0, 0, b.r0 + b.l / 2)
				* roblox.CFrame.Angles(0, math.rad(turnBy), 0)
			local rect = { -b.w / 2, -b.l / 2, b.w / 2, b.l / 2 }
			local at = own.Position
			local u = lower(at.X, at.Z, if half == 1 then b.up else b.twin)
			d.frame = own
			local top, floors = 28, nil
			if b.capture then
				floors, top = { 28, 42 }, 56
				d.hall({
					rect = rect,
					floors = floors,
					top = top,
					atrium = { -48, -36, 48, 36 },
					bridges = {},
					tone = u and u.tone or "pale",
					ramps = true,
				})
			elseif b.floors then
				floors, top = { 28, 42, 56 }, 70
				local ax, az = b.w * 0.24, b.l * 0.2
				d.hall({
					rect = rect,
					floors = floors,
					top = top,
					atrium = { -ax, -az, ax, az },
					bridges = { 56 },
					tone = u and u.tone or "slate",
					lobby = true,
				})
			end
			if u then
				mass({
					rect = rect,
					y0 = if floors then top + 3 else 28,
					y1 = u.top,
					style = u.style,
					tone = u.tone,
				})
			end
			d.frame = roblox.CFrame.new(0, 0, 0)
			local place = { at.X, at.Z, b.a + add - turnBy }
			if floors then
				houses += 1
				table.insert(
					fought,
					{ rect = rect, at = place, floors = floors, top = top, id = 1000 + houses }
				)
			end
			table.insert(prints, { { rect = rect, at = place } })
		end
		for _, q in curved.rounds do
			local c = middle(q.c)
			Curves.round(
				d,
				c,
				q.r,
				28,
				if half == 1 then q.top else q.twin,
				if half == 1 then q.tone else q.twinTone
			)
			local shape = {}
			for i = 0, 17 do
				local w = Curves.chord(q.r, 10) / 2
				table.insert(shape, { rect = { -w, -q.r, w, q.r }, at = { c[1], c[2], i * 10 } })
			end
			table.insert(prints, shape)
		end
		for _, k in curved.decks do
			local deck = table.clone(k)
			deck.c, deck.a0 = middle(k.c), k.a0 + add
			Curves.deck(d, deck, if k.y0 > 60 then { 92, 96, 104 } else nil)
		end
		for _, k in curved.bridges do
			d.frame = Curves.frame(middle(k.c), k.a + add)
			d.deck(-5, k.r0, 5, k.r1, k.y or 42, { 150, 146, 138 }, 2)
			d.frame = roblox.CFrame.new(0, 0, 0)
		end
		for _, k in curved.streets do
			local n = math.ceil((k.a1 - k.a0) / 5)
			local step = (k.a1 - k.a0) / n
			local c = middle(k.c)
			for i = 1, n do
				local a = k.a0 + (i - 0.5) * step + add
				local x, z = c[1] + k.r1 * math.cos(math.rad(a)), c[2] + k.r1 * math.sin(math.rad(a))
				local far = math.sqrt(x * x + z * z)
				if far > edge - 8 or far < 128 then
					continue
				end
				d.frame = Curves.frame(c, a)
				local w = Curves.chord(k.r1, step) / 2
				d.box("street", -w, 27.8, k.r0, w, 28, k.r1, STREET)
				d.box("paint", -w, 28, k.r0 + 3, w, 28.05, k.r0 + 3.8, PAINT)
				d.box("paint", -w, 28, k.r1 - 3.8, w, 28.05, k.r1 - 3, PAINT)
			end
			d.frame = roblox.CFrame.new(0, 0, 0)
		end
	end
	for _, p in curved.dummies do
		d.player(p[1], p[2], p[3], p[4])
	end
	for i, b in curved.bases do
		mass({
			rect = { -72, b[3] - 40, 72, b[3] + 40 },
			y0 = 60,
			y1 = 190,
			style = "frame",
			tone = "slate",
			legs = true,
		})
		table.insert(prints, { { rect = { -72, -40, 72, 40 }, at = { 0, b[3], 90 } } })
		local z = b[3] + (if i == 1 then 1 else -1) * 40.5
		d.box(
			"team band",
			-60,
			52,
			z - 1,
			60,
			58,
			z + 1,
			if i == 1 then { 62, 118, 180 } else { 190, 104, 58 }
		)
	end
	-- Round rows of plain blocks behind the edge, low in the west for the sun.
	for row, rr in { 715, 880, 1080 } do
		local n = 40 + row * 4
		for i = 0, n - 1 do
			local a = (i + (row % 2) * 0.5) * 360 / n
			local top = (190 + (i * 97 + row * 31) % 230) * (0.8 + row * 0.25)
			if math.abs(a - 180) < 14 then
				top = math.min(top, 120 + row * 40)
			end
			local w = 40 + (i * 17 + row * 5) % 22
			d.frame = Curves.frame(nil, a)
			mass({
				rect = { -w, rr - 45, w, rr + 45 },
				y0 = -60,
				y1 = top,
				style = "far",
				tone = if row == 1 then "slate" else "teal",
			})
		end
	end
	d.frame = roblox.CFrame.new(0, 0, 0)
end
model.Parent = city

if not fs.isDir("build/mass") then
	fs.writeDir("build/mass")
end
-- One line per part: centre, rotation, size, colour, transparency, glow, solid, wedge, sketch, lit from inside.
local lines = {}
for _, p in city:GetDescendants() do
	if not p:IsA("BasePart") or (p.Transparency > 0.96 and not p.CanCollide) then
		continue
	end
	local v = { p.CFrame:GetComponents() }
	local s, c = p.Size, p.Color
	for _, n in { s.X, s.Y, s.Z, c.R, c.G, c.B, p.Transparency } do
		table.insert(v, n)
	end
	table.insert(v, if tostring(p.Material):find("Neon") then 1 else 0)
	table.insert(v, if p.CanCollide then 1 else 0)
	table.insert(
		v,
		if (p.ClassName == "WedgePart" or (p.ClassName == "Part" and tostring(p.Shape):find("Wedge")))
			then 1
			else 0
	)
	table.insert(v, if p.Parent == model then 1 else 0)
	table.insert(v, d.fill[p] or 0)
	for i, n in v do
		v[i] = math.round(n * 10000) / 10000
	end
	table.insert(lines, table.concat(v, ","))
end
fs.writeFile(`build/mass/{name}.csv`, table.concat(lines, "\n"))
fs.writeFile(
	`build/mass/{name}.json`,
	require("@lune/serde").encode("json", {
		title = layout.title,
		marks = layout.marks,
		bases = layout.bases,
		half = layout.half,
		portals = portals,
		prints = prints,
		round = curved ~= nil,
		buildings = if #fought > 0 then fought else layout.known or {},
		parts = { kept = left, sketch = d.count, rooms = d.rooms },
	})
)
print(
	`{name}: present map {total} parts, kept {left}, sketch adds {d.count}, {math.max(
		houses,
		if curved then 0 else #fought
	)} buildings to fight in, {d.rooms} shallow rooms`
)

if table.find(process.args, "--place") then
	assert(process.exec("rojo", { "build", "--output", "build/mass-base.rbxl" }).ok, "rojo build failed")
	local place = roblox.deserializePlace(fs.readFile("build/mass-base.rbxl"))
	local world = place:GetService("Workspace") :: any
	local old = world:FindFirstChild("City")
	if old then
		old:Destroy()
	end
	city.Parent = world
	fs.writeFile(`build/city-mass-{name}.rbxl`, roblox.serializePlace(place))
	print(`build/city-mass-{name}.rbxl`)
end
