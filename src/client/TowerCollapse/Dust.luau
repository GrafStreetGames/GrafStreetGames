--!strict
-- Dust of the fall: bursts at set times, at the crushed storeys and where each band strikes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)

type Burst = { at: number, emitter: ParticleEmitter, count: number, done: boolean }

local Dust = {}

local function emitter(
	folder: Folder,
	position: CFrame,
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
	part.CFrame = position
	part.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Enabled = false
	e.Lifetime = NumberRange.new(4, 7)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.Drag = 1.3
	-- mostly sideways: dust rolls along the ground
	e.SpreadAngle = Vector2.new(180, 25)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Acceleration = Vector3.new(0, up, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-12, 12)
	-- grey whatever the sun is: low light influence
	e.LightInfluence = 0.3
	e.Color = ColorSequence.new(Color3.fromRGB(168, 170, 176), Color3.fromRGB(112, 116, 128))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sprite * 0.3),
		NumberSequenceKeypoint.new(0.25, sprite * 0.8),
		NumberSequenceKeypoint.new(1, sprite),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.08, 0.1),
		NumberSequenceKeypoint.new(0.6, 0.6),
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
	local frame: CFrame = bands[1].data.frame
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end
	-- the crushed storeys under both blades, and along the ground at the foot
	for _, x in { 142, 194 } do
		local e = emitter(folder, at(x, 70, Config.middleZ), Vector3.new(36, 24, 84), size * 0.8, 45, -1)
		-- already thick when the storeys and the stump are swapped
		add(e, { 4.3, 4.8, 5.4, 6.2, 7.0 }, 24)
	end
	-- the blow: one wave along the ground at the first strike, fast, then gone
	for _, x in { -50, -14, 22, 58, 94 } do
		local e =
			emitter(folder, at(x, Config.ground + 5, Config.middleZ), Vector3.new(36, 6, 60), 24, 110, 1)
		e.Lifetime = NumberRange.new(1.8, 3)
		e.Speed = NumberRange.new(60, 110)
		e.Drag = 2.4
		e.SpreadAngle = Vector2.new(180, 10)
		e.Color = ColorSequence.new(Color3.fromRGB(196, 196, 200), Color3.fromRGB(140, 142, 152))
		add(e, { Config.west[1].strike }, 34)
	end
	-- what hangs at the foot afterwards: low, slow, rolling along the street for some seconds
	for _, x in { -50, -14, 22, 58, 94, 130 } do
		local e = emitter(folder, at(x, Config.ground + 3, Config.middleZ), Vector3.new(36, 4, 80), 22, 20, 0)
		e.Lifetime = NumberRange.new(9, 12)
		e.Speed = NumberRange.new(5, 22)
		e.Drag = 0.6
		e.SpreadAngle = Vector2.new(180, 6)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(0.1, 0.3),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		add(e, {
			Config.west[1].strike + 0.3,
			Config.west[2].strike + 0.5,
			Config.west[#Config.west].strike + 0.8,
		}, 11)
	end
	for _, band in bands do
		if band.data.fall.side == "W" then
			local plan = Config.west[band.data.fall.index]
			local e = emitter(
				folder,
				at(plan.x, plan.floor + 3, Config.middleZ),
				Vector3.new(band.data.fall.halfY * 1.4, 4, 90),
				size,
				70,
				-1
			)
			add(e, { band.strike, band.strike + 0.6 }, 30)
			-- the break itself
			local tear =
				emitter(folder, at(120, plan.low, Config.middleZ), Vector3.new(30, 6, 80), size * 0.3, 22, -6)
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
