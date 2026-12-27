--!strict
-- A dead body breaks into a few voxel pieces that drop and fade, so nobody takes it for a living one. Looks only,
-- on every screen: the body itself stays where it is, unseen, until the server replaces it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Collapse)
local Config = require(ReplicatedStorage.Shared.Config.Match).Collapse
local Style = require(script.Parent.Style)

local Collapse = {}

type Piece = { part: Part, start: Vector3, velocity: Vector3, spin: Vector3, floor: number }
type Burst = { folder: Folder, pieces: { Piece }, began: number }

-- Set here and nowhere else: the server never changes these on a dead body, so they stay.
local function hide(item: Instance)
	if item:IsA("BasePart") then
		item.Transparency = 1
		item.CastShadow = false
	elseif item:IsA("Decal") then
		-- Removed, not faded: the portal views copy a character again when a face goes.
		task.defer(item.Destroy, item)
	end
end

local function floorUnder(at: Vector3): number
	local bodies = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodies
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(at, Vector3.new(0, -60, 0), params)
	return if hit then hit.Position.Y + Config.size / 2 else at.Y - 3
end

local function burst(root: BasePart, side: string): Burst?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	-- Under the camera, like the other things only this screen has, so the portal views leave them alone.
	local folder = Instance.new("Folder")
	folder.Name = "Collapse"
	folder.Parent = camera
	local random = Random.new()
	local centre = root.Position
	local floor = floorUnder(centre)
	local team = Style.color(side)
	local pieces = {}
	for index = 1, Config.pieces do
		local part = Instance.new("Part")
		part.Size = Vector3.one * Config.size
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		-- Team colour with some ink, so it is clear who went down.
		part.Color = if index % 3 == 0 then Style.ink else team
		-- Spread over the height of a body, thrown outwards all round.
		local height = (index / Config.pieces) * 4 - 2.4
		local angle = index * 2.4 + random:NextNumber(-0.4, 0.4)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local start = centre + out * 0.5 + Vector3.new(0, height, 0)
		part.Position = start
		part.Parent = folder
		table.insert(pieces, {
			part = part,
			start = start,
			velocity = out * Config.speed * random:NextNumber(0.3, 1)
				+ Vector3.new(0, Config.lift * random:NextNumber(0.3, 1), 0),
			spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)),
			floor = floor,
		})
	end
	return { folder = folder, pieces = pieces, began = os.clock() }
end

function Collapse.new()
	local gone: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local bursts: { Burst } = {}

	local api = {}

	function api.update()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if not character or gone[character] then
				continue
			end
			local root = character:FindFirstChild("HumanoidRootPart")
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not root or not root:IsA("BasePart") or not humanoid then
				continue
			end
			if humanoid.Health > 0 and root:GetAttribute("CombatHealth") ~= 0 then
				continue
			end
			gone[character] = true
			for _, item in character:GetDescendants() do
				hide(item)
			end
			character.DescendantAdded:Connect(hide)
			local made = burst(root, Style.side(player))
			if made then
				table.insert(bursts, made)
			end
		end

		local now = os.clock()
		for index = #bursts, 1, -1 do
			local each = bursts[index]
			local age = now - each.began
			local faded = Motion.faded(age, Config.hold, Config.fade)
			if faded >= 1 then
				each.folder:Destroy()
				table.remove(bursts, index)
				continue
			end
			for _, piece in each.pieces do
				local at, air = Motion.at(piece.start, piece.velocity, Config.gravity, piece.floor, age)
				local turn = piece.spin * math.min(air, 1) * Config.spin
				piece.part.CFrame = CFrame.new(at) * CFrame.Angles(turn.X, turn.Y, turn.Z)
				piece.part.Transparency = faded
			end
		end
	end

	return api
end

return Collapse
