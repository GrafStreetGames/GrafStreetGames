--!strict
-- Brings dead players back. The movement setup turns the Humanoid state machine off, and without it a Humanoid
-- at zero health never enters Dead, so the engine's own respawn does not run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- On the city map the match owns death and respawn (src/server/Match). This stays for the other places.
local Map = require(ReplicatedStorage:WaitForChild("Shared").Config.Maps.Current).Bounds
if Workspace:FindFirstChild(Map.Model) then
	return
end

-- Seconds between tries when loading a character fails. After the last one the player stays dead.
local RETRY_DELAYS = { 1, 2, 4 }

local weak = { __mode = "k" }
local dead: { [Model]: boolean } = setmetatable({}, weak) :: any
local hadRoot: { [Model]: boolean } = setmetatable({}, weak) :: any

local function isDead(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		hadRoot[character] = true
	elseif hadRoot[character] then
		-- The engine destroys parts that fall below its limit.
		return true
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	return humanoid.Health <= 0 or (root ~= nil and root:GetAttribute("CombatHealth") == 0)
end

local function respawn(player: Player, character: Model)
	task.wait(Players.RespawnTime)
	for attempt = 1, #RETRY_DELAYS + 1 do
		-- Something else may have respawned or removed the player meanwhile. A character that is gone without a
		-- replacement still has to be brought back.
		if player.Parent ~= Players or (player.Character ~= nil and player.Character ~= character) then
			return
		end
		local ok, problem = pcall(player.LoadCharacterAsync, player)
		if ok then
			return
		end
		warn(`Respawn of {player.UserId} failed (try {attempt}): {problem}`)
		local delay = RETRY_DELAYS[attempt]
		if delay then
			task.wait(delay)
		end
	end
end

RunService.PostSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or dead[character] or not isDead(character) then
			continue
		end
		dead[character] = true
		task.spawn(respawn, player, character)
	end
end)
