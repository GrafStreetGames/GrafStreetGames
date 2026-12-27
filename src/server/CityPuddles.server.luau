--!strict
-- Rain water standing in the under layer of the city. Terrain water is the one surface on which the engine mirrors the
-- real scene. On the server, so that everyone has the same ground. A hand deep: nobody swims in it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local rule = require(ReplicatedStorage:WaitForChild("Shared").Config.CityUnder).puddles

for _, marker in CollectionService:GetTagged(rule.tag) do
	if marker:IsA("BasePart") and marker:IsDescendantOf(Workspace) then
		local floor = marker.Position.Y - marker.Size.Y / 2
		local top = floor + rule.rise
		Workspace.Terrain:FillBlock(
			CFrame.new(marker.Position.X, top - rule.depth / 2, marker.Position.Z),
			Vector3.new(marker.Size.X, rule.depth, marker.Size.Z),
			Enum.Material.Water
		)
	end
end
