--!strict
-- Greybox test range for the portals lane. Only in portals-test.project.json, never in the game.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local map = Instance.new("Model")
map.Name = "PortalTestMap_greybox"
map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, marked: boolean?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	if marked then
		CollectionService:AddTag(part, "PortalWall")
	end
	part.Parent = map
end

local GREY = Color3.fromRGB(150, 155, 165)
-- Each wall has its own colour so a screenshot shows which way a portal looks.
block("Floor", Vector3.new(200, 2, 200), CFrame.new(0, -1, 0), GREY)
block("North_red", Vector3.new(200, 60, 4), CFrame.new(0, 30, -102), Color3.fromRGB(200, 80, 80), true)
block("South_blue", Vector3.new(200, 60, 4), CFrame.new(0, 30, 102), Color3.fromRGB(80, 110, 200), true)
block("East_green", Vector3.new(4, 60, 200), CFrame.new(102, 30, 0), Color3.fromRGB(80, 170, 100), true)
block("West_yellow", Vector3.new(4, 60, 200), CFrame.new(-102, 30, 0), Color3.fromRGB(210, 180, 80), true)
block("Narrow", Vector3.new(4, 20, 1), CFrame.new(-40, 10, -40), GREY, true) -- too narrow for a portal
block("Unmarked", Vector3.new(20, 20, 2), CFrame.new(40, 10, -40), GREY) -- refused once walls must be marked
block(
	"Leaning",
	Vector3.new(20, 20, 2),
	CFrame.new(40, 9, 40) * CFrame.Angles(math.rad(-10), 0, 0),
	GREY,
	true
)
block(
	"Slope",
	Vector3.new(20, 20, 2),
	CFrame.new(-40, 6, 40) * CFrame.Angles(math.rad(-45), 0, 0),
	GREY,
	true
) -- too flat
block("Ledge", Vector3.new(30, 2, 20), CFrame.new(0, 39, -90), GREY) -- high exit, above North_red's middle
for i = 0, 7 do -- landmarks for judging the view through a portal
	local angle = i * math.pi / 4
	local at = Vector3.new(math.cos(angle) * 60, 5, math.sin(angle) * 60)
	block(`Pillar{i}`, Vector3.new(4, 10, 4), CFrame.new(at), Color3.fromHSV(i / 8, 0.7, 0.9))
end

local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Neutral = true
spawn.Parent = map

map.Parent = workspace

-- Portals are made for first person. The real camera belongs to the movement lane.
local function lockFirstPerson(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end
Players.PlayerAdded:Connect(lockFirstPerson)
for _, player in Players:GetPlayers() do
	lockFirstPerson(player)
end

-- Client scripts only run from somewhere clients can see.
for _, child in script.Parent:GetChildren() do
	if child:IsA("Script") and child.RunContext == Enum.RunContext.Client then
		child:Clone().Parent = ReplicatedStorage
	end
end
