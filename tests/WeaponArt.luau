-- Run with lune run tests/WeaponArt.luau
-- Holds the guns to the art budget and keeps the attach points where the game expects them.
-- "lune run check" does not run this file: run it by hand after rebuilding the guns.
-- The fit checks use each shape's bounding box, so they catch gaps and clashes, not fine detail.
local fs = require("@lune/fs")
local r = require("@lune/roblox")

-- Pin comments in authoring units: MagGrip, Muzzle, Sight, Support.
local pins = {
	Relay = { { 27, 8, -12 }, { 85.2, 0, 17 }, { -2, 0, 31 }, { 44, 11, 8 } },
	Zip = { { -1, 9, -21 }, { 54.2, 0, 17 }, { -2, 0, 29 }, { 28, 10, 5 } },
	Breaker = { { 21, 9, -3 }, { 78.2, 0, 17 }, { -2, 0, 30 }, { 46, 11, 7 } },
	Vesper = { { 21, 9, -1 }, { 168.2, 0, 17 }, { -5, 0, 35 }, { 56, 11, 8 } },
	Cadence = { { -18, 6, -12 }, { 80.2, 0, 17 }, { 2, 0, 32 }, { 39, 11, 5 } },
	Beacon = { { -1, 9, -13 }, { 33.2, 0, 17 }, { -6, 0, 25.55 }, { -1, 9, -1 } },
}
local names = { "MagGrip", "Muzzle", "Sight", "Support" }

-- Bounds of the unrotated boxes, profiles and barrels the scenes are written with.
local function bounds(body: string): ({ number }, { number })
	local x, y, z = body:match("^box%(([^,]+),([^,]+),([^,]+),at=")
	if x then
		local at = { body:match("^box%([^,]+,[^,]+,[^,]+,at=%(([^,]+),([^,]+),([^)]+)%)") }
		local size, lo, hi = { x, y, z }, {}, {}
		for i = 1, 3 do
			lo[i] = tonumber(at[i]) :: number - tonumber(size[i]) :: number / 2
			hi[i] = tonumber(at[i]) :: number + tonumber(size[i]) :: number / 2
		end
		return lo, hi
	end
	local points, a, b, plane = body:match('^extrude2d%(%[(.-)%],([^,]+),([^,]+),plane="(%a+)"')
	if points then
		local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
		for u, v in points:gmatch("%(([^,]+),([^)]+)%)") do
			u0, u1 = math.min(u0, tonumber(u) :: number), math.max(u1, tonumber(u) :: number)
			v0, v1 = math.min(v0, tonumber(v) :: number), math.max(v1, tonumber(v) :: number)
		end
		local w0, w1 = tonumber(a) :: number, tonumber(b) :: number
		if plane == "xz" then
			return { u0, w0, v0 }, { u1, w1, v1 }
		end
		assert(plane == "yz", plane)
		return { w0, u0, v0 }, { w1, u1, v1 }
	end
	local radius, length, cx, cy, cz =
		body:match("^cyl%(([^,]+),([^,]+),segs=8,axis=x,at=%(([^,]+),([^,]+),([^)]+)%)")
	assert(cz, body)
	local r_, half = tonumber(radius) :: number, tonumber(length) :: number / 2
	cx, cy, cz = tonumber(cx), tonumber(cy), tonumber(cz)
	return { cx - half, cy - r_, cz - r_ }, { cx + half, cy + r_, cz + r_ }
end

type Shape = { label: string, motion: string, material: string, lo: { number }, hi: { number } }

local function overlaps(a: Shape, b: Shape, travel: number, least: number): boolean
	for i = 1, 3 do
		local back = if i == 1 then travel else 0
		if math.min(a.hi[i], b.hi[i]) - math.max(a.lo[i] - back, b.lo[i]) < least then
			return false
		end
	end
	return true
end

