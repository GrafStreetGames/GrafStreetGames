--!strict
-- The tower test place only: runs on each client (RunContext), plays the fall and reads the test keys.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local TowerCollapse =
	require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("TowerCollapse") :: ModuleScript) :: any

local remote = ReplicatedStorage:WaitForChild("TowerTest") :: RemoteEvent
UserInputService.InputBegan:Connect(function(input: InputObject, taken: boolean)
	if taken then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		remote:FireServer("drop")
	elseif input.KeyCode == Enum.KeyCode.R then
		remote:FireServer("rebuild")
	end
end)
TowerCollapse.start(workspace:WaitForChild("City"):WaitForChild("TowerTessum") :: Model)
