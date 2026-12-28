--!strict
-- Carries a character at a set speed into a portal and out of the other, identically on the server and the client,
-- so that the portal is the only thing that can cause a correction or a jump.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local AFTER = 12 -- steps to keep the speed after the trip

export type Plan = {
	step: number, -- when to start, in simulation steps
	length: number, -- give up after this many steps without a trip
	start: CFrame,
	velocity: Vector3,
	walk: boolean?, -- the keys move the character, and `velocity` is only what is expected
	entry: CFrame,
	exit: CFrame,
}

local Drive = {}

-- Puts the wall behind a portal in the group that lets bodies in, as Placement does. For portals put down directly.
function Drive.hold(portal: CFrame)
	local hit = workspace:Raycast(portal * Vector3.new(0, 0, -1), portal.LookVector * -2)
	if hit then
		hit.Instance.CollisionGroup = Config.WallGroup
	end
end

function Drive.now(): number
	return math.round(time() * 60)
end

-- Runs before the game's own simulation. Holds only the horizontal speed when the plan has no vertical one.
function Drive.bind(root: BasePart, plan: Plan): RBXScriptConnection
	return RunService:BindToSimulation(function()
		local elapsed = Drive.now() - plan.step
		if elapsed < 0 or elapsed > plan.length then
			return
		end
		if elapsed == 0 then
			root.CFrame = plan.start
			portalState(root):SetAttribute("TestTrips", portalState(root):GetAttribute("PortalTrips"))
			portalState(root):SetAttribute("TestTripStep", 0)
		end
		local velocity = plan.velocity
		if portalState(root):GetAttribute("PortalTrips") ~= portalState(root):GetAttribute("TestTrips") then
			if portalState(root):GetAttribute("TestTripStep") == 0 then
				portalState(root):SetAttribute("TestTripStep", Drive.now())
			end
			if Drive.now() - portalState(root):GetAttribute("TestTripStep") :: number > AFTER then
				return
			end
			velocity = PortalMath.transform(plan.entry, plan.exit):VectorToWorldSpace(velocity)
		end
		if plan.walk then
			return
		end
		if plan.velocity.Y == 0 then
			velocity += Vector3.yAxis * root.AssemblyLinearVelocity.Y
		end
		root.AssemblyLinearVelocity = velocity
		-- No keys are held, and movement would brake a plain fall. Earned speed it leaves alone.
		local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:SetAttribute("MovePlain", false)
		end
	end, Enum.StepFrequency.Hz60, 1999)
end

return Drive
