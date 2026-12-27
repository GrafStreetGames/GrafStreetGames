--!strict
-- Rain on the under layer, only where the sky is open above it, and rings where it lands. It fades with the camera's
-- climb into the day, which stays dry.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RainParts = require("../Ambient/RainParts")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))

local rule, ringRule = Config.rain, Config.ripples
local STREAK = "rbxasset://textures/particles/sparkles_main.dds"
local SLANT = CFrame.Angles(0, 0, math.rad(rule.slant))
local RING_COLOR = Color3.fromRGB(128, 150, 196)

-- A cell of the world: which of its nine parts have open sky above them, and how high its floor is.
type Cell = { mask: { [number]: boolean }, whole: boolean, any: boolean, floor: number, checked: number }
-- A place rain can fall: a whole cell, or one part of a cell that a roof covers in places.
type Spot = { x: number, z: number, key: string, cell: string, size: number, away: number }
type Emitter = { part: Part, drops: ParticleEmitter, spot: Spot? }
type Splash = { ring: RainParts.Ring, splash: ParticleEmitter }

local Rain = {}
local known: { [string]: Cell } = {}
local emitters: { Emitter } = {}
local rings: { Splash } = {}
local folder: Folder
local params = RaycastParams.new()
local random = Random.new()
local offsets: { { number } } = {}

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
	local reach = math.floor(rule.radius / rule.grid)
	for x = -reach, reach do
		for z = -reach, reach do
			table.insert(offsets, { x, z })
		end
	end
	table.sort(offsets, function(a: { number }, b: { number })
		return a[1] ^ 2 + a[2] ^ 2 < b[1] ^ 2 + b[2] ^ 2
	end)
	for _ = 1, rule.emitters do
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

-- What a drop meets on its slanted way through the point `x, z` at the emitters' height.
local function fall(x: number, z: number): RaycastResult?
	local lean = math.tan(math.rad(rule.slant))
	local drop = rule.from - rule.floor
	local from = Vector3.new(x - lean * (rule.from - rule.emit), rule.from, z)
	return Workspace:Raycast(from, Vector3.new(lean * drop, -drop, 0), params)
end

local function look(gx: number, gz: number, now: number): Cell
	local grid = rule.grid
	local floor = rule.from
	local mask = CityLightMath.rainMask(function(u: number, v: number): boolean
		local hit = fall((gx + u) * grid, (gz + v) * grid)
		local height = if hit then hit.Position.Y else rule.floor
		if height >= rule.open then
			return false
		end
		floor = math.min(floor, height)
		return true
	end, rule.inset)
	local count = 0
	for index = 0, 8 do
		count += if mask[index] then 1 else 0
	end
	return { mask = mask, whole = count == 9, any = count > 0, floor = floor, checked = now }
end

-- Looks at the cells around the camera, nearest first and a few each frame, and returns the places with open sky.
local function survey(now: number, eye: Vector3): { Spot }
	local grid = rule.grid
	local cx, cz = math.floor(eye.X / grid), math.floor(eye.Z / grid)
	local looks = 0
	local open: { Spot } = {}
	for _, offset in offsets do
		local gx, gz = cx + offset[1], cz + offset[2]
		local key = `{gx},{gz}`
		local cell = known[key]
		if looks < rule.looks and (not cell or now - cell.checked > rule.recheck) then
			looks += 1
			cell = look(gx, gz, now)
			known[key] = cell
		end
		if not cell or not cell.any then
			continue
		end
		local function add(x: number, z: number, size: number, name: string)
			local away = Vector2.new(x - eye.X, z - eye.Z).Magnitude
			if away < rule.radius then
				table.insert(open, { x = x, z = z, key = name, cell = key, size = size, away = away })
			end
		end
		if cell.whole then
			add((gx + 0.5) * grid, (gz + 0.5) * grid, grid, key)
		else
			for index = 0, 8 do
				if cell.mask[index] then
					local x = (gx + (index % 3 + 0.5) / 3) * grid
					local z = (gz + (index // 3 + 0.5) / 3) * grid
					add(x, z, grid / 3, `{key}:{index}`)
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

	-- A place keeps its emitter while it is wanted, so drops do not jump. `most` counts whole cells.
	local wanted: { [string]: Spot } = {}
	local area, used = most * rule.grid ^ 2, 0
	for _, spot in open do
		if used >= #emitters or area <= 0 then
			break
		end
		wanted[spot.key] = spot
		used += 1
		area -= spot.size ^ 2
	end
	local held: { [string]: true } = {}
	for _, emitter in emitters do
		if emitter.spot and wanted[emitter.spot.key] then
			held[emitter.spot.key] = true
		else
			emitter.spot = nil
			emitter.drops.Enabled = false
		end
	end
	local free = 1
	for key, spot in wanted do
		if not held[key] then
			while emitters[free].spot do
				free += 1
			end
			local emitter = emitters[free]
			emitter.spot = spot
			emitter.part.Size = Vector3.new(spot.size, 0.2, spot.size)
			emitter.part.CFrame = CFrame.new(spot.x, rule.emit, spot.z) * SLANT
		end
	end
	for _, emitter in emitters do
		local spot = emitter.spot
		local cell = if spot then known[spot.cell] else nil
		if spot and cell then
			emitter.drops.Lifetime = NumberRange.new(math.max(1, rule.emit - cell.floor) / rule.speed)
			emitter.drops.Rate = rule.rate * (spot.size / rule.grid) ^ 2 * share * (if calm then 0.5 else 1)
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
		if
			hit
			and hit.Normal.Y > 0.9
			and ((cell and cell.any and hit.Position.Y < rule.open) or hit.Material == Enum.Material.Water)
		then
			RainParts.drop(ring, hit.Position, now, random:NextNumber(0.45, 1), random:NextNumber(0.35, 1.1))
			if not calm then
				each.splash:Emit(ringRule.splash)
			end
		end
	end
end

return Rain
