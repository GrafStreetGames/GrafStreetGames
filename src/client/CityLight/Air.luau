--!strict
-- The air: drips off the rims of the great opening, slow haze below, dust in the sun above (Config/CityLight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityLight"))
local RainParts = require("../Ambient/RainParts")

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local drip, haze, dust = Config.drips, Config.haze, Config.dust

type Puff = { part: Part, puffs: ParticleEmitter }
type Drip = { part: Part, water: ParticleEmitter }

local Air = {}
local rim: { Vector3 } = {}
local drips: { Drip } = {}
local puffs: { Puff } = {}
local speck: ParticleEmitter
local box: Part
local random = Random.new()
local waited = math.huge

local function fade(clear: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, clear),
		NumberSequenceKeypoint.new(0.7, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function carrier(folder: Instance, name: string, size: Vector3): Part
	local part = RainParts.ghost(name, size)
	part.Parent = folder
	return part
end

function Air.start(folder: Instance)
	for _, radius in drip.radii do
		for degrees = 0, 360 - drip.step, drip.step do
			local off = degrees % 90
			if math.min(off, 90 - off) >= drip.bridge then
				local a = math.rad(degrees)
				table.insert(rim, Vector3.new(radius * math.cos(a), drip.y, radius * math.sin(a)))
			end
		end
	end
	for _ = 1, drip.count do
		local part = carrier(folder, "Drip", Vector3.new(0.4, 0.2, 0.4))
		local water = Instance.new("ParticleEmitter")
		water.Color = ColorSequence.new(Color3.fromRGB(150, 190, 220))
		water.LightEmission = 0.2
		water.LightInfluence = 0.8
		water.Size = NumberSequence.new(0.18)
		water.Transparency = NumberSequence.new(0.35)
		water.Lifetime = NumberRange.new(1.05)
		water.Rate = 2.5
		water.Speed = NumberRange.new(0.2, 0.4)
		water.EmissionDirection = Enum.NormalId.Bottom
		water.Acceleration = Vector3.new(0, -44, 0)
		water.Parent = part
		table.insert(drips, { part = part, water = water })
	end
	for _ = 1, haze.puffs do
		local part = carrier(folder, "Haze", Vector3.one)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = SMOKE
		emitter.Enabled = false
		emitter.Rate = 2 / haze.seconds
		emitter.Lifetime = NumberRange.new(haze.seconds - 1, haze.seconds + 1)
		emitter.Speed = NumberRange.new(0.3, 1)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-4, 4)
		emitter.Size = NumberSequence.new(haze.size[1], haze.size[2])
		emitter.Color = ColorSequence.new(Color3.fromRGB(120, 132, 170))
		emitter.LightEmission = 0.2
		emitter.Transparency = fade(haze.clear)
		emitter.Parent = part
		table.insert(puffs, { part = part, puffs = emitter })
	end
	box = carrier(folder, "Dust", dust.box)
	speck = Instance.new("ParticleEmitter")
	speck.Enabled = false
	speck.Shape = Enum.ParticleEmitterShape.Box
	speck.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	speck.Lifetime = NumberRange.new(4, 6)
	speck.Speed = NumberRange.new(0.2, 0.6)
	speck.SpreadAngle = Vector2.new(180, 180)
	speck.Size = NumberSequence.new(dust.size)
	speck.Color = ColorSequence.new(dust.color)
	speck.Transparency = fade(0.25)
	speck.LightInfluence = 1 -- so it only shows in the sun
	speck.Parent = box
end

function Air.step(step: number, camera: Camera, w: number, tier: number, calm: boolean)
	local eye = camera.CFrame.Position
	box.CFrame = CFrame.new(eye)
	speck.Rate = dust.rate * w
	speck.Enabled = tier > 1 and not calm and w > 0.01

	waited += step
	if waited < 0.5 then
		return
	end
	waited = 0
	table.sort(rim, function(a: Vector3, b: Vector3)
		return (a - eye).Magnitude < (b - eye).Magnitude
	end)
	for index, each in drips do
		each.part.Position = rim[index]
	end
	for _, each in puffs do
		local away = (each.part.Position - eye).Magnitude
		if away < haze.near or away > haze.far then
			each.puffs:Clear()
			local angle = random:NextNumber(0, 2 * math.pi)
			local out = random:NextNumber(haze.near + haze.size[2] / 2, haze.far)
			each.part.Position = eye
				+ Vector3.new(math.cos(angle) * out, random:NextNumber(-3, 6), math.sin(angle) * out)
		end
		each.puffs.Enabled = not calm and w < 0.5
	end
end

return Air
