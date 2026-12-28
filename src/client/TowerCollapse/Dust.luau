--!strict
-- Dust of the fall: bursts at set times, at the crushed storeys and where each band strikes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)

type Burst = { at: number, emitter: ParticleEmitter, count: number, done: boolean }

local Dust = {}

local function emitter(
	folder: Folder,
	position: Vector3,
	size: Vector3,
	sprite: number,
	speed: number,
	up: number
)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	part.Position = position
	part.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Enabled = false
	e.Lifetime = NumberRange.new(7, 12)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.Drag = 1.3
	e.SpreadAngle = Vector2.new(180, 180)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Acceleration = Vector3.new(0, up, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-12, 12)
	e.LightInfluence = 0.75
	e.Color = ColorSequence.new(Color3.fromRGB(196, 180, 164), Color3.fromRGB(128, 126, 130))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sprite * 0.3),
		NumberSequenceKeypoint.new(0.25, sprite * 0.8),
		NumberSequenceKeypoint.new(1, sprite),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.08, 0.05),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = part
	return e
end

function Dust.new(bands: { any })
	local folder = Instance.new("Folder")
	folder.Name = "TowerDust"
	folder.Parent = workspace
	local bursts: { Burst } = {}
	local all: { ParticleEmitter } = {}
	local function add(e: ParticleEmitter, times: { number }, count: number)
		table.insert(all, e)
		for _, at in times do
			table.insert(bursts, { at = at, emitter = e, count = count, done = false })
		end
	end
	local size = Config.dustSpriteSize
	-- the crushed storeys under both blades, and along the ground at the foot
	for _, x in { 142, 194 } do
		local e =
			emitter(folder, Vector3.new(x, 72, Config.middleZ), Vector3.new(36, 24, 84), size * 0.75, 45, 1)
		add(e, { 4.6, 5.3, 5.9, 6.5, 7.0 }, 26)
	end
	for _, band in bands do
		if band.data.fall.side == "W" then
			local plan = Config.west[band.data.fall.index]
			local e = emitter(
				folder,
				Vector3.new(plan.x, plan.floor + 8, Config.middleZ),
				Vector3.new(band.data.fall.halfY * 1.4, 12, 90),
				size,
				60,
				0.5
			)
			add(e, { band.strike, band.strike + 0.25, band.strike + 0.7 }, 42)
			-- the break itself
			local tear = emitter(
				folder,
				Vector3.new(120, plan.low, Config.middleZ),
				Vector3.new(30, 6, 80),
				size * 0.3,
				22,
				-6
			)
			add(tear, { plan.tear }, 18)
		end
	end
	return {
		step = function(clock: number, rate: number)
			for _, e in all do
				e.TimeScale = math.clamp(rate, 0, 1)
			end
			for _, burst in bursts do
				if not burst.done and clock >= burst.at then
					burst.done = true
					burst.emitter:Emit(burst.count)
				end
			end
		end,
		clear = function()
			for _, e in all do
				e:Clear()
			end
			for _, burst in bursts do
				burst.done = false
			end
		end,
	}
end

return Dust
