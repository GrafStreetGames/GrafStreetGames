--!strict
-- Keeps players inside the map: invisible walls around it, and death for whoever falls out of it.
-- Also lets a body through the wall that carries a portal gate.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Map = require(sharedFolder.Config.Maps.Current).Bounds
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
		-- A pad may be turned or lean over, so the box is laid along its own face.
		local thin = math.abs(panel.CFrame:VectorToObjectSpace(front):Dot(panel.Size))
		local width = panel:GetAttribute("Width") :: number
		local height = panel:GetAttribute("Height") :: number
		local lean = if panel:GetAttribute("Pad") ~= nil then panel.CFrame.UpVector else Vector3.yAxis
		local facing = CFrame.lookAlong(panel.Position, front, lean)
		-- Starts behind the panel's back face, and stays above the floor the gate stands on.
		local back = facing * CFrame.new(0, 0.25, thin / 2 + BEHIND / 2 + 0.05)
		for _, part in Workspace:GetPartBoundsInBox(back, Vector3.new(width, height - 1, BEHIND)) do
			if part.CanCollide and part.Anchored and part:IsDescendantOf(city) then
				part.CollisionGroup = Portals.WallGroup
			end
		end
		-- Whoever steps out stands behind the panel for a moment. Where the floor ends at the panel, it goes on under it.
		local foot = panel.Position + front * 2 - Vector3.yAxis * (panel.Size.Y / 2 - 1)
		local floor = Workspace:Raycast(foot, -Vector3.yAxis * 3)
		local sole = foot - front * 3
		if lean == Vector3.yAxis and floor and not Workspace:Raycast(sole, -Vector3.yAxis * 3) then
			local sill = Instance.new("Part")
			sill.Name = "GateSill"
			sill.Anchored = true
			sill.Transparency = 1
			sill.Size = Vector3.new(width, 1, BEHIND)
			sill.CFrame = CFrame.lookAlong(Vector3.new(back.X, floor.Position.Y - 0.5, back.Z), front)
			sill.Parent = city
		end
	end
end

local bounds = Instance.new("Folder")
bounds.Name = "MapBounds"

local function wall(x: number, z: number, width: number, length: number): Part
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
	return part
end

local THICK = 4
local radius = Map.Radius
if radius then
	-- A round edge: 48 flat walls, their inner faces touching the circle.
	local SIDES = 48
	local wide = 2 * radius * math.tan(math.pi / SIDES) + 1
	for i = 1, SIDES do
		local turn = CFrame.Angles(0, (i - 0.5) * 2 * math.pi / SIDES, 0)
		local at = turn * Vector3.new(0, 0, radius + THICK / 2)
		wall(at.X, at.Z, wide, THICK).CFrame = turn
			+ Vector3.new(at.X, (Map.WallTop + Map.WallBottom) / 2, at.Z)
	end
else
	for _, side in { -1, 1 } do
		wall(side * (Map.HalfWidth + THICK / 2), 0, THICK, 2 * (Map.HalfLength + THICK))
		wall(0, side * (Map.HalfLength + THICK / 2), 2 * Map.HalfWidth, THICK)
	end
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
