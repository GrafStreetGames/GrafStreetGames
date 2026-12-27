--!strict

-- Standalone combat worktree fixture. Never add scenery to an authored map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config.Combat)
local WallRunLane = require(script.Parent.WallRunLane_greybox)

local Range = {}
local steel = Color3.fromRGB(34, 45, 58)
local slate = Color3.fromRGB(76, 93, 108)
local amber = Color3.fromRGB(255, 163, 53)
local mint = Color3.fromRGB(90, 242, 205)
local white = Color3.fromRGB(242, 247, 250)

local roots: { Part } = {}

local function block(parent: Instance, name: string, position: Vector3, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Position = position
	part.Size = size
	part.Color = color
	part.Material = if name == "Deck" or name == "Cover"
		then Enum.Material.Concrete
		else Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function trim(parent: Instance, position: Vector3, size: Vector3, color: Color3)
	local stripe = block(parent, "Trim", position, size, color)
	stripe.Material = Enum.Material.Neon
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.CanTouch = false
	return stripe
end

local function target(parent: Instance, x: number, distance: number)
	local model = Instance.new("Model")
	model.Name = `Plate_{distance}`
	model:SetAttribute("CombatTarget", true)
	local base = Vector3.new(x, 0, -distance)
	block(parent, "Stand", base + Vector3.yAxis * 0.9, Vector3.new(0.4, 1.8, 0.4), steel)
	local root = block(model, "HumanoidRootPart", base + Vector3.yAxis * 3.3, Vector3.new(2.8, 3, 0.6), white)
	local head = block(model, "Head", base + Vector3.yAxis * 5.5, Vector3.new(1.6, 1.4, 0.6), amber)
	root.Material = Enum.Material.Metal
	head.Material = Enum.Material.Metal
	local mark = trim(model, root.Position + Vector3.zAxis * 0.32, Vector3.new(1, 1, 0.04), amber)
	mark.Orientation = Vector3.new(0, 0, 45)
	local visor = trim(model, head.Position + Vector3.zAxis * 0.32, Vector3.new(1.2, 0.25, 0.04), steel)
	visor.Material = Enum.Material.SmoothPlastic
	model.PrimaryPart = root

	-- CombatHealth controls this reusable plate. Never kill its rig.
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.MaxHealth = Config.MaxHealth
	humanoid.Health = Config.MaxHealth
	humanoid.Parent = model
	root:SetAttribute("CombatHealth", Config.MaxHealth)
	root:SetAttribute("CombatResetAt", 0)

	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(86, 21)
	sign.StudsOffsetWorldSpace = Vector3.yAxis * math.max(2, distance * 0.085)
	sign.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = steel
	label.BorderSizePixel = 0
	label.TextColor3 = white
	label.TextSize = 12
	label.Font = Enum.Font.GothamBold
	label.Parent = sign
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(0, 1)
	bar.BorderSizePixel = 0
	bar.Parent = label

	local function render()
		local hp = root:GetAttribute("CombatHealth") :: number
		local alive = hp > 0
		local color = if hp > Config.MaxHealth / 2 then mint else amber
		label.Text = if alive then `{distance} / {math.ceil(hp)} HP` else `{distance}   /   DOWN`
		label.TextColor3 = if alive then white else amber
		bar.Size = UDim2.new(hp / Config.MaxHealth, 0, 0, 4)
		bar.BackgroundColor3 = color
		root.Color = if hp == Config.MaxHealth then white else color
		for _, plate in { root, head } do
			plate.CanCollide = false
			plate.CanQuery = alive
			plate.Transparency = if alive then 0 else 0.88
		end
		mark.Transparency = if alive then 0 else 1
		visor.Transparency = mark.Transparency
	end
	render()
	model.Parent = parent
	table.insert(roots, root)
	local displayed = Config.MaxHealth
	RunService.PostSimulation:Connect(function()
		local hp = root:GetAttribute("CombatHealth") :: number
		if displayed ~= hp then
			displayed = hp
			render()
		end
	end)
end

function Range.Start()
	if not RunService:IsStudio() or not RunService:IsServer() then
		return
	end
	-- Local integration fixture only. Keep the baked city asset unchanged.
	if
		workspace:FindFirstChild("CityLook") and not workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	then
		local practice = Instance.new("Folder")
		practice.Name = "CityPractice_greybox"
		local spawn = Instance.new("SpawnLocation")
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Transparency = 1
		spawn.Size = Vector3.new(1, 0.2, 1)
		spawn.Position = Vector3.new(0, -0.1, 0)
		spawn.Parent = practice
		target(practice, 0, 24)
		target(practice, -9, 42)
		target(practice, 8, 55)
		target(practice, -5, 70)
		practice.Parent = workspace
		return
	end
	for _, item in workspace:GetDescendants() do
		if item:IsA("BasePart") and not item:IsA("Terrain") then
			return
		end
	end
	if workspace.Terrain:CountCells() > 0 then
		return
	end

	local range = Instance.new("Folder")
	range.Name = "Range_greybox"
	block(range, "Deck", Vector3.new(0, -1, -126), Vector3.new(90, 2, 284), slate)
	block(range, "Backstop", Vector3.new(0, 10, -266), Vector3.new(90, 20, 4), steel)
	for _, side in { -1, 1 } do
		block(range, "Rail", Vector3.new(side * 44, 2, -126), Vector3.new(2, 4, 284), steel)
		trim(range, Vector3.new(side * 44, 4, -126), Vector3.new(0.4, 0.1, 284), mint)
		block(range, "Cover", Vector3.new(side * 10, 2.75, -10), Vector3.new(8, 5.5, 3), steel)
		trim(range, Vector3.new(side * 10, 5, -8.48), Vector3.new(8, 0.22, 0.04), amber)
	end
	for _, distance in { 24, 65, 130, 240 } do
		trim(range, Vector3.new(0, 0.01, -distance), Vector3.new(86, 0.02, 0.14), mint)
	end
	target(range, 0, 24)
	target(range, -26, 65)
	target(range, 25, 130)
	-- A clear long lane for observing drop and time of flight.
	target(range, -38, 240)

	local pad = Instance.new("SpawnLocation")
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 0
	pad.Size = Vector3.new(1, 0.2, 1)
	pad.CFrame = CFrame.new(0, -0.1, 0)
	pad.Transparency = 1
	pad.Parent = range
	WallRunLane.build(range)
	range.Parent = workspace
end

function Range.Simulate(now: number)
	for _, root in roots do
		if (root:GetAttribute("CombatHealth") :: number) <= 0 then
			local resetAt = root:GetAttribute("CombatResetAt") :: number
			if resetAt == 0 then
				root:SetAttribute("CombatResetAt", now + Config.RespawnTime)
			elseif now >= resetAt then
				root:SetAttribute("CombatHealth", Config.MaxHealth)
				root:SetAttribute("CombatResetAt", 0)
			end
		end
	end
end

return Range
