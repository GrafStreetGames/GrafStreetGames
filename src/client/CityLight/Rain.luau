--!strict
-- Rain on the under layer, only where the sky is open above it, and rings where it lands. It fades with the camera's
-- climb into the day, which stays dry.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RainParts = require("../Ambient/RainParts")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))

local rule, ringRule = Config.rain, Config.ripples
local STREAK = "rbxasset://textures/particles/sparkles_main.dds"
local SLANT = CFrame.Angles(0, 0, math.rad(rule.slant))
local RING_COLOR = Color3.fromRGB(128, 150, 196)

-- A cell of the world: whether the sky is open above its middle, and how high its floor is.
type Cell = { open: boolean, floor: number, checked: number }
type Spot = { x: number, z: number, key: string, away: number }
type Emitter = { part: Part, drops: ParticleEmitter, cell: string? }
type Splash = { ring: RainParts.Ring, splash: ParticleEmitter }

local Rain = {}
local known: { [string]: Cell } = {}
local emitters: { Emitter } = {}
local rings: { Splash } = {}
local folder: Folder
local params = RaycastParams.new()
local random = Random.new()
local nextSearch = 1

local function newDrops(parent: Instance): ParticleEmitter
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = STREAK
	drops.Enabled = false
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Speed = NumberRange.new(rule.speed)
	drops.SpreadAngle = Vector2.zero
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Size = NumberSequence.new(rule.size)
	drops.Squash = NumberSequence.new(-2.9)
	drops.Color = ColorSequence.new(rule.color)
	drops.LightEmission = 0.3
	drops.Transparency = NumberSequence.new(rule.clear)
	drops.Parent = parent
	return drops
end

function Rain.start(parent: Instance)
	folder = parent :: Folder
	-- Glass without collision lets rain "through", which is what the eye expects under it: so collidable parts only,
	-- and the glass roof collides.
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	for _ = 1, rule.cells do
		local part = RainParts.ghost("Rain", Vector3.new(rule.grid, 0.2, rule.grid))
		local drops = newDrops(part)
		part.Parent = folder
		table.insert(emitters, { part = part, drops = drops })
	end
	for _ = 1, ringRule.count do
		local ring = RainParts.ring(folder, 1.4, RING_COLOR)
		local splash = Instance.new("ParticleEmitter")
		splash.Enabled = false
		splash.EmissionDirection = Enum.NormalId.Top
		splash.Speed = NumberRange.new(3, 5)
		splash.SpreadAngle = Vector2.new(50, 50)
		splash.Acceleration = Vector3.new(0, -40, 0)
		splash.Lifetime = NumberRange.new(0.15, 0.25)
		splash.Size = NumberSequence.new(0.08)
		splash.Color = ColorSequence.new(rule.color)
		splash.Transparency = NumberSequence.new(0.3)
		splash.LightEmission = 0.3
		splash.Parent = ring.part
		table.insert(rings, { ring = ring, splash = splash })
	end
end

local function keyOf(x: number, z: number): string
	return `{math.floor(x / rule.grid)},{math.floor(z / rule.grid)}`
end

local function down(x: number, z: number): RaycastResult?
	return Workspace:Raycast(Vector3.new(x, rule.from, z), Vector3.new(0, rule.floor - rule.from, 0), params)
end

