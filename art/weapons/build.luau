--!strict
-- Run from the repository root with lune run art/weapons/build
-- Each source is a Sculta scene restricted to colored boxes and X-axis cylinders.
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local function build(file: string)
	local source = fs.readFile("art/weapons/" .. file)
	local model = r.Instance.new("Model")
	model.Name = assert(file:match("^(%w+_greybox)%.sculta$"))
	for line in source:gmatch("[^\r\n]+") do
		if line:match("^#") or line:match("^muzzle = ") or line:match("^sight = ") then
			continue
		end
		local name, shape, args = line:match("^%w+_(%w+) = (%w+)%((.*)$")
		assert(name and args and not model:FindFirstChild(name), line)
		local values = {}
		for n in args:gmatch("[%-%.%d]+") do
			table.insert(values, assert(tonumber(n)))
		end
		local cylinder = shape == "cyl"
		assert(cylinder or shape == "box", line)
		if cylinder then
			local radius = table.remove(values, 1)
			table.insert(values, 2, 2 * radius)
			table.insert(values, 3, 2 * radius)
		end
		local alpha = if #values == 13 then table.remove(values) else 1
		assert(#values == 12, line)
		local length, width, height, x, y, z, rx, ry, rz, red, green, blue = table.unpack(values)
		assert(rx == 0 and rz == 0, line)
		local part = r.Instance.new("Part")
		part.Name = name
		-- Sculta local XYZ map to Roblox -Z,-X,+Y. Cylinder length runs along local X.
		part.Size = r.Vector3.new(length, width, height)
		part.Shape = if cylinder then r.Enum.PartType.Cylinder else r.Enum.PartType.Block
		part.CFrame = r.CFrame.new(-y, z, -x)
			* r.CFrame.Angles(-math.rad(ry), 0, 0)
			* r.CFrame.fromMatrix(r.Vector3.zero, r.Vector3.new(0, 0, -1), r.Vector3.new(-1, 0, 0))
		if name == "Grip" then
			part.Size = r.Vector3.new(width, height, length)
			part.CFrame = r.CFrame.new()
			model.PrimaryPart = part
		end
		part.Transparency = 1 - alpha
		part.Color = r.Color3.new(red, green, blue)
		part.Material = r.Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = model
	end
	local function attach(name: string, y: number, z: number)
		local marker = r.Instance.new("Attachment")
		marker.Name = name
		marker.CFrame = r.CFrame.new(0, y, z)
		marker.Parent = model.PrimaryPart
	end
	attach("Muzzle", 0.43, -assert(tonumber(source:match("muzzle = ([%d%.]+)"))))
	attach("Sight", assert(tonumber(source:match("sight = ([%d%.]+)"))), -0.2)
	local path = "assets/weapons/" .. model.Name .. ".rbxm"
	fs.writeFile(path, r.serializeModel({ model }))
	local check = r.deserializeModel(fs.readFile(path))[1]
	assert(check.PrimaryPart == check.Grip and check.Grip.CFrame == r.CFrame.new())
	assert(check.Grip.Muzzle.CFrame.Z < 0 and check.Grip.Sight.CFrame.Y > 0)
	if check.Name == "Vesper_greybox" then
		assert(check.Lens.Transparency > 0.85)
	end
	assert(check.Magazine and check.Barrel and check.Receiver)
	for _, item in check:GetDescendants() do
		assert(
			item:IsA("Attachment")
				or (
					item:IsA("Part")
					and item.Anchored
					and not item.CanCollide
					and not item.CanTouch
					and not item.CanQuery
				)
		)
	end
	print(check.Name, #check:GetChildren())
end
for _, file in fs.readDir("art/weapons") do
	if file:match("_greybox%.sculta$") then
		build(file)
	end
end
