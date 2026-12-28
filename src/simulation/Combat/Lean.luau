--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local tuning = require(ReplicatedStorage.Shared.Config.Lean)

local Lean = {}

-- The simulation and view use the same horizontal axis even while looking
-- uphill. Direction alone cannot supply a right vector at the poles.
function Lean.offset(direction: Vector3, amount: number): Vector3
	local right = direction:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-5 then
		return Vector3.zero
	end
	return right.Unit * (tuning.distance * math.clamp(amount, -1, 1))
end

function Lean.step(
	character: Model,
	origin: Vector3,
	direction: Vector3,
	amount: number,
	ads: boolean,
	left: boolean,
	right: boolean,
	dt: number,
	-- On a wall run, finds the relief a lean must stop at.
	surface: ((Vector3, Vector3) -> RaycastResult?)?
): number
	if not ads then
		return 0
	end
	local goal = if left == right then 0 elseif left then -1 else 1
	local nextAmount = goal + (amount - goal) * math.exp(-tuning.response * dt)
	if math.abs(nextAmount - goal) < 1e-4 then
		nextAmount = goal
	end
	if nextAmount == 0 then
		return 0
	end

	-- Clamp after easing, every tick. Walking against cover must shorten
	-- an existing lean immediately, even if neither input has changed.
	local side = math.sign(nextAmount)
	local sweep = Lean.offset(direction, side)
	if sweep.Magnitude == 0 then
		return 0
	end
	local params = RaycastParams.new()
	params.ExcludeInstances = { character }
	local obstruction = workspace:Spherecast(origin, tuning.radius, sweep, params)
	local available = if obstruction then obstruction.Distance else tuning.distance
	-- A spherecast skips geometry already touching its starting volume.
	-- The centerline still catches a thin wall flush against the face.
	local center = workspace:Raycast(origin, sweep, params)
	if center then
		available = math.min(available, center.Distance - tuning.radius)
	end
	local relief = if surface then surface(origin, sweep) else nil
	if relief then
		available = math.min(available, relief.Distance - tuning.radius)
	end
	if available >= tuning.distance then
		return nextAmount
	end
	local limit = math.max(0, available - tuning.margin) / tuning.distance
	return side * math.min(math.abs(nextAmount), limit)
end

return Lean
