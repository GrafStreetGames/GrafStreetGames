--!strict
-- Which parts of the city take a portal: every gate panel, and nothing else.
-- In a playtest of the city place (lune run place), paste this whole file into the server's command bar.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Placement = require(ReplicatedStorage.Simulation.Portals.Placement)

local ORDINARY_WALLS = 20
local BACK = 4 -- how far in front of a face to aim from; gate panels have at least 6 free

local city = workspace:FindFirstChild("City") :: Model
local failed = 0
local function check(name: string, ok: boolean, detail: string)
	failed += if ok then 0 else 1
	if not ok then
		print(`FAIL  {name}: {detail}`)
	end
end

local function find(from: Vector3, at: Vector3): (CFrame?, any, number?)
	return Placement.find(from, (at - from).Unit, {}, {}, Config.RequireMarkedWalls)
end

-- Every gate panel, at the centre and near all four corners.
local panels, spots = 0, 0
for _, panel in CollectionService:GetTagged("PortalSurface") do
	if not panel:IsA("BasePart") or panel:GetAttribute("Moving") ~= false then
		continue
	end
	panels += 1
	local front = panel:GetAttribute("Front") :: Vector3
	local across = front:Cross(Vector3.yAxis)
	local halfWide = math.abs(across:Dot(panel.Size)) / 2 - 0.3
	local halfHigh = panel.Size.Y / 2 - 0.3
	local face = panel.Position + front * (math.abs(front:Dot(panel.Size)) / 2)
	for _, offset in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local at = face + across * (offset[1] * halfWide) + Vector3.yAxis * (offset[2] * halfHigh)
		local cframe, _, why = find(at + front * BACK, at)
		spots += 1
		check(`gate panel at {panel.Position}, spot {offset[1]} {offset[2]}`, cframe ~= nil, `refused, {why}`)
	end
end
check("panel count", panels == 56, `{panels} panels`)

-- A face of `part`, aimed at from just in front. Counts only if the ray really meets that part first.
local function refuses(part: BasePart, height: number?): boolean?
	for _, normal in
		{ part.CFrame.LookVector, -part.CFrame.LookVector, part.CFrame.RightVector, -part.CFrame.RightVector }
	do
		local thick = math.abs((part.CFrame:VectorToObjectSpace(normal)):Dot(part.Size))
		local at = part.Position + normal * (thick / 2)
		at = Vector3.new(at.X, height or at.Y, at.Z)
		local from = at + normal * BACK
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		params.IgnoreWater = true
		local hit = workspace:Raycast(from, (at - from) * 1.5, params)
		if hit and hit.Instance == part then
			local cframe, _, why = find(from, at)
			return cframe == nil and why == Placement.Reason.NotAGate
		end
	end
	return nil
end

local function sweep(name: string, parts: { Instance }, limit: number, atLeast: number)
	local tried = 0
	for _, part in parts do
		if tried >= limit then
			break
		end
		if not part:IsA("BasePart") or part:HasTag(Config.WallTag) or not part.CanCollide then
			continue
		end
		local result = refuses(part)
		if result ~= nil then
			tried += 1
			check(
				`{name} {part.Name} at {part.Position}`,
				result,
				"took a portal, or refused for another reason"
			)
		end
	end
	check(name, tried >= atLeast, `only {tried} faces could be tried`)
	print(`{name}: {tried} tried`)
end

local bases, frames, ordinary = {}, {}, {}
for _, part in city:GetDescendants() do
	if not part:IsA("BasePart") or part.Size.Y < 8 or math.abs(part.CFrame.UpVector.Y) < 0.99 then
		continue
	end
	local at = part.Position
	if math.abs(at.X) <= 70 and math.abs(at.Z) >= 372 and math.abs(at.Z) <= 480 then
		table.insert(bases, part) -- both faces of a base wall: inside and out
	elseif part.Name:find("frame") and math.min(part.Size.X, part.Size.Z) >= 3 then
		table.insert(frames, part)
	else
		table.insert(ordinary, part)
	end
end
sweep("base wall", bases, 40, 8)
sweep("gate frame", frames, 24, 4)
sweep("ordinary wall", ordinary, ORDINARY_WALLS, ORDINARY_WALLS)

local bounds = workspace:FindFirstChild("MapBounds", true)
assert(bounds, "no map walls: run this in a playtest")
local walls = 0
for _, wall in bounds:GetChildren() do
	if wall:IsA("BasePart") then
		-- Aim from inside the map, at a height where no building is in the way.
		local out = Vector3.new(wall.Position.X, 0, wall.Position.Z)
		local thin = math.min(wall.Size.X, wall.Size.Z)
		local normal = -(
			if wall.Size.X < wall.Size.Z
				then Vector3.xAxis * math.sign(out.X)
				else Vector3.zAxis * math.sign(out.Z)
		)
		local at = Vector3.new(wall.Position.X, wall.Position.Y + wall.Size.Y / 2 - 6, wall.Position.Z)
			+ normal * thin / 2
		local cframe, _, why = find(at + normal * BACK, at)
		walls += 1
		check(
			`map wall at {wall.Position}`,
			cframe == nil and why == Placement.Reason.NotAGate,
			`{cframe}, {why}`
		)
	end
end
check("map walls", walls == 4, `{walls} walls`)

local undersides = 0
for _, panel in CollectionService:GetTagged("PortalSurface") do
	if panel:IsA("BasePart") and panel:GetAttribute("Moving") == true then
		local at = panel.Position - Vector3.yAxis * (panel.Size.Y / 2)
		local cframe = find(at - Vector3.yAxis * BACK, at)
		undersides += 1
		check(`shuttle underside at {panel.Position}`, cframe == nil, `{cframe}`)
	end
end
check("shuttle undersides", undersides == 4, `{undersides}`)

print(
	`Gate checks: {panels} panels at {spots} spots, {walls} map walls, {undersides} undersides, {failed} failed`
)
