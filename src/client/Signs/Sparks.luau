--!strict
-- Sparks and a short flash where a sign was hit. A few emitters are made once and used in turn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Signs"))

type Burst = { at: Attachment, sparks: ParticleEmitter, light: PointLight, started: number }

local rule = Config.sparks
local TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local pool: { Burst } = {}
local nextBurst = 0

local Sparks = {}

local function make(): Burst
	local colour = Color3.fromRGB(rule.colour[1], rule.colour[2], rule.colour[3])
	local at = Instance.new("Attachment")
	at.Name = "SignSparks"
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Texture = TEXTURE
	sparks.Color = ColorSequence.new(colour)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Lifetime = NumberRange.new(rule.life[1], rule.life[2])
	sparks.Speed = NumberRange.new(rule.speed[1], rule.speed[2])
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -rule.drop, 0)
	sparks.Drag = 1.5
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Size = NumberSequence.new(rule.size, 0)
	sparks.Squash = NumberSequence.new(rule.squash)
	sparks.Brightness = rule.brightness
	sparks.Parent = at
	local light = Instance.new("PointLight")
	light.Enabled = false
	light.Color = colour
	light.Range = rule.flashRange
	light.Brightness = rule.flashBrightness
	light.Parent = at
	at.Parent = Workspace.Terrain
	return { at = at, sparks = sparks, light = light, started = 0 }
end

function Sparks.start()
	for _ = 1, Config.death.shows do
		table.insert(pool, make())
	end
end

function Sparks.burst(position: Vector3, clock: number)
	nextBurst = nextBurst % #pool + 1
	local burst = pool[nextBurst]
	burst.at.WorldPosition = position
	burst.started = clock
	burst.light.Enabled = true
	burst.sparks:Emit(rule.count)
end

function Sparks.step(clock: number)
	for _, burst in pool do
		if burst.light.Enabled and clock - burst.started >= rule.flashSeconds then
			burst.light.Enabled = false
		end
	end
end

return Sparks
