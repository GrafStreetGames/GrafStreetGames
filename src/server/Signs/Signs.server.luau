--!strict
-- Wires the power of the signs to destruction, and gives it back when a round starts. Bullets come in through
-- src/server/DestructionHits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DestructionService = require(script.Parent.Parent.DestructionService)
local SignPower = require(script.Parent.SignPower)

-- Every part of a building is reported before it is destroyed or falls, so a sign goes dark with its wall.
DestructionService.OnPartBroken(function(part: BasePart, position: Vector3, player: Player?)
	SignPower.PartBroken(part, position, player)
end)

-- A new match, a new warm-up and the start of the live round: every sign has power again.
local state = ReplicatedStorage:WaitForChild("MatchState", math.huge) :: Instance
state:GetAttributeChangedSignal("MatchId"):Connect(SignPower.Reset)
state:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = state:GetAttribute("Phase")
	if phase == "Warmup" or phase == "Live" then
		SignPower.Reset()
	end
end)
