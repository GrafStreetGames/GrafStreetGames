--!strict

local RunService = game:GetService("RunService")

type Group = {
	Setup: () -> (),
	Step: (number) -> (),
}

local Simulation = {}
local started = false
-- Optional lane modules have no static path until their own PRs land.
local loadGroup: (ModuleScript) -> Group = require

function Simulation.Start()
	if started then
		return
	end
	started = true
	require(script.Parent.Avatars).start()

	-- Order is part of the contract. A portal transforms the result of movement.
	local groups: { Group } = {}
	for _, name in { "Shuttles", "Lifts", "Movement", "Portals", "Combat" } do
		local child = script.Parent:FindFirstChild(name)
		if child then
			assert(child:IsA("ModuleScript"), name .. " must be a ModuleScript")
			local group = loadGroup(child)
			assert(
				type(group.Setup) == "function" and type(group.Step) == "function",
				name .. " has an invalid API"
			)
			table.insert(groups, group)
		end
	end
	table.freeze(groups)

	for _, group in groups do
		group.Setup()
	end

	RunService:BindToSimulation(function(dt: number)
		for _, group in groups do
			group.Step(dt)
		end
	end, Enum.StepFrequency.Hz60)
end

return Simulation