-- Looks at the cells around the camera, a few each frame, and returns the open ones, nearest first.
local function survey(now: number, eye: Vector3): { Spot }
	local grid = rule.grid
	local reach = math.floor(rule.radius / grid)
	local cx, cz = math.floor(eye.X / grid), math.floor(eye.Z / grid)
	local side = reach * 2 + 1
	local all = side * side
	local rays = 0
	-- Round the square from where the last frame stopped, so that every cell gets its turn.
	for step = 0, all - 1 do
		if rays >= rule.rays then
			break
		end
		local index = (nextSearch + step - 1) % all
		local gx, gz = cx + index // side - reach, cz + index % side - reach
		local key = `{gx},{gz}`
		local cell = known[key]
		if not cell or now - cell.checked > rule.recheck then
			rays += 1
			local hit = down((gx + 0.5) * grid, (gz + 0.5) * grid)
			known[key] = {
				open = not hit or hit.Position.Y < rule.open,
				floor = if hit then hit.Position.Y else rule.floor,
				checked = now,
			}
			if rays >= rule.rays then
				nextSearch = (index + 1) % all + 1
			end
		end
	end
	local open: { Spot } = {}
	for dx = -reach, reach do
		for dz = -reach, reach do
			local gx, gz = cx + dx, cz + dz
			local key = `{gx},{gz}`
			local cell = known[key]
			if cell and cell.open then
				local x, z = (gx + 0.5) * grid, (gz + 0.5) * grid
				local away = Vector2.new(x - eye.X, z - eye.Z).Magnitude
				if away < rule.radius then
					table.insert(open, { x = x, z = z, key = key, away = away })
				end
			end
		end
	end
	table.sort(open, function(a: Spot, b: Spot)
		return a.away < b.away
	end)
	return open
end

-- `w` is the blend towards day; `tier` the graphics tier; `calm` the player's reduced motion setting.
function Rain.step(now: number, eye: Vector3, w: number, tier: number, calm: boolean)
	local share = 1 - w
	local most = if tier == 1 then rule.fewCells else rule.cells
	local open = if share > 0.01 then survey(now, eye) else {}

	-- A cell keeps its emitter while it is wanted, so drops do not jump.
	local wanted: { [string]: Spot } = {}
	for index = 1, math.min(most, #open) do
		wanted[open[index].key] = open[index]
	end
	local held: { [string]: true } = {}
	for _, emitter in emitters do
		if emitter.cell and wanted[emitter.cell] then
			held[emitter.cell] = true
		else
			emitter.cell = nil
			emitter.drops.Enabled = false
		end
	end
	local free = 1
	for key, at in wanted do
		if not held[key] then
			while emitters[free].cell do
				free += 1
			end
			local emitter = emitters[free]
			emitter.cell = key
			emitter.part.CFrame = CFrame.new(at.x, rule.emit, at.z) * SLANT
		end
	end
	for _, emitter in emitters do
		local cell = if emitter.cell then known[emitter.cell] else nil
		if cell then
			emitter.drops.Lifetime = NumberRange.new(math.max(1, rule.emit - cell.floor) / rule.speed)
			emitter.drops.Rate = rule.rate * share * (if calm then 0.5 else 1)
			emitter.drops.Enabled = true
		end
	end

	local count = if tier == 1 or w >= 0.5 then 0 elseif calm then ringRule.calm else ringRule.count
	local rays = 0
	for index, each in rings do
		local ring = each.ring
		if RainParts.spread(ring, now, 0.35) then
			continue
		end
		ring.stroke.Transparency = 1
		if index > count or rays >= ringRule.rays then
			continue
		end
		rays += 1
		-- More of them near the camera, where they can be seen.
		local angle = random:NextNumber(0, 2 * math.pi)
		local away = 3 + ringRule.radius * random:NextNumber() ^ 0.8
		local x, z = eye.X + math.cos(angle) * away, eye.Z + math.sin(angle) * away
		local cell = known[keyOf(x, z)]
		-- From just above the eye: under a roof only standing water gets rings, from its drips.
		local hit = Workspace:Raycast(Vector3.new(x, eye.Y + 4, z), Vector3.new(0, -40, 0), params)
		if hit and hit.Normal.Y > 0.9 and ((cell and cell.open) or hit.Material == Enum.Material.Water) then
			RainParts.drop(ring, hit.Position, now, random:NextNumber(0.45, 1), random:NextNumber(0.35, 1.1))
			if not calm then
				each.splash:Emit(ringRule.splash)
			end
		end
	end
end

return Rain
