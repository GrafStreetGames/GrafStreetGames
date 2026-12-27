--!strict
-- Brings dead players back. The movement setup turns the Humanoid state machine off, and without it a Humanoid
-- at zero health never enters Dead, so the engine's own respawn does not run.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local dead: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function isDead(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return humanoid.Health <= 0 or (root ~= nil and root:GetAttribute("CombatHealth") == 0)
end

RunService.PostSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or dead[character] or not isDead(character) then
			continue
		end
		dead[character] = true
		task.delay(Players.RespawnTime, function()
			-- Something else may have respawned or removed the player meanwhile.
			if player.Parent == Players and player.Character == character then
				player:LoadCharacterAsync()
			end
		end)
	end
end)
