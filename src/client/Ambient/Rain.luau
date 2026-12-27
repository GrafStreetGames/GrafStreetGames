--!strict
-- In play the rain follows the camera and stops at the first roof, and the ripples on the floor move.
-- The baked emitters and rings are only for the editor: they are switched off here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Ambient"))

type Cell = { part: Part, drops: ParticleEmitter, key: string, surface: number?, checked: number }
type Ring = { part: Part, frame: Frame, stroke: UIStroke, born: number, life: number, size: number }

local RING_CANVAS = 96
local RING_LIFT = 0.12

local Rain = {}

local rainRule, ringRule = Config.rain, Config.ripples
local SLANT = CFrame.Angles(0, 0, math.rad(rainRule.slant))
local cells: { Cell } = {}
local rings: { Ring } = {}
local folder: Folder
local params = RaycastParams.new()
local random = Random.new()

local function ghost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	return part
end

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

local function makeRing(): Ring
	local wide = ringRule.size[2] * 1.2
	local part = ghost("Ripple", Vector3.new(wide, 0.05, wide))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(RING_CANVAS, RING_CANVAS)
	gui.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0, 0)
	frame.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(ringRule.color[1], ringRule.color[2], ringRule.color[3])
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = frame
	frame.Parent = gui
	gui.Parent = part
	part.Parent = folder
	return { part = part, frame = frame, stroke = stroke, born = 0, life = 0, size = 1 }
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
		table.insert(rings, makeRing())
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
		local age = (now - ring.born) / math.max(ring.life, 0.01)
		if age < 1 then
			local size = ring.size * math.sqrt(age) / ring.part.Size.X
			ring.frame.Size = UDim2.fromScale(size, size)
			ring.stroke.Transparency = ringRule.alpha + (1 - ringRule.alpha) * age * age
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
				ring.part.CFrame = CFrame.new(hit.Position + Vector3.new(0, RING_LIFT, 0))
				ring.born = now
				ring.life = random:NextNumber(ringRule.seconds[1], ringRule.seconds[2])
				ring.size = random:NextNumber(ringRule.size[1], ringRule.size[2])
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
