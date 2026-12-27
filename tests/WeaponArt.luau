-- Run with lune run tests/WeaponArt.luau
-- Holds the guns to the art budget and keeps the attach points where the game expects them.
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
			assert(parts <= 24 and neon == 5, model.Name .. " parts")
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
