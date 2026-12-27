--!strict
-- Listens for shots, so that the people can run: every player's shot counter, the point the shot left from and the
-- point it lands. Only reads what the simulation already publishes; nothing here decides anything.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityWalkers"))
local Walkers = require("./Walkers")

local Gunfire = {}

local seen: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local last = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = false

function Gunfire.step()
	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid then
			continue
		end
		local shot = humanoid:GetAttribute("CombatShot")
		if typeof(shot) ~= "number" then
			continue
		end
		local before = seen[player]
		if before == nil or shot <= before then
			seen[player] = shot
			continue
		end
		if clock - last < 1 / Config.shotsPerSecond then
			continue -- kept for the next frame
		end
		seen[player] = shot
		local origin = humanoid:GetAttribute("CombatShotOrigin")
		local way = humanoid:GetAttribute("CombatShotDirection")
		if typeof(origin) ~= "Vector3" then
			continue
		end
		last = clock
		Walkers.scatter(origin)
		if typeof(way) == "Vector3" and way.Magnitude > 0.1 then
			params.FilterDescendantsInstances = { character }
			local hit = Workspace:Raycast(origin, way.Unit * 600, params)
			if hit then
				Walkers.scatter(hit.Position, Config.fright * 0.6)
			end
		end
	end
end

return Gunfire