local function fit(weapon: string, source: string)
	local shapes: { Shape } = {}
	for line in source:gmatch("[^\r\n]+") do
		local motion, material, label, body = line:match("^[BD]_(%w+)_(%w+)_(%w+)_%d+ = (.+)$")
		if label then
			local lo, hi = bounds(body)
			table.insert(shapes, { label = label, motion = motion, material = material, lo = lo, hi = hi })
		end
	end

	-- Every static shape must hang together with the receiver: nothing floats.
	local held: { [Shape]: boolean } = {}
	for _, shape in shapes do
		if shape.label == "Receiver" then
			held[shape] = true
		end
	end
	local grew = true
	while grew do
		grew = false
		for _, a in shapes do
			for _, b in shapes do
				if held[a] and not held[b] and overlaps(a, b, 0, -0.01) then
					held[b] = true
					grew = true
				end
			end
		end
	end
	for _, shape in shapes do
		if shape.motion == "Static" and shape.material ~= "Neon" then
			assert(held[shape], weapon .. " " .. shape.label .. " floats")
		end
	end

	-- The pump and bolts must clear the magazine over their whole travel.
	for _, a in shapes do
		if a.motion ~= "Action" then
			continue
		end
		for _, b in shapes do
			local travel = if a.label == "Pump" then 14 else 5.6
			assert(
				b.motion ~= "Magazine" or not overlaps(a, b, travel, 0.2),
				weapon .. " " .. a.label .. " hits " .. b.label
			)
		end
	end

	-- Scope view: past the lower lip, the muzzle may only peek over the eye line.
	if weapon == "Vesper" then
		local lip: Shape?, muzzle: Shape?
		for _, shape in shapes do
			if shape.label == "Lip" then
				lip = shape
			elseif shape.label == "Muzzle" then
				muzzle = shape
			end
		end
		assert(lip and muzzle, "Vesper needs its Lip and Muzzle")
		local eyeX, eyeZ = -5 - 62, 35
		local slope = (lip.hi[3] - eyeZ) / (lip.hi[1] - eyeX)
		local line = eyeZ + slope * (muzzle.lo[1] - eyeX)
		assert(muzzle.hi[3] <= line + 1.5, "Vesper muzzle stands in the scope window")
	end
end

for weapon, expected in pins do
	local source = fs.readFile("art/weapons/" .. weapon .. ".sculta")
	for i, pin in names do
		local x, y, z = source:match("# pin " .. pin .. " %(([^,]+),([^,]+),([^)]+)%)")
		local want = expected[i]
		assert(
			tonumber(x) == want[1] and tonumber(y) == want[2] and tonumber(z) == want[3],
			weapon .. " " .. pin
		)
	end

	fit(weapon, source)

	local colors, count = {}, 0
	for line in source:gmatch("[^\r\n]+") do
		local key = line:match("^([%w_]+) =")
		if key and not key:match("_Neon_") then
			local color = assert(line:match("color%(([%d%.,]+)%)$"), key)
			if not colors[color] then
				colors[color] = true
				count += 1
			end
		end
	end
	assert(count <= 4, weapon .. " has more than four base colours")

	for _, suffix in { "", "_Field" } do
		local model = r.deserializeModel(fs.readFile("assets/weapons/" .. weapon .. suffix .. ".rbxm"))[1]
		local parts, neon = 0, 0
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				parts += 1
				if child.Material == r.Enum.Material.Neon then
					neon += 1
				end
			end
		end
		for _, label in { "Grip", "Magazine", "Barrel", "Receiver" } do
			assert(model:FindFirstChild(label), model.Name .. " lacks " .. label)
		end
		assert((model:FindFirstChild("Pump") ~= nil) == (weapon == "Breaker"), model.Name .. " pump")
		if suffix == "_Field" then
			assert(parts <= 13, model.Name .. " parts")
		else
			assert(parts <= 28 and neon == 5, model.Name .. " parts")
			for i = 1, 5 do
				assert(model:FindFirstChild("Cell" .. i), model.Name .. " cells")
			end
			local json = ""
			for _, child in model:GetChildren() do
				if child:IsA("StringValue") then
					json ..= child.Value
				end
			end
			local triangles = 0
			for _, group in require("@lune/serde").decode("json", json) do
				triangles += #group.faces / 7
			end
			local limit = if weapon == "Vesper" or weapon == "Breaker" then 1100 else 900
			assert(triangles > 0 and triangles <= limit, weapon .. " triangles " .. triangles)
		end
	end
end
print("WeaponArt: ok")
