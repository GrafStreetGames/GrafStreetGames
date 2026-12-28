--!strict
-- A test range for portal pads: every size, both bends, a leaning ceiling and the side of a fat pillar, with a figure
-- beside each for scale. Only in pads-test.project.json, never in the game.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PortalPad = require(ReplicatedStorage.Shared.PortalPad)
local Portals = require(ReplicatedStorage.Shared.Config.Portals)

if not PhysicsService:IsCollisionGroupRegistered(Portals.WallGroup) then
	PhysicsService:RegisterCollisionGroup(Portals.WallGroup)
end

local map = Instance.new("Model")
map.Name = "PadTestMap_greybox"
map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local WALL = Color3.fromRGB(58, 64, 78)
local FLOOR = Color3.fromRGB(44, 48, 58)

local function block(name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Concrete
	part.Parent = map
	return part
end

-- A pad whose face follows `points`, with a solid wall behind each piece.
local function pad(name: string, points: { Vector3 }, height: number, up: Vector3?)
	for _, blank in PortalPad.layout(points, height, up) do
		local part = block(`{name} {blank.index}`, blank.size, blank.cframe, WALL)
		part.Material = Enum.Material.SmoothPlastic
		part:SetAttribute("Pad", name)
		part:SetAttribute("Piece", blank.index)
		part:SetAttribute("Width", blank.width)
		part:SetAttribute("Height", blank.height)
		part:SetAttribute("Front", blank.front)
		part:SetAttribute("Moving", false)
		part:AddTag("PortalSurface")
		part:AddTag(Portals.WallTag)
		local behind = block(
			"Backing",
			Vector3.new(blank.width, height + 2, 2),
			-- The part's Z is the way out of the face.
			blank.cframe * CFrame.new(0, 0, -(blank.size.Z / 2 + 1.02)),
			WALL
		)
		behind.CollisionGroup = Portals.WallGroup
	end
end

-- Joints of `count` pieces `width` wide turning `turn` degrees each, round `middle`. Above zero bends outward.
local function arc(middle: Vector3, count: number, width: number, turn: number): { Vector3 }
	local points = { Vector3.zero }
	for index = 1, count do
		local angle = math.rad(turn * (index - (count + 1) / 2))
		points[index + 1] = points[index] + Vector3.new(math.cos(angle), 0, -math.sin(angle)) * width
	end
	local shift = middle - (points[1] + points[count + 1]) / 2
	for index, point in points do
		points[index] = point + shift
	end
	return points
end

block("Floor", Vector3.new(460, 2, 240), CFrame.new(20, -1, 0), FLOOR)

-- The row of pads facing +Z, smallest to largest, then the two bent ones.
pad("small", arc(Vector3.new(-150, 0, -60), 1, 14, 0), 12)
pad("normal", arc(Vector3.new(-117, 0, -60), 1, 32, 0), 20)
pad("big", arc(Vector3.new(-67, 0, -60), 1, 48, 0), 28)
pad("landmark", arc(Vector3.new(7, 0, -60), 1, 80, 0), 28)
pad("outward", arc(Vector3.new(90, 0, -60), 5, 14, 10), 22)
pad("inward", arc(Vector3.new(170, 0, -60), 4, 16, -10), 22)

-- A ceiling that leans out over the floor, on a wall of its own.
local lean = math.rad(60)
pad(
	"ceiling",
	{ Vector3.new(-16, 16, 40), Vector3.new(16, 16, 40) },
	16,
	Vector3.new(0, math.cos(lean), math.sin(lean))
)
block("Ceiling post", Vector3.new(4, 18, 4), CFrame.new(-20, 9, 38), WALL)
block("Ceiling post", Vector3.new(4, 18, 4), CFrame.new(20, 9, 38), WALL)

-- Round a pillar's side: the face of a very fat column, turned to face +Z.
pad("pillar", arc(Vector3.new(90, 0, 30), 3, 14, 10), 24)
block("Pillar core", Vector3.new(30, 26, 18), CFrame.new(90, 13, 17), WALL)

local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(-20, 0.5, 0)
spawn.Neutral = true
spawn.Parent = map

map.Parent = workspace

-- Evening, so the pads read as they do in the city.
Lighting.ClockTime = 18.3
Lighting.Brightness = 1.5
Lighting.Ambient = Color3.fromRGB(80, 84, 104)
Lighting.OutdoorAmbient = Color3.fromRGB(90, 96, 120)

local function lockFirstPerson(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end
Players.PlayerAdded:Connect(lockFirstPerson)
for _, player in Players:GetPlayers() do
	lockFirstPerson(player)
end

-- A still figure the size of a player beside each pad of the row.
for _, x in { -140, -99, -41, 49, 130, 207 } do
	local figure = Players:CreateHumanoidModelFromDescription(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	figure.Name = "Scale figure"
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	figure:PivotTo(CFrame.new(x, 3.2, -54))
	root.Anchored = true
	for _, part in figure:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = Color3.fromRGB(196, 200, 210)
		end
	end
	figure.Parent = map
end
