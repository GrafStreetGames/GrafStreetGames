--!strict
-- Keeps players inside the map: invisible walls around it, and death for whoever falls out of it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Map = require(ReplicatedStorage:WaitForChild("Shared").Config.Maps.City)

if not Workspace:FindFirstChild(Map.Model) then
	return
end

local bounds = Instance.new("Folder")
bounds.Name = "MapBounds"

local function wall(x: number, z: number, width: number, length: number)
	local part = Instance.new("Part")
	part.Name = "Wall"
	part.Anchored = true
	part.Locked = true
	part.Size = Vector3.new(width, Map.WallTop - Map.WallBottom, length)
	part.Position = Vector3.new(x, (Map.WallTop + Map.WallBottom) / 2, z)
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = bounds
end

local THICK = 4
for _, side in { -1, 1 } do
	wall(side * (Map.HalfWidth + THICK / 2), 0, THICK, 2 * (Map.HalfLength + THICK))
	wall(0, side * (Map.HalfLength + THICK / 2), 2 * Map.HalfWidth, THICK)
end
bounds.Parent = Workspace

RunService.PostSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			if root.Position.Y < Map.KillHeight then
				root:SetAttribute("CombatHealth", 0)
				humanoid.Health = 0
			end
		end
	end
end)
