-- Run after forge with lune run tests/ModelBench.luau.
-- Measure the clear radius at the sight plane in a fully aimed, stationary rig.
local fs = require("@lune/fs")
local r = require("@lune/roblox")
local serde = require("@lune/serde")
local config = fs.readFile("src/shared/Config/Combat.luau")
local relief = assert(tonumber(config:match("eyeRelief%s*=%s*([%d%.]+)")))

local function edge(a, b)
	local d = b - a
	local length2 = d:Dot(d)
	local t = if length2 == 0 then 0 else math.clamp(-a:Dot(d) / length2, 0, 1)
	return (a + d * t).Magnitude
end

-- Perspective projection preserves triangle edges. Test both windings, including
-- triangles crossing the reticle even when every vertex is outside the aperture.
local function clearance(a, b, c)
	local x, y, z = a:Cross(b).Z, b:Cross(c).Z, c:Cross(a).Z
	if math.min(x, y, z) > 0 or math.max(x, y, z) < 0 then
		return 0
	end
	return math.min(edge(a, b), edge(b, c), edge(c, a))
end

local function loadModel(name)
	return r.deserializeModel(fs.readFile("assets/weapons/" .. name .. ".rbxm"))[1]
end

-- The Katana has no optic. Its static geometry and pins are covered in WeaponArt.
for _, name in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "RPG" } do
	local model = loadModel(name)
	local sight = model.Grip.Sight.CFrame.Position
	local chunks = { model.Surface.Value }
	while true do
		local nextChunk = model:FindFirstChild("Surface" .. tostring(#chunks + 1))
		if not nextChunk then
			break
		end
		table.insert(chunks, nextChunk.Value)
	end
	local counts = { Static = 0, Action = 0, Magazine = 0 }
	local radius, total = math.huge, 0
	for _, group in serde.decode("json", table.concat(chunks)) do
		local f, v = group.faces, group.vertices
		assert(counts[group.motion] == 0 and #f > 0 and #f % 7 == 0, name .. " invalid motion group")
		counts[group.motion] = #f / 7
		total += #f / 7
		local projected = {}
		for i = 1, #v, 3 do
			local p = r.Vector3.new(v[i], v[i + 1], v[i + 2]) - sight
			assert(p.Z < relief, name .. " vertex behind eye")
			table.insert(projected, r.Vector3.new(p.X, p.Y, 0) * (relief / (relief - p.Z)))
		end
		for i = 1, #f, 7 do
			radius = math.min(radius, clearance(projected[f[i]], projected[f[i + 2]], projected[f[i + 4]]))
		end
	end
	local native, parts, field = 0, 0, 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			parts += 1
			if not part:GetAttribute("Proxy") then
				-- Native boxes are axis aligned. Their farthest face projects closest to center.
				local p, h = part.CFrame.Position - sight, part.Size / 2
				local x, y = math.max(0, math.abs(p.X) - h.X), math.max(0, math.abs(p.Y) - h.Y)
				radius = math.min(radius, math.sqrt(x * x + y * y) * relief / (relief - p.Z + h.Z))
				native += 12
			end
		end
	end
	for _, part in loadModel(name .. "_Field"):GetChildren() do
		if part:IsA("BasePart") then
			field += 1
		end
	end
	total += native
	print(
		string.format(
			"%s static=%d action=%d magazine=%d native=%d total=%d parts=%d field=%d radius=%.4f studs",
			name,
			counts.Static,
			counts.Action,
			counts.Magazine,
			native,
			total,
			parts,
			field,
			radius
		)
	)
	assert(counts.Static > 0 and counts.Action > 0 and counts.Magazine > 0, name .. " missing mesh")
	assert(native == 72 and total <= 2200 and parts <= 48 and field <= 13, name .. " model budget")
	-- Same central clearance as the forge's sight exclusion for fallback parts.
	assert(radius >= 0.055, name .. " obstructed sight")
end
