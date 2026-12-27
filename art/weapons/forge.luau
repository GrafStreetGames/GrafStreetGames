-- Run from the repo root with Lune and Sculta 0.5.1 on PATH (or set SCULTA).
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")
local V, CF = r.Vector3.new, r.CFrame
local function position(x, y, z)
	return V(-tonumber(y), tonumber(z), -tonumber(x)) / 40
end

local function scene(name)
	local path = "art/weapons/" .. name .. ".sculta"
	local out = "build/" .. name
	local result = process.exec(
		process.env.SCULTA or "sculta",
		{ "eval", "--scene", "--out", out .. ".obj", "--out", out .. ".glb", path }
	)
	assert(result.ok, result.stderr .. result.stdout)
	local parts, lookup, pins = {}, {}, {}
	for line in fs.readFile(path):gmatch("[^\r\n]+") do
		local pin, xyz = line:match("^# pin (%w+) %(([^)]+)%)")
		local key, kind = line:match("^([%w_]+) = (%w+)%(")
		if pin then
			pins[pin] = position(table.unpack(xyz:split(",")))
		elseif key then
			local lod, group, material, label = key:match("^([BD])_(%w+)_(%w+)_(%w+)_%d+$")
			local red, green, blue = line:match("| color%(([%d%.]+),([%d%.]+),([%d%.]+)%)")
			assert(label and blue and not lookup[key], key)
			local meta = {
				label = label,
				group = group,
				material = material,
				field = lod == "B",
				kind = kind,
				color = r.Color3.new(tonumber(red), tonumber(green), tonumber(blue)),
				vertices = {},
				tris = 0,
			}
			lookup[key] = meta
			table.insert(parts, meta)
		end
	end
	local current
	for line in fs.readFile(out .. ".obj"):gmatch("[^\r\n]+") do
		local token, data = line:match("^(%w+) (.+)")
		if token == "o" then
			current = assert(lookup[data], data)
		elseif token == "v" then
			table.insert(current.vertices, position(table.unpack(data:split(" "))))
		elseif token == "f" then
			current.tris += #data:split(" ") - 2
		end
	end
	return parts, pins
end

-- Recover native solids from Sculta's transformed vertices to avoid mesh uploads.
local function solid(meta)
	local v = meta.vertices
	local p = r.Instance.new("Part")
	assert(meta.tris > 0, meta.label)
	if meta.kind == "box" then
		assert(#v == 8)
		local right, up, depth = v[1] - v[4], v[5] - v[1], v[2] - v[1]
		p.Size = V(right.Magnitude, up.Magnitude, depth.Magnitude)
		p.CFrame = CF.fromMatrix((v[1] + v[7]) / 2, right.Unit, up.Unit)
	elseif meta.kind == "cyl" then
		local axis = v[2] - v[1]
		-- Sculta alternates the two end rings. Require an even segment count.
		assert(#v % 4 == 0, meta.label)
		local opposite = 1 + #v / 2
		local diameter = (v[opposite] - v[1]).Magnitude
		p.Shape = r.Enum.PartType.Cylinder
		p.Size = V(axis.Magnitude, diameter, diameter)
		p.CFrame = CF.fromMatrix(
			(v[1] + v[opposite + 1]) / 2,
			axis.Unit,
			if math.abs(axis.Unit.Y) > 0.9 then V(0, 0, 1) else V(0, 1, 0)
		)
	else
		local lo, hi, sum = v[1], v[1], V(0, 0, 0)
		for _, pt in v do
			lo = V(math.min(lo.X, pt.X), math.min(lo.Y, pt.Y), math.min(lo.Z, pt.Z))
			hi = V(math.max(hi.X, pt.X), math.max(hi.Y, pt.Y), math.max(hi.Z, pt.Z))
			sum += pt
		end
		local mid = (hi + lo) / 2
		if meta.kind == "sphere" then
			p.Shape = r.Enum.PartType.Ball
			local d = math.max((hi - lo).X, (hi - lo).Y, (hi - lo).Z)
			p.Size = V(d, d, d)
			p.CFrame = CF.new(mid)
		else
			assert(meta.kind == "extrude2d" and #v == 6, meta.kind)
			-- Each XZ profile is a right triangle. Its centroid lies towards the thick end.
			local offset = sum / #v - mid
			local up, back = V(0, -math.sign(offset.Y), 0), V(0, 0, math.sign(offset.Z))
			p.Shape = r.Enum.PartType.Wedge
			p.Size = hi - lo
			p.CFrame = CF.fromMatrix(mid, up:Cross(back), up)
		end
	end
	return p
end

local function build(name, parts, pins, field)
	local model = r.Instance.new("Model")
	model.Name = name .. (if field then "_Field" else "")
	local tris = 0
	for _, meta in parts do
		if field and not meta.field then
			continue
		end
		tris += meta.tris
		local p = solid(meta)
		p.Name = meta.label
		p.Color = meta.color
		p.Material = r.Enum.Material[meta.material]
		if meta.material == "Glass" then
			p.Transparency = 0.86
		elseif meta.material == "Metal" then
			p.Reflectance = 0.025
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = field
		if not field and meta.group ~= "Static" then
			p:SetAttribute("Motion", meta.group)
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
	local data = r.serializeModel({ model })
	local check = r.deserializeModel(data)[1]
	assert(check.PrimaryPart == check.Grip and check.Grip.CFrame == CF.new())
	assert(
		check.Grip.Muzzle.CFrame.Z < 0
			and check.Grip.Sight.CFrame.Y > 0
			and check.Grip.Support
			and check.Grip.MagGrip
	)
	assert(check.Magazine and check.Barrel and check.Receiver)
	if not field then
		for i = 1, 5 do
			assert(check["Cell" .. i])
		end
	end
	print(check.Name, #check:GetChildren(), "parts", tris, "source triangles")
	assert(tris <= (if field then 4000 else 15000))
	local origin = check.Grip.Sight.CFrame.Position
	for _, p in check:GetChildren() do
		assert(p:IsA("Part") and p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery)
		local point = p.CFrame:PointToObjectSpace(V(origin.X, origin.Y, p.CFrame.Z))
		local half = p.Size / 2
		assert(
			p.Name == "Glass"
				or math.abs(point.X) > half.X
				or math.abs(point.Y) > half.Y
				or math.abs(point.Z) > half.Z,
			p.Name
		)
	end
	fs.writeFile("assets/weapons/" .. model.Name .. ".rbxm", data)
end
if not fs.isDir("build") then
	fs.writeDir("build")
end
for _, name in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon" } do
	local parts, pins = scene(name)
	build(name, parts, pins, false)
	build(name, parts, pins, true)
end
