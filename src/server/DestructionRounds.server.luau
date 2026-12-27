--!strict
-- Makes the map whole for every new match, and again when the warm-up ends, so that no rubble carries over.
-- Only reads the match state; where no match runs, this waits for ever.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DestructionService = require(script.Parent.DestructionService)

local state = ReplicatedStorage:WaitForChild("MatchState", math.huge) :: Instance

local function reset()
	DestructionService.ResetRound()
end

state:GetAttributeChangedSignal("MatchId"):Connect(reset)
state:GetAttributeChangedSignal("Phase"):Connect(function()
	if state:GetAttribute("Phase") == "Live" then
		reset()
	end
end)
