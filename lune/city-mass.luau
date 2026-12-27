--!strict
-- SKETCH TOOL. Builds a block layout of the city's buildings beside the real map: never touches assets/.
-- Usage: lune run city-mass <layout> [--place]   (layouts: tools/city-mass/layouts.luau)
-- Writes build/mass/<layout>.csv for tools/city-mass/render.py, and with --place also build/city-mass-<layout>.rbxl.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Draw = require("../tools/city-mass/draw")
local Layouts = require("../tools/city-mass/layouts")
local Plan = require("../tools/city/layout")

local name = process.args[1] or "now"
local layout = assert(Layouts[name], `no layout "{name}"`)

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
for _, k in layout.decks or {} do
	d.deck(k[1], k[2], k[3], k[4], k[5])
end
for _, p in layout.portals or {} do
	d.portalPlace(p[1], p[2], p[3], p[4])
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
			local top = (150 + (i * 97 + row * 31) % 210) * (0.8 + row * 0.25)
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
model.Parent = city

if not fs.isDir("build/mass") then
	fs.writeDir("build/mass")
end
-- One line per part: centre, rotation, size, colour, transparency, glow, solid, wedge, sketch.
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
	for i, n in v do
		v[i] = math.round(n * 10000) / 10000
	end
	table.insert(lines, table.concat(v, ","))
end
fs.writeFile(`build/mass/{name}.csv`, table.concat(lines, "\n"))
fs.writeFile(
	`build/mass/{name}.json`,
	require("@lune/serde").encode(
		"json",
		{ title = layout.title, marks = layout.marks, bases = layout.bases, half = layout.half }
	)
)
print(`{name}: present map {total} parts, kept {left}, sketch adds {d.count}`)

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
