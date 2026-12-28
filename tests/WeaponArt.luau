-- Run with lune run tests/WeaponArt.luau ("lune run check" runs it too).
-- Holds the guns to the art budget and keeps the attach points where the game expects them.
-- The fit checks use each shape's bounding box, so they catch gaps and clashes, not fine detail.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")

-- Pin comments in authoring units: MagGrip, Muzzle, Sight, Support.
local pins = {
	Katana = { { -21, 0, 0 }, { 150, 0, 8 }, { 0, 0, 20 }, { -21, 0, 0 } },
	RPG = { { 65, 11, 17 }, { 60, 0, 17 }, { -2, 0, 37 }, { 37, 10, 2 } },
	Relay = { { 27, 8, -12 }, { 85.2, 0, 17 }, { -2, 0, 31 }, { 44, 11, 8 } },
	Zip = { { -1, 9, -21 }, { 54.2, 0, 17 }, { -2, 0, 29 }, { 28, 10, 5 } },
	Breaker = { { 21, 9, -9 }, { 78.2, 0, 17 }, { -2, 0, 30 }, { 42, 11, -1 } },
	Vesper = { { 21, 9, -8 }, { 168.2, 0, 17 }, { -5, 0, 35 }, { 56, 11, 8 } },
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
	if not radius then
		local a, b
		a, b, length, cx, cy, cz =
			body:match("^cone%(([^,]+),([^,]+),([^,]+),segs=8,axis=x,at=%(([^,]+),([^,]+),([^)]+)%)")
		assert(a and b, body)
		radius = math.max(tonumber(a) :: number, tonumber(b) :: number)
	end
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

	-- Every static shape must hang together with the receiver or sword grip.
	local held: { [Shape]: boolean } = {}
	local root = if weapon == "Katana" then "Grip" else "Receiver"
	for _, shape in shapes do
		if shape.label == root then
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

	-- Scope view: under the glass (14.4 x 9.6 units, 15 past the sight pin) the
	-- muzzle may only peek over the eye line.
	if weapon == "Vesper" then
		local muzzle: Shape?
		for _, shape in shapes do
			if shape.label == "Muzzle" then
				muzzle = shape
			end
		end
		assert(muzzle, "Vesper needs its Muzzle")
		local eyeX, eyeZ = -5 - 62, 35
		local line = eyeZ - 4.8 / (10 - eyeX) * (muzzle.lo[1] - eyeX)
		assert(muzzle.hi[3] <= line + 1.5, "Vesper muzzle stands in the scope window")
	end
end

-- A magazine that stands behind the grip must stay out of the trigger sleeve, both
-- in the hip carry and turned over for inspection. The poses repeat Combat.Viewmodel.
local ArmPose =
	luau.load(fs.readFile("src/client/Combat/ArmPose.luau"), { environment = { Vector3 = r.Vector3 } })()
local V, CF = r.Vector3.new, r.CFrame
local function arm(weapon: string, source: string)
	local lo, hi, gripBack = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }, 0
	for line in source:gmatch("[^\r\n]+") do
		local motion, label, body = line:match("^[BD]_(%w+)_%w+_(%w+)_%d+ = (.+)$")
		if label == "Grip" then
			gripBack = bounds(body)[1]
		elseif motion == "Magazine" then
			local a, b = bounds(body)
			for i = 1, 3 do
				lo[i], hi[i] = math.min(lo[i], a[i]), math.max(hi[i], b[i])
			end
		end
	end
	if hi[1] >= gripBack then
		return
	end
	local pose = ArmPose[weapon] or ArmPose.default
	local rest = CF.lookAt(V(0.81, -1.17, -1.5), V(0, -17 / 40, -12), V(0, 1, 0))
	local shown = CF.new(0.64, -0.76, -1.85) * CF.Angles(0.16, 1.04, -0.18)
	for _, case in { { rest, pose.elbow, pose.wrist }, { shown, pose.inspectElbow, pose.inspectWrist } } do
		local carry, elbow = case[1], case[2]
		local hand = carry * CF.new(0.01, -0.035, 0.045) * CF.Angles(-0.23, 0, 0)
		local wrist = hand:PointToWorldSpace(V(case[3], -0.05, 0.18))
		local anchor = V(elbow.X, math.min(elbow.Y, wrist.Y - 0.32), math.max(elbow.Z, wrist.Z + pose.behind))
		local span = (anchor - wrist).Magnitude
		local sleeve = CF.lookAt(wrist, anchor, V(0, 1, 0)) * CF.Angles(0, 0, -0.42 * hand.RightVector.Y)
		local inside = 0
		for ix = -4, 4 do
			for iy = -4, 4 do
				for iz = 0, 40 do
					local at = sleeve:PointToWorldSpace(V(0.18 * ix / 4, 0.17 * iy / 4, -span * iz / 40))
					local p = carry:PointToObjectSpace(at) * 40
					local x, y, z = -p.Z, -p.X, p.Y
					if x > lo[1] and x < hi[1] and y > lo[2] and y < hi[2] and z > lo[3] and z < hi[3] then
						inside += 1
					end
				end
			end
		end
		-- A few samples on the cuff's edge are not visible.
		assert(inside <= 8, weapon .. " magazine stands in the trigger sleeve: " .. inside)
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
	local blade = weapon == "Katana"
	if not blade then
		arm(weapon, source)
	end

	local colors, count, shapes = {}, 0, 0
	for line in source:gmatch("[^\r\n]+") do
		local key = line:match("^([%w_]+) =")
		if key then
			shapes += 1
			if key:match("_Neon_") then
				continue
			end
			local color = assert(line:match("color%(([%d%.,]+)%)$"), key)
			if not colors[color] then
				colors[color] = true
				count += 1
			end
		end
	end
	assert(shapes <= 48, weapon .. " shapes " .. shapes)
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
		local required = if blade
			then { "Grip", "Blade", "Guard" }
			else { "Grip", "Magazine", "Barrel", "Receiver" }
		for _, label in required do
			assert(model:FindFirstChild(label), model.Name .. " lacks " .. label)
		end
		for i, tag in names do
			local p = expected[i]
			local delta = model.Grip[tag].CFrame.Position - V(-p[2], p[3], -p[1]) / 40
			-- Loading a binary model quantizes each attachment coordinate slightly.
			assert(delta.Magnitude < 2e-5, model.Name .. " stale " .. tag)
		end
		assert((model:FindFirstChild("Pump") ~= nil) == (weapon == "Breaker"), model.Name .. " pump")
		if suffix == "_Field" then
			assert(parts <= 13, model.Name .. " parts")
		else
			assert(parts <= 48 and neon == 5, model.Name .. " parts")
			for i = 1, if blade then 0 else 5 do
				assert(model:FindFirstChild("Cell" .. i), model.Name .. " cells")
			end
			local chunks = { model.Surface.Value }
			while true do
				local chunk = model:FindFirstChild("Surface" .. tostring(#chunks + 1))
				if not chunk then
					break
				end
				table.insert(chunks, chunk.Value)
			end
			-- The grip and charge cells remain native boxes and are absent from the mesh.
			local native = (1 + neon) * 12
			local triangles = native
			for _, group in require("@lune/serde").decode("json", table.concat(chunks)) do
				assert(not blade or group.motion == "Static", "Blade must move with grip")
				triangles += #group.faces / 7
			end
			assert(triangles > native and triangles <= 2200, weapon .. " triangles " .. triangles)
		end
	end
end
print("WeaponArt: ok")
