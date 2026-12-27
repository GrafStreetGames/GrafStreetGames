--!strict
-- The layers of the air (Config/SkyTraffic): craft on two lanes high over the streets, an airship far out, steam off
-- roof vents and small lights deep in the rifts. Cosmetic and client only. Places come from the server's clock, so
-- everybody sees the same. Reduced motion and low quality show 6 of the 10 craft, without streaks or blinking.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("SkyTraffic"))
local Path = require("../Ambient/Path")
local SkyCraft = require("./SkyCraft")

local Settings = UserSettings():GetService("UserGameSettings")

type Flier = {
	craft: SkyCraft.Craft,
	path: Path.Path,
	y: number,
	at: number,
	speed: number,
	extra: boolean, -- left out when calm
}
type Glider = { craft: SkyCraft.Craft, light: { number }, turn: number }

local Sky = {}

local fliers: { Flier } = {}
local gliders: { Glider } = {}
local airship: SkyCraft.Craft
local steam: { ParticleEmitter } = {}
local folder: Folder
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local calmNow: boolean? = nil
local waited = math.huge
local lit = true
local started = false
local frame = 0
local FAR = 220 -- rift lights farther from the camera than this move every fourth frame

local function place(craft: SkyCraft.Craft, whole: CFrame)
	for i, part in craft.parts do
		table.insert(partList, part)
		table.insert(cframeList, whole * craft.offsets[i])
	end
end

local function vent(at: Vector3)
	local model = Instance.new("Model")
	model.Name = "vent"
	local function block(size: Vector3, offset: Vector3, colour: Color3): Part
		local part = Instance.new("Part")
		part.Anchored, part.Locked = true, true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = colour
		part.Size = size
		part.Position = at + offset
		part.Parent = model
		return part
	end
	block(Vector3.new(3.6, 1.2, 3.6), Vector3.new(0, 0.6, 0), Color3.fromRGB(96, 98, 106))
	local mouth = block(Vector3.new(2.4, 0.5, 2.4), Vector3.new(0, 1.45, 0), Color3.fromRGB(46, 48, 56))
	local puffs = Instance.new("ParticleEmitter")
	puffs.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puffs.EmissionDirection = Enum.NormalId.Top
	puffs.Lifetime = NumberRange.new(Config.steam.seconds - 1, Config.steam.seconds + 1)
	puffs.Speed = NumberRange.new(2.5, 3.5)
	puffs.SpreadAngle = Vector2.new(8, 8)
	puffs.Drag = 0.25
	puffs.Acceleration = Vector3.new(0, 0.5, 0)
	puffs.WindAffectsDrag = true
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-12, 12)
	puffs.Size = NumberSequence.new(2, 8)
	puffs.Color = ColorSequence.new(Color3.fromRGB(226, 222, 218))
	puffs.LightInfluence = 0.85
	puffs.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.5, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	puffs.Parent = mouth
	model.Parent = folder
	table.insert(steam, puffs)
end

local function build()
	folder = Instance.new("Folder")
	folder.Name = "CitySky"
	local number = 0
	for index, lane in Config.lanes do
		local path = Path.new(lane.points, lane.corner)
		for i = 0, lane.craft - 1 do
			number += 1
			-- The craft half a lane ahead is the same model, so that the two halves are alike.
			local kind = index * 4 + i % (lane.craft // 2)
			table.insert(fliers, {
				craft = SkyCraft.flier(kind, Config.scale, Config.trail),
				path = path,
				y = lane.y,
				at = path.length * i / lane.craft,
				speed = lane.speed,
				extra = i % (lane.craft // 2) % 2 == 1,
			})
		end
	end
	airship = SkyCraft.airship(Config.airship.scale)
	airship.model.Parent = folder
	for side = 0, 1 do
		for i, light in Config.rift.lights do
			local craft = SkyCraft.glider(i)
			craft.model.Parent = folder
			table.insert(gliders, { craft = craft, light = light, turn = side * 180 })
		end
	end
	for _, spot in Config.vents do
		vent(Vector3.new(spot[1], spot[2], spot[3]))
	end
	folder.Parent = Workspace
end

local function settle(calm: boolean)
	if calm == calmNow then
		return
	end
	calmNow = calm
	for _, flier in fliers do
		flier.craft.model.Parent = if calm and flier.extra then nil else folder
		for _, trail in flier.craft.trails do
			trail.Enabled = not calm
		end
	end
	for _, puffs in steam do
		puffs.Rate = if calm then Config.steam.lowRate else Config.steam.rate
	end
end

function Sky.start()
	-- Only where the game's city is: the example scene has its own traffic.
	task.spawn(function()
		Workspace:WaitForChild("City", math.huge)
		build()
		started = true
	end)
end

function Sky.step(step: number)
	if not started then
		return
	end
	waited += step
	if waited >= 0.5 then
		waited = 0
		local low = CityLightMath.tier(Settings.SavedQualityLevel.Value) == 1
		settle(low or GuiService.ReducedMotionEnabled)
	end
	local now = Workspace:GetServerTimeNow() % 86400
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	frame += 1
	table.clear(partList)
	table.clear(cframeList)

	for number, flier in fliers do
		if calmNow and flier.extra then
			continue
		end
		local x, z, dx, dz = Path.at(flier.path, flier.at + flier.speed * now)
		local bob = math.sin(now * 1.3 + number * 2.1) * Config.bob
		place(flier.craft, CFrame.lookAlong(Vector3.new(x, flier.y + bob, z), Vector3.new(dx, 0, dz)))
	end

	-- The airship is far and slow: every third frame is enough for it.
	if frame % 3 == 0 then
		local ship = Config.airship
		local round = now / ship.seconds % 1 * 2 * math.pi
		local c, w = math.cos(round), math.sin(round)
		place(
			airship,
			CFrame.lookAlong(Vector3.new(c * ship.radius, ship.y, w * ship.radius), Vector3.new(-w, 0, c))
		)
	end

	for number, glider in gliders do
		local light = glider.light
		local segment = Config.rift.segments[light[1]]
		local phase = (now / light[4] + light[5]) % 1 * 2 * math.pi
		local share = 0.5 - 0.5 * math.cos(phase)
		local a = math.rad(segment[1] + (segment[2] - segment[1]) * share + glider.turn)
		local ca, sa = math.cos(a), math.sin(a)
		local way = if math.sin(phase) >= 0 then 1 else -1
		local at = Vector3.new(ca * light[2], light[3], sa * light[2])
		if (at - eye).Magnitude < FAR or (frame + number) % 4 == 0 then
			place(glider.craft, CFrame.lookAlong(at, Vector3.new(-sa, 0, ca) * way))
		end
	end

	Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)

	-- A slow blink of a second and a half: far below three flashes a second.
	local on = calmNow or now % 1.5 < 1.1
	if on ~= lit then
		lit = on
		local transparency = if on then 0 else 0.8
		for _, lamp in airship.blinks do
			lamp.Transparency = transparency
		end
		for _, flier in fliers do
			for _, lamp in flier.craft.blinks do
				lamp.Transparency = transparency
			end
		end
	end
end

return Sky
