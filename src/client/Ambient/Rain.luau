--!strict
-- In play the rain follows the camera and stops at the first roof, and the ripples on the floor move.
-- The baked emitters and rings are only for the editor: they are switched off here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Ambient"))
local RainParts = require("./RainParts")

type Cell = { part: Part, drops: ParticleEmitter, key: string, surface: number?, checked: number }
type Ring = RainParts.Ring

local Rain = {}
local ghost = RainParts.ghost

local rainRule, ringRule = Config.rain, Config.ripples
local ringColor = Color3.fromRGB(ringRule.color[1], ringRule.color[2], ringRule.color[3])
local SLANT = CFrame.Angles(0, 0, math.rad(rainRule.slant))
local cells: { Cell } = {}
local rings: { Ring } = {}
local folder: Folder
local params = RaycastParams.new()
local random = Random.new()

local function makeCells(baked: ParticleEmitter)
	for _ = 1, (rainRule.radius * 2 + 1) ^ 2 do
		local part = ghost("Rain", Vector3.new(rainRule.cell, 0.2, rainRule.cell))
		local drops = baked:Clone()
		drops.Rate = rainRule.rate
		drops.Enabled = false
		drops.Parent = part
		part.Parent = folder
		table.insert(cells, { part = part, drops = drops, key = "", checked = 0 })
	end
end

function Rain.start(parent: Instance, air: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Rain"
	folder.Parent = parent
	params.FilterType = Enum.RaycastFilterType.Exclude

	local function hide(item: Instance)
		local group = item:FindFirstAncestorWhichIsA("Folder")
		if item:IsA("ParticleEmitter") and group and group.Name == "Rain" then
			if #cells == 0 then
				makeCells(item)
			end
			item.Enabled = false
		elseif item:IsA("SurfaceGui") and group and group.Name == "Ripples" then
			item.Enabled = false
		end
	end
	air.DescendantAdded:Connect(hide)
	for _, item in air:GetDescendants() do
		hide(item)
	end
	for _ = 1, ringRule.count do
		table.insert(rings, RainParts.ring(folder, ringRule.size[2] * 1.2, ringColor))
	end
end

-- The first surface under the open sky at (x, z).
local function surfaceAt(x: number, z: number): RaycastResult?
	local from = Vector3.new(x, rainRule.skyHeight, z)
	return Workspace:Raycast(from, Vector3.new(0, -rainRule.skyHeight - 120, 0), params)
end

local function stepCells(now: number, eye: Vector3)
	if #cells == 0 then
		return
	end
	local size, side = rainRule.cell, rainRule.radius * 2 + 1
	local cx, cz = math.floor(eye.X / size), math.floor(eye.Z / size)
	local rays = 0
	for dx = -rainRule.radius, rainRule.radius do
		for dz = -rainRule.radius, rainRule.radius do
			-- A cell of the world keeps its emitter while it is in the grid, so drops do not jump.
			local gx, gz = cx + dx, cz + dz
			local cell = cells[(gx % side) * side + gz % side + 1]
			local key = `{gx},{gz}`
			local x, z = (gx + 0.5) * size, (gz + 0.5) * size
			if cell.key ~= key or now - cell.checked > rainRule.refreshSeconds then
				if rays < rainRule.raysPerFrame then
					rays += 1
					local hit = surfaceAt(x, z)
					cell.key, cell.checked = key, now + random:NextNumber(0, 0.5)
					cell.surface = if hit then hit.Position.Y else nil
				elseif cell.key ~= key then
					cell.drops.Enabled = false
					continue
				end
			end
			local top = math.round((eye.Y + rainRule.height) / 4) * 4
			local fall = top - (cell.surface or eye.Y - rainRule.height)
			-- No drops right in front of the lens: they would show as pale bars.
			if fall < rainRule.minFall or (dx == 0 and dz == 0) then
				cell.drops.Enabled = false
				continue
			end
			cell.part.CFrame = CFrame.new(x, top, z) * SLANT
			cell.drops.Lifetime = NumberRange.new(math.min(fall, rainRule.height * 2.5) / rainRule.speed)
			cell.drops.Enabled = true
		end
	end
end

local function stepRings(now: number, eye: Vector3)
	local rays = 0
	for _, ring in rings do
		if RainParts.spread(ring, now, ringRule.alpha) then
			continue
		elseif rays < ringRule.raysPerFrame then
			rays += 1
			-- More of them near the camera, where they can be seen.
			local angle = random:NextNumber(0, 2 * math.pi)
			local away = 3 + ringRule.radius * random:NextNumber() ^ 0.8
			local hit = surfaceAt(eye.X + math.cos(angle) * away, eye.Z + math.sin(angle) * away)
			if
				hit
				and hit.Normal.Y > 0.9
				and hit.Position.Y < eye.Y
				and hit.Position.Y > eye.Y - ringRule.depth
			then
				RainParts.drop(
					ring,
					hit.Position,
					now,
					random:NextNumber(ringRule.seconds[1], ringRule.seconds[2]),
					random:NextNumber(ringRule.size[1], ringRule.size[2])
				)
			end
			ring.stroke.Transparency = 1
		else
			ring.stroke.Transparency = 1
		end
	end
end

function Rain.step(now: number, eye: Vector3)
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	stepCells(now, eye)
	stepRings(now, eye)
end

return Rain
