--!strict
-- Local, non-queryable engine pods. Keep them under the character for portal views.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoloView = require(script.Parent.SoloView)

local function block(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	lit: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = offset
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Color = color
	p.Material = if lit then Enum.Material.Neon else Enum.Material.Metal
	p.Parent = model
	return p
end

local function create(torso: BasePart)
	local model = Instance.new("Model")
	model.Name = "JetExhaust"
	local flames: { Part } = {}
	for _, side in { -1, 1 } do
		local x = side * 0.67
		block(
			model,
			"Housing",
			Vector3.new(0.48, 1.05, 0.54),
			CFrame.new(x, 0, 0),
			Color3.fromRGB(34, 46, 58),
			false
		)
		block(
			model,
			"Collar",
			Vector3.new(0.54, 0.2, 0.6),
			CFrame.new(x, -0.38, 0),
			Color3.fromRGB(112, 133, 145),
			false
		)
		block(
			model,
			"Igniter",
			Vector3.new(0.36, 0.36, 0.4),
			CFrame.new(x, -0.68, 0),
			Color3.fromRGB(255, 230, 155),
			true
		)
		local plume = block(
			model,
			"Plume",
			Vector3.new(0.26, 1, 0.28),
			CFrame.new(x, -1.33, 0),
			Color3.fromRGB(255, 110, 50),
			true
		)
		table.insert(flames, plume)
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(torso.CFrame)
	model.Parent = torso.Parent
	return { model = model, flames = flames, torso = torso }
end

local active: { [Player]: { model: Model, torso: BasePart, flames: { Part } } } = {}
local function stop(player: Player)
	local pair = active[player]
	if pair then
		pair.model:Destroy()
		active[player] = nil
	end
end
Players.PlayerRemoving:Connect(stop)
-- Follow the chest after CombatPresentation updates the visible rig.
RunService:BindToRenderStep("JetExhaust", Enum.RenderPriority.Character.Value + 1, function()
	for _, player in Players:GetPlayers() do
		local preview = player == Players.LocalPlayer
		if preview and not SoloView.active() then
			stop(player)
			continue
		end
		local c = player.Character
		local parent = if preview then workspace.CurrentCamera else c
		local visible = parent and parent:FindFirstChild("VisibleAvatar")
		local source = if preview then visible else visible or c
		local torso = source and source:FindFirstChild("UpperTorso")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if
			not torso
			or not torso:IsA("BasePart")
			or not torso:IsDescendantOf(workspace)
			or not root
			or root:GetAttribute("MoveState") ~= "Jetpack"
			or root:GetAttribute("CombatHealth") == 0
		then
			stop(player)
			continue
		end
		local pair = active[player]
		if not pair or pair.torso ~= torso or not pair.model.Parent then
			stop(player)
			pair = create(torso)
			active[player] = pair
		end
		local base = torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2 + 0.34) * CFrame.Angles(-0.22, 0, 0)
		pair.model:PivotTo(base)
		for i, flame in pair.flames do
			local length = 1.34 + 0.26 * math.sin(time() * 42 + i * 3)
			flame.Size = Vector3.new(0.26, length, 0.28)
			flame.CFrame = base * CFrame.new(if i == 1 then -0.67 else 0.67, -0.84 - length / 2, 0)
		end
	end
end)
