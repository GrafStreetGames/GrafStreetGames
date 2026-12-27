--!strict
-- Portal test place only: runs every sheet and keeps opening and closing spot B.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.PortalSurface)
local PortalSurface = require(ReplicatedStorage.Client.Effects.PortalSurface)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
if not PortalSurface.start() then
	return
end
while task.wait(3) do
	for _, anchor in CollectionService:GetTagged(Config.TAG) do
		if anchor:IsA("BasePart") and anchor.Parent and anchor.Parent.Name == "SpotB" then
			if PortalSurface.getState(anchor) == "closed" then
				PortalSurface.open(anchor)
			else
				PortalSurface.close(anchor)
			end
		end
	end
end
