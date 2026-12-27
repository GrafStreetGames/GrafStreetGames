--!strict
-- What a gadget looks like as it goes off: the fuse blink, and a voxel ring that
-- runs out to the blast's real radius. Each client draws its own.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PIECES = 40
local SPREAD = 0.22
local FADE = 0.45
local orange = Color3.fromRGB(255, 163, 53)
local dim = Color3.fromRGB(90, 60, 30)

local lamps: { [BasePart]: number } = {}

local function cube(size: number, position: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = orange
	part.Size = Vector3.one * size
	part.Position = position
	part.Parent = workspace.CurrentCamera
	return part
end

local function fly(part: Part, to: Vector3)
	TweenService:Create(part, TweenInfo.new(SPREAD, Enum.EasingStyle.Quad), { Position = to }):Play()
	TweenService:Create(
		part,
		TweenInfo.new(FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Transparency = 1, Size = part.Size * 0.3 }
	):Play()
	task.delay(FADE, part.Destroy, part)
end

local function blast(marker: BasePart)
	local radius = marker:GetAttribute("Radius")
	if type(radius) ~= "number" then
		return
	end
	local center = marker.Position
	for index = 1, PIECES do
		local angle = index / PIECES * math.pi * 2
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		fly(cube(0.75, center + way), center + way * radius)
		-- A shorter, higher crown so it reads from close by.
		if index % 4 == 0 then
			fly(cube(1, center), center + (way + Vector3.yAxis).Unit * radius * 0.5)
		end
	end
	local light = Instance.new("PointLight")
	light.Color = orange
	light.Range = radius * 2
	light.Brightness = 4
	light.Parent = marker
	TweenService:Create(light, TweenInfo.new(FADE), { Brightness = 0 }):Play()
end

local function added(child: Instance)
	if child.Name == "Blast" and child:IsA("BasePart") then
		-- The attribute and position arrive with the instance.
		blast(child)
	elseif child.Name == "Burst" then
		local lamp = child:WaitForChild("Lamp", 1)
		if lamp and lamp:IsA("BasePart") then
			lamps[lamp] = os.clock()
		end
	end
end

local function watch(folder: Instance)
	if folder.Name ~= "Gadgets" or not folder:IsA("Folder") then
		return
	end
	folder.ChildAdded:Connect(added)
	for _, child in folder:GetChildren() do
		task.spawn(added, child)
	end
end

workspace.ChildAdded:Connect(watch)
for _, child in workspace:GetChildren() do
	watch(child)
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for lamp, since in lamps do
		if not lamp.Parent then
			lamps[lamp] = nil
			continue
		end
		-- Faster as the fuse runs down.
		local age = now - since
		lamp.Color = if math.floor(age * (3 + age * 4) * 2) % 2 == 0 then orange else dim
	end
end)
