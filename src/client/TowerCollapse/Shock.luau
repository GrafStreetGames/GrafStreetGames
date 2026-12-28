--!strict
-- What the fall sounds and feels like: creak, tears, strike booms that arrive late from far off, a long rumble,
-- and a small camera shake that fades with distance. The shake is taken off again before the camera next
-- updates, so it never moves the aim the game reads.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)

type Cue = { at: number, sound: string, where: Vector3, volume: number, shake: number, done: boolean }

local Shock = {}

function Shock.new(bands: { TowerModel.Band }, strikes: { [string]: number })
	local foot = Vector3.new(168, 60, Config.middleZ)
	local cues: { Cue } = {}
	local function cue(at: number, sound: string, where: Vector3, volume: number, shake: number)
		table.insert(
			cues,
			{ at = at, sound = sound, where = where, volume = volume, shake = shake, done = false }
		)
	end
	cue(0, "creak", foot, 2, 0.15)
	cue(1.8, "creak", foot, 2.5, 0.2)
	cue(Config.eastStart, "rumble", foot, 3, 0.5)
	for _, band in bands do
		if band.fall.side == "W" then
			local plan = Config.west[band.fall.index]
			cue(plan.tear, "tear", Vector3.new(126, plan.low, Config.middleZ), 2.5, 0.3)
			local where = Vector3.new(plan.x, plan.floor, Config.middleZ)
			cue(strikes[band.name], "boom", where, 3, 1)
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "TowerSound"
	folder.Parent = workspace
	-- the place may already hear for itself; a second listener would double every sound
	local camera = workspace.CurrentCamera :: Camera
	if not camera:FindFirstChildOfClass("AudioListener") then
		local listener = Instance.new("AudioListener")
		listener.Parent = camera
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = listener
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = listener, output
		wire.Parent = output
	end

	task.spawn(function()
		local ids = {}
		for _, id in Config.sounds :: { [string]: string } do
			if id ~= "" then
				table.insert(ids, id)
			end
		end
		ContentProvider:PreloadAsync(ids)
	end)

	local function play(c: Cue)
		local id = (Config.sounds :: { [string]: string })[c.sound]
		if not id or id == "" then
			return
		end
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Position = c.where
		local player = Instance.new("AudioPlayer")
		player.Asset = id
		player.Volume = c.volume
		player.Parent = part
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [60] = 1, [200] = 0.6, [500] = 0.25, [1200] = 0 })
		emitter.Parent = part
		local link = Instance.new("Wire")
		link.SourceInstance, link.TargetInstance = player, emitter
		link.Parent = emitter
		part.Parent = folder
		player:Play()
	end

	local trauma, clock = 0, 0
	local shaken: CFrame? = nil
	local plain: CFrame? = nil
	RunService:BindToRenderStep("TowerShakeOff", Enum.RenderPriority.First.Value, function()
		local now = workspace.CurrentCamera :: Camera
		if shaken and plain and now.CFrame == shaken then
			now.CFrame = plain
		end
		shaken, plain = nil, nil
	end)
	RunService:BindToRenderStep("TowerShake", Enum.RenderPriority.Last.Value, function(dt: number)
		clock += dt
		trauma = math.max(trauma - dt * 0.55, 0)
		if trauma <= 0 or GuiService.ReducedMotionEnabled then
			return
		end
		local now = workspace.CurrentCamera :: Camera
		local t = clock * 17
		local offset = Vector3.new(math.noise(t, 1.3), math.noise(t, 7.9), 0)
			* (2 * Config.shakeStuds * trauma)
		local turn = math.rad(2 * Config.shakeDegrees * trauma)
		plain = now.CFrame
		now.CFrame = now.CFrame
			* CFrame.new(offset)
			* CFrame.Angles(math.noise(t, 4.1) * turn, math.noise(t, 2.7) * turn, math.noise(t, 9.2) * turn)
		shaken = now.CFrame
	end)

	return {
		step = function(time: number, rate: number)
			if rate <= 0 then
				return
			end
			local at = (workspace.CurrentCamera :: Camera).CFrame.Position
			for _, c in cues do
				local distance = (at - c.where).Magnitude
				if not c.done and time >= c.at + distance / Config.soundSpeed then
					c.done = true
					play(c)
					trauma = math.min(trauma + c.shake * math.max(1 - distance / Config.shakeReach, 0), 1)
				end
			end
		end,
		clear = function()
			trauma = 0
			folder:ClearAllChildren()
			for _, c in cues do
				c.done = false
			end
		end,
	}
end

return Shock
