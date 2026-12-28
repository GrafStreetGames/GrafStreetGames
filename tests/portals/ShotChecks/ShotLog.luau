--!strict
-- Every shot a character fires, as this side's simulation has it.
local RunService = game:GetService("RunService")

local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

export type Shot = { id: number, origin: Vector3, direction: Vector3, root: Vector3, trips: number }
export type Log = { shots: { Shot }, stop: () -> () }

local ShotLog = {}

function ShotLog.start(character: Model): Log
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local shots: { Shot } = {}
	local last = (humanoid:GetAttribute("CombatShot") :: number?) or 0
	local bound = RunService:BindToSimulation(function()
		local id = (humanoid:GetAttribute("CombatShot") :: number?) or 0
		if id > last then
			last = id
			table.insert(shots, {
				id = id,
				origin = humanoid:GetAttribute("CombatShotOrigin") :: Vector3,
				direction = humanoid:GetAttribute("CombatShotDirection") :: Vector3,
				root = root.Position,
				trips = (portalState(root):GetAttribute("PortalTrips") :: number?) or 0,
			})
		end
	end, Enum.StepFrequency.Hz60, 2001)
	return {
		shots = shots,
		stop = function()
			bound:Disconnect()
		end,
	}
end

return ShotLog
