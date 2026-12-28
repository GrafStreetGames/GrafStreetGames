--!strict
-- What a lift shows and sounds like on this screen: the floor over each door and in the car, the call panels, a flash
-- of the door frame when the car arrives, and the two controls of the car, which follow the eyes of whoever rides.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lifts"))
local LiftMotion = require(Shared:WaitForChild("LiftMotion"))

local TICK = "rbxasset://sounds/volume_slider.ogg"
local FLASH, FLASH_TIME = Color3.fromRGB(255, 244, 224), 0.8
local INK = Color3.fromRGB(255, 232, 200)

type Lift = {
	stops: { number },
	names: { string },
	home: number,
	floor: BasePart?,
	displays: { [BasePart]: TextLabel },
	stood: number?,
	flashed: number,
	items: { Instance }, -- its prompts, screens and frames, gathered as they arrive
	model: Instance,
}

local lifts: { [Instance]: Lift } = {}
local colours: { [BasePart]: Color3 } = {}
local me = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function label(part: BasePart): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LiftText"
	gui.Face = (Enum.NormalId :: any)[part:GetAttribute("Face") :: string]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Adornee = part
	gui.ResetOnSpawn = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = INK
	text.Parent = gui
	gui.Parent = me:WaitForChild("PlayerGui")
	return text
end

local listening = false

-- A short tick from the door, the sound the game already uses for fuses.
local function tick(at: BasePart, speed: number)
	if not camera then
		return
	end
	if not listening then
		listening = true
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = camera
		local ears = Instance.new("AudioListener")
		ears.AudioInteractionGroup = "Lifts"
		ears.Parent = camera
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = ears, output
		wire.Parent = ears
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.AudioInteractionGroup = "Lifts"
	emitter.Parent = at
	local voice = Instance.new("AudioPlayer")
	voice.Asset = TICK
	voice.Volume, voice.PlaybackSpeed = 0.8, speed
	voice.Parent = emitter
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = voice, emitter
	wire.Parent = voice
	voice:Play()
	voice.Ended:Once(function()
		emitter:Destroy()
	end)
end

local function set(prompt: ProximityPrompt, enabled: boolean, object: string?)
	if prompt.Enabled ~= enabled then
		prompt.Enabled = enabled
	end
	if object and prompt.ObjectText ~= object then
		prompt.ObjectText = object
	end
end

