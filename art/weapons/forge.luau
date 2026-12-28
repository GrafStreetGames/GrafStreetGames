-- Rebuild from repo root with Lune and Sculta 0.5.1 on PATH (or set SCULTA).
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")
local serde = require("@lune/serde")
local V, CF = r.Vector3.new, r.CFrame
local function readScene(name)
	local source = "art/weapons/" .. name .. ".sculta"
	local out = "build/" .. name .. ".glb"
	local result = process.exec(process.env.SCULTA or "sculta", { "eval", "--scene", "--out", out, source })
	assert(result.ok, result.stderr .. result.stdout)
	local pins, colors, bevels = {}, {}, {}
	for line in fs.readFile(source):gmatch("[^\r\n]+") do
		local pin, x, y, z = line:match("^# pin (%w+) %(([^,]+),([^,]+),([^)]+)%)")
		if pin then
			pins[pin] = V(-tonumber(y), tonumber(z), -tonumber(x)) / 40
		end
		local key = line:match("^([%w_]+)%s*=")
		if key then
			local a, b, c = line:match("color%(%s*([%d%.]+),%s*([%d%.]+),%s*([%d%.]+)%)")
			assert(c and not colors[key], key)
			colors[key] = r.Color3.new(tonumber(a), tonumber(b), tonumber(c))
			bevels[key] = tonumber(line:match("bevel%(all,%s*([%d%.]+)"))
		end
	end
	-- Sculta triangulates the bevels, concave profiles and drilled openings.
	local bytes = buffer.fromstring(fs.readFile(out))
	assert(buffer.readstring(bytes, 0, 4) == "glTF" and buffer.readu32(bytes, 4) == 2)
	local len = buffer.readu32(bytes, 12)
	local doc = serde.decode("json", buffer.readstring(bytes, 20, len))
	local function accessor(id)
		local a = doc.accessors[id + 1]
		local v = doc.bufferViews[a.bufferView + 1]
		assert(not v.byteStride and not a.sparse)
		local start = 28 + len + (v.byteOffset or 0) + (a.byteOffset or 0)
		local data = {}
		for i = 0, a.count - 1 do
			if a.componentType == 5126 then
				assert(a.type == "VEC3")
				local p = start + 12 * i
				-- glTF is already Y-up. Turn the long axis down Roblox's -Z.
				data[i + 1] =
					V(buffer.readf32(bytes, p + 8), buffer.readf32(bytes, p + 4), -buffer.readf32(bytes, p))
			else
				assert(a.componentType == 5123 or a.componentType == 5125)
				data[i + 1] = 1
					+ (
						if a.componentType == 5123
							then buffer.readu16(bytes, start + 2 * i)
							else buffer.readu32(bytes, start + 4 * i)
					)
			end
		end
		return data
	end
	local solids = {}
	for _, node in doc.nodes do
		local key = node.name
		local lod, motion, material, label = key:match("^([BD])_(%w+)_(%w+)_(%w+)_%d+$")
		assert(label and not node.matrix, key)
		local primitives = doc.meshes[node.mesh + 1].primitives
		assert(#primitives == 1 and primitives[1].mode == 4, key)
		local p = primitives[1]
		local positions = accessor(p.attributes.POSITION)
		local t = node.translation or { 0, 0, 0 }
		local offset = V(t[3], t[2], -t[1])
		local s = node.scale or { 1, 1, 1 }
		local scale = V(s[3], s[2], s[1])
		local q = node.rotation or { 0, 0, 0, 1 }
		local rotation = CF.new(0, 0, 0, q[3], q[2], -q[1], q[4])
		local normals = accessor(p.attributes.NORMAL)
		for i, n in normals do
			normals[i] = rotation * (n / scale).Unit
		end
		local lo, hi = V(1e6, 1e6, 1e6), V(-1e6, -1e6, -1e6)
		for i, v in positions do
			v = rotation * (v * scale) + offset
			lo = V(math.min(lo.X, v.X), math.min(lo.Y, v.Y), math.min(lo.Z, v.Z))
			hi = V(math.max(hi.X, v.X), math.max(hi.Y, v.Y), math.max(hi.Z, v.Z))
			positions[i] = v / 40
		end
		table.insert(solids, {
			label = label,
			field = lod == "B",
			motion = motion,
			material = material,
			color = assert(colors[key], key),
			native = label == "Grip" or material == "Neon",
			bevel = bevels[key],
			positions = positions,
			normals = normals,
			indices = accessor(p.indices),
			center = (hi + lo) / 80,
			size = (hi - lo) / 40,
		})
	end
	return solids, pins
end

local function triple(t, x, y, z)
	table.insert(t, x)
	table.insert(t, y)
	table.insert(t, z)
end
local function encode(solids)
	local groups = {}
	for _, motion in { "Static", "Magazine", "Action" } do
		local g = { motion = motion, vertices = {}, normals = {}, colors = {}, faces = {} }
		local vertices, normals = {}, {}
		local function index(map, list, v)
			local id = map[v]
			if not id then
				id = #list / 3 + 1
				map[v] = id
				triple(
					list,
					math.round(v.X * 100000) / 100000,
					math.round(v.Y * 100000) / 100000,
					math.round(v.Z * 100000) / 100000
				)
			end
			return id
		end
		for _, s in solids do
			if s.native or s.motion ~= motion then
				continue
			end
			-- Dark environments flatten small facets. Give exposed machined chamfers
			-- a brighter finish while retaining the deeper polymer and rubber values.
			local c = s.color
			local metal = s.material == "Metal"
			local base = #g.colors / 3 + 1
			for band = 0, 2 do
				local function channel(x)
					if not metal then
						-- Beveled dark and accent shapes get a faint edge, or they read as flat blobs at night.
						return math.min(0.84, x + (if band == 2 then 0.05 else 0))
					end
					return math.min(0.84, x * 1.23 + 0.031 + band * 0.052)
				end
				triple(g.colors, channel(c.R), channel(c.G), channel(c.B))
			end
			for i, j in s.indices do
				table.insert(g.faces, index(vertices, g.vertices, s.positions[j]))
				table.insert(g.faces, index(normals, g.normals, s.normals[j]))
				if i % 3 == 0 then
					local a, b, d =
						s.positions[s.indices[i - 2]], s.positions[s.indices[i - 1]], s.positions[j]
					local n = (b - a):Cross(d - a).Unit
					local slope = math.max(math.abs(n.X), math.abs(n.Y), math.abs(n.Z))
					-- A chamfer strip is a sliver: its smallest height is about the bevel width.
					-- Shapes without a bevel (octagon barrels) get no light edge.
					local longest = math.max((a - b).Magnitude, (b - d).Magnitude, (d - a).Magnitude)
					local edge = if s.bevel
							and slope < 0.96
							and (b - a):Cross(d - a).Magnitude / longest <= s.bevel * 1.6 / 40
						then 2
						else 0
					table.insert(g.faces, base + math.max(edge, if n.Y > 0.6 then 1 else 0))
				end
			end
		end
		if #g.faces > 0 then
			assert(#g.faces / 7 <= 20000)
			table.insert(groups, g)
		end
	end
	return serde.encode("json", groups)
end

local function build(name, solids, pins, field)
	local blade = name == "Katana"
	local model = r.Instance.new("Model")
	model.Name = name .. (if field then "_Field" else "")
	local triangles = 0
	for _, s in solids do
		if field and not s.field then
			continue
		end
		triangles += #s.indices / 3
		local half = s.size / 2
		local delta = pins.Sight - s.center
		-- Leave open optics clear in the low-memory fallback, including hollow scope barrels.
		if not blade and math.abs(delta.X) < half.X + 0.055 and math.abs(delta.Y) < half.Y + 0.055 then
			assert(not s.native, s.label)
			continue
		end
		local p = r.Instance.new("Part")
		p.Name = s.label
		p.Size = s.size
		p.CFrame = CF.new(s.center)
		if not s.native then
			p:SetAttribute("Proxy", true)
			if s.label == "Barrel" then
				p.Shape = r.Enum.PartType.Cylinder
				p.Size = V(s.size.Z, s.size.Y, s.size.X)
				p.CFrame *= CF.Angles(0, math.pi / 2, 0)
			end
		end
		p.Color = s.color
		p.Material = r.Enum.Material[s.material]
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = field
		if s.motion ~= "Static" then
			p:SetAttribute("Motion", s.motion)
		end
		p.Parent = model
		if p.Name == "Grip" then
			model.PrimaryPart = p
		end
	end
	for tag, pos in pins do
		local pin = r.Instance.new("Attachment")
		pin.Name = tag
		pin.CFrame = CF.new(pos)
		pin.Parent = model.PrimaryPart
	end
	if not field then
		local json = encode(solids)
		for offset = 1, #json, 120000 do
			local chunk = r.Instance.new("StringValue")
			chunk.Name = "Surface" .. (if offset == 1 then "" else tostring((offset - 1) / 120000 + 1))
			chunk.Value = json:sub(offset, offset + 119999)

			chunk.Parent = model
		end
	end
	local parts = 0
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			parts += 1
		end
	end
	if field then
		assert(parts <= 13, model.Name .. " has too many parts")
	else
		assert(#solids <= 48, model.Name .. " shapes " .. #solids .. " exceeds 48")
		assert(triangles <= 2200, model.Name .. " triangles " .. triangles .. " exceeds 2200")
	end
	local data = r.serializeModel({ model })
	local check = r.deserializeModel(data)[1]
	assert(check.PrimaryPart == check.Grip and check.Grip.CFrame == CF.new())
	assert(
		check.Grip.Muzzle.CFrame.Z < 0
			and check.Grip.Sight.CFrame.Y > 0
			and check.Grip.Support
			and check.Grip.MagGrip
	)
	if blade then
		assert(check.Blade and check.Guard)
	else
		assert(check.Magazine and check.Barrel and check.Receiver)
	end
	if not field then
		assert(check.Surface)
		for i = 1, if blade then 0 else 5 do
			assert(check["Cell" .. i])
		end
	end
	print(check.Name, triangles, "triangles", if field then parts else #solids, "shapes", #data, "bytes")
	fs.writeFile("assets/weapons/" .. model.Name .. ".rbxm", data)
end
if not fs.isDir("build") then
	fs.writeDir("build")
end
-- Pass names to rebuild only selected weapons, e.g. lune run art/weapons/forge Katana RPG.
local weapons = { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "Katana", "RPG" }
for _, name in if #process.args > 0 then process.args else weapons do
	assert(table.find(weapons, name), "Unknown weapon: " .. name)
	local solids, pins = readScene(name)
	build(name, solids, pins, false)
	build(name, solids, pins, true)
end
