--!strict
-- The tower test place only: G brings TESSUM down, R rebuilds it. The uprights in its lobby can also be shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local TowerCollapse = require(ServerScriptService.Server.TowerCollapse)

local remote = Instance.new("RemoteEvent")
remote.Name = "TowerTest"
remote.Parent = ReplicatedStorage

local city = workspace:WaitForChild("City")
TowerCollapse.Start(city:WaitForChild("TowerTessum") :: Model)

remote.OnServerEvent:Connect(function(_: Player, what: unknown)
	if what == "drop" then
		TowerCollapse.Drop()
	elseif what == "rebuild" then
		TowerCollapse.Rebuild()
	end
end)
Players.RespawnTime = 3