local function update(lift: Lift, root: BasePart?, sole: number)
	local floor = lift.floor
	if not floor then
		return
	end
	-- Gone with its building: no screens over nothing and no prompts.
	local down = lift.model:GetAttribute("Down") == true
	for _, text in lift.displays do
		local gui = text.Parent
		if gui and gui:IsA("SurfaceGui") then
			gui.Enabled = not down
		end
	end
	if down then
		for _, item in lift.items do
			if item:IsA("ProximityPrompt") then
				item.Enabled = false
			end
		end
		return
	end
	local from = floor:GetAttribute("From") :: number?
	local to = floor:GetAttribute("To") :: number?
	local home = floor:GetAttribute("Home") :: CFrame?
	if not from or not to or not home then
		return
	end
	local pose = LiftMotion.pose(
		lift.stops,
		{ from = from, to = to, leaveAt = floor:GetAttribute("LeaveAt") :: number? or 0 },
		time(),
		Config
	)

	-- The stop the car is nearest, and the way it is going.
	local nearest = 1
	for index, y in lift.stops do
		if math.abs(y - pose.y) < math.abs(lift.stops[nearest] - pose.y) then
			nearest = index
		end
	end
	local arrow = if pose.arrived or from == to then "" elseif to > from then "\u{25B2} " else "\u{25BC} "
	local where = arrow .. string.upper(lift.names[if pose.stop then pose.stop else nearest])

	local arrived = pose.stop ~= nil and pose.arrived
	if arrived and lift.stood == nil then
		lift.flashed = time()
	end
	local flashing = time() - lift.flashed < FLASH_TIME

	local riding = false
	if root then
		local over = home:PointToObjectSpace(root.Position)
		riding = LiftMotion.aboard(over, root.Position.Y - sole - pose.y, Config.half, Config.height)
	end

	for _, item in lift.items do
		if item:IsA("ProximityPrompt") then
			local host = item.Parent
			if not host then
				continue
			end
			if host:IsA("Attachment") then
				local up = (host.Parent :: Instance):GetAttribute("LiftButton") == "up"
				local at = to :: number
				local goal = if up then #lift.stops else LiftMotion.down(at, lift.home)
				set(item, riding and goal ~= at, "to " .. string.lower(lift.names[goal]))
				if riding and root and camera then
					local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
					if look.Magnitude > 0.1 then
						host.WorldPosition = camera.CFrame.Position + look.Unit * 2.5 - Vector3.yAxis * 0.6
					end
				end
			else
				local stop = host:GetAttribute("LiftCall") :: number
				set(item, not riding and not (pose.arrived and pose.stop == stop))
			end
		elseif item:IsA("BasePart") then
			local shown = item:GetAttribute("LiftDisplay")
			local panel = item:GetAttribute("LiftPanel")
			local frame = item:GetAttribute("LiftFrame")
			if shown or panel then
				local text = lift.displays[item]
				if not text or not text.Parent or not (text.Parent :: any).Parent then
					text = label(item)
					lift.displays[item] = text
				end
				local words = where
				if panel then
					words = if pose.arrived and pose.stop == panel
						then "OPEN"
						elseif to == panel and not pose.arrived then "COMING"
						else "CALL"
				end
				if text.Text ~= words then
					text.Text = words
				end
			elseif frame then
				colours[item] = colours[item] or item.Color
				item.Color = if flashing and frame == pose.stop then FLASH else colours[item]
			end
		end
	end

	if arrived and lift.stood == nil then
		for item, _ in lift.displays do
			if item.Parent and item:GetAttribute("LiftDisplay") == pose.stop then
				tick(item, 1.4)
			end
		end
	end
	lift.stood = if arrived then pose.stop else nil
end

local function add(model: Instance)
	if type(model:GetAttribute("Lift")) ~= "string" or lifts[model] then
		return
	end
	local stops, names, home = Config.read(model)
	local made: Lift = {
		stops = stops,
		names = names,
		home = home,
		floor = nil :: BasePart?,
		displays = {},
		stood = home :: number?,
		flashed = -10,
		items = {},
		model = model,
	}
	lifts[model] = made
	local function take(item: Instance)
		if item:IsA("BasePart") and item:GetAttribute("LiftState") then
			made.floor = item
		end
		if
			item:IsA("ProximityPrompt")
			or item:GetAttribute("LiftDisplay")
			or item:GetAttribute("LiftPanel")
			or item:GetAttribute("LiftFrame")
		then
			table.insert(made.items, item)
		end
	end
	model.DescendantAdded:Connect(take)
	model.DescendantRemoving:Connect(function(item)
		local at = table.find(made.items, item)
		if at then
			table.remove(made.items, at)
		end
	end)
	for _, item in model:GetDescendants() do
		take(item)
	end
end

for _, model in CollectionService:GetTagged(Config.tag) do
	add(model)
end
CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	local host = prompt.Parent
	if host and host:IsA("BasePart") and host:GetAttribute("LiftCall") then
		tick(host, 1)
	elseif host and host:IsA("Attachment") and (host.Parent :: Instance):GetAttribute("LiftButton") then
		tick(host.Parent :: BasePart, 1)
	end
end)

RunService.PreRender:Connect(function()
	local character = me.Character
	local found = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = if found and found:IsA("BasePart") and humanoid and humanoid.Health > 0 then found else nil
	local sole = if root and humanoid then humanoid.HipHeight + root.Size.Y / 2 else 0
	for _, lift in lifts do
		update(lift, root, sole)
	end
end)
