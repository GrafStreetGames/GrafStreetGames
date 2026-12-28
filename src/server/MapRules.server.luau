--!strict
-- Keeps players inside the map: invisible walls around it, and death for whoever falls out of it.
-- Also lets a body through the wall that carries a portal gate.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Map = require(sharedFolder.Config.Maps.City)
local Portals = require(sharedFolder.Config.Portals)

local city = Workspace:FindFirstChild(Map.Model)
if not city then
	return
end

-- The portal code opens only the part its rays hit, which is the thin gate panel. The wall behind the panel has to
-- join the same collision group, or it stops the body just before the portal's plane.
local BEHIND = 3
-- The portal code registers this group too, and either script can start first.
if not PhysicsService:IsCollisionGroupRegistered(Portals.WallGroup) then
	PhysicsService:RegisterCollisionGroup(Portals.WallGroup)
end
for _, panel in city:GetDescendants() do
	if panel:IsA("BasePart") and panel:HasTag("PortalSurface") and panel:GetAttribute("Moving") == false then
		local front = panel:GetAttribute("Front") :: Vector3
		local across = front:Cross(Vector3.yAxis)
		local wide = math.abs(across:Dot(panel.Size))
		-- Starts behind the panel's back face, and stays above the floor the gate stands on.
		local back = panel.Position - front * (math.abs(front:Dot(panel.Size)) / 2 + BEHIND / 2 + 0.05)
		local size = Vector3.new(
			math.abs(front.X) * BEHIND + math.abs(across.X) * wide,
			panel.Size.Y - 1,
			math.abs(front.Z) * BEHIND + math.abs(across.Z) * wide
		)
		for _, part in Workspace:GetPartBoundsInBox(CFrame.new(back + Vector3.yAxis * 0.25), size) do
			if part.CanCollide and part.Anchored and part:IsDescendantOf(city) then
				part.CollisionGroup = Portals.WallGroup
			end
		end
		-- Whoever steps out stands behind the panel for a moment. Where the floor ends at the panel, it goes on under it.
		local foot = panel.Position + front * 2 - Vector3.yAxis * (panel.Size.Y / 2 - 1)
		local floor = Workspace:Raycast(foot, -Vector3.yAxis * 3)
		local sole = foot - front * 3
		if floor and not Workspace:Raycast(sole, -Vector3.yAxis * 3) then
			local sill = Instance.new("Part")
			sill.Name = "GateSill"
			sill.Anchored = true
			sill.Transparency = 1
			sill.Size = Vector3.new(size.X, 1, size.Z)
			sill.Position = Vector3.new(back.X, floor.Position.Y - 0.5, back.Z)
			sill.Parent = city
		end
	end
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
