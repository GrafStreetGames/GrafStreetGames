--!strict
-- Wires the power of the signs to what breaks them, and gives it back when a round starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Simulation.Combat)
local SignPower = require(script.Parent.SignPower)

-- Bullets.
Combat.OnImpact(function(part: BasePart, position: Vector3, player: Player)
	SignPower.PartBroken(part, position, player)
end)

-- Destruction, once it is in the game: it reports every part before it destroys or moves it.
local destruction = (script.Parent.Parent :: Instance):FindFirstChild("DestructionService")
if destruction and destruction:IsA("ModuleScript") then
	local service = require(destruction) :: any
	service.OnPartBroken(SignPower.PartBroken)
end

-- A new warm-up and the start of the live round: every sign has power again.
local state = ReplicatedStorage:WaitForChild("MatchState", 10)
if state then
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = state:GetAttribute("Phase")
		if phase == "Warmup" or phase == "Live" then
			SignPower.Reset()
		end
	end)
end
