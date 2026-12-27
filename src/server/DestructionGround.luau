--!strict
-- Server only. Where the ground is under rubble: terrain and static parts that belong to no structure. Rubble,
-- guards, structures and players are never ground.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local DestructionGuards = require(script.Parent.DestructionGuards)

local DestructionGround = {}

local function notGround(): { Instance }
	local list: { Instance } = {}
	local rubble = workspace:FindFirstChild("DestructionRubble")
	if rubble then
		table.insert(list, rubble)
	end
	local guards = DestructionGuards.folder()
	if guards then
		table.insert(list, guards)
	end
	for _, model in CollectionService:GetTagged("MapStructure") do
		table.insert(list, model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

local function inside(part: BasePart, point: Vector3): boolean
	local p, half = part.CFrame:PointToObjectSpace(point), part.Size / 2
	return math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z
end

-- The height of the ground over `point` if the point is buried in it, looking up to `reach` studs.
function DestructionGround.over(point: Vector3, reach: number): number?
	local skip = notGround()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _ = 1, 6 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(point + Vector3.yAxis * reach, -Vector3.yAxis * reach, params)
		if not hit then
			return nil
		end
		-- A deck or bridge above is not ground: only what the point is really under.
		if hit.Instance:IsA("Terrain") or inside(hit.Instance, point) then
			return hit.Position.Y
		end
		table.insert(skip, hit.Instance)
	end
	return nil
end

return DestructionGround
