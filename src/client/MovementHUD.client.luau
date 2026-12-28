--!strict
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Theme = require(script.Parent.UiTheme)
local config = require(game:GetService("ReplicatedStorage").Shared.Config.MovementConfig)
local player = Players.LocalPlayer
local colors = Theme.Colors
local gui = Instance.new("ScreenGui")
gui.Name = "MovementHUD"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.DisplayOrder = 1
gui.Parent = player:WaitForChild("PlayerGui")

local function frame(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colors.Track
	f.Parent = parent
	return f
end
local function label(parent: Frame, x: number, y: number, w: number, size: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Theme.Fonts.Label
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, size + 5)
	t.TextSize = size
	t.TextColor3 = colors.White
	t.TextStrokeTransparency = 0.58
	t.Text = ""
	t.Parent = parent
	return t
end
-- Align the fuel line with the health track in CombatHud.
local fuel = frame(gui, 0, 0, 226, 96)
fuel.Name = "Propulsion"
fuel.BackgroundTransparency = 1
fuel.AnchorPoint = Vector2.new(0, 1)
fuel.Position = UDim2.new(0, 24, 1, -22)
local left = Instance.new("UIScale")
left.Parent = fuel
local readout = label(fuel, 0, 72, 120, 13)
readout.TextXAlignment = Enum.TextXAlignment.Left
local level = label(fuel, 170, 72, 56, 13)
level.TextXAlignment = Enum.TextXAlignment.Right
local track = frame(fuel, 63, 79, 116, 5)
local fill = frame(track, 0, 0, 116, 5)
local boost = label(fuel, 119, 23, 107, 12)
boost.TextXAlignment = Enum.TextXAlignment.Right
local movement = frame(gui, 0, 0, 226, 80)
movement.Name = "Movement"
movement.BackgroundTransparency = 1
movement.AnchorPoint = Vector2.new(0.5, 1)
movement.Position = UDim2.new(0.5, 0, 1, -22)
local middle = Instance.new("UIScale")
middle.Parent = movement
local speed = label(movement, 0, 2, 226, 16)
local pace = frame(movement, 26, 31, 174, 3)
local progress = frame(pace, 0, 0, 0, 3)
local hints =
	{ label(movement, 0, 56, 66, 12), label(movement, 66, 56, 78, 12), label(movement, 144, 56, 82, 12) }
local states: { [string]: string } = {
	Slide = "Slide",
	WallRun = "Wall run",
	WallJump = "Wall jump",
	Jetpack = "Jetpack",
	Sprint = "Sprint",
	Mantle = "Mantle",
	Airborne = "Air",
}
local function update()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		gui.Enabled = false
		return
	end
	gui.Enabled = not Theme.inLoadout()
	local size = gui.AbsoluteSize
	left.Scale = Theme.hudScale(size)
	middle.Scale = left.Scale
	local now = time()
	local state = tostring(root:GetAttribute("MoveState"))
	local fraction = math.clamp(
		((root:GetAttribute("MoveFuel") :: number?) or config.FuelCapacity) / config.FuelCapacity,
		0,
		1
	)
	local cooling = now < ((root:GetAttribute("MoveJetReadyAt") :: number?) or 0)
	local spent = human:GetAttribute("MoveBoostSpent") == true
	local color = if fraction < 0.2 or cooling then colors.Coral else colors.Orange
	readout.Text = "JET"
	readout.TextColor3 = color
	level.Text = string.format("%.0f%%", fraction * 100)
	fill.Size = UDim2.fromScale(fraction, 1)
	fill.BackgroundColor3 = color
	boost.Text = if cooling
		then "COOLING"
		elseif fraction < 0.2 then "LOW FUEL"
		elseif spent then "RECHARGING"
		else ""
	boost.TextColor3 = color
	local v = root.AssemblyLinearVelocity
	local amount = math.round(Vector3.new(v.X, 0, v.Z).Magnitude)
	local active = states[state]
	local keyboard = Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local charges = math.max(0, config.MaxWallJumps - ((root:GetAttribute("MoveWallCount") :: number?) or 0))
	local slide = math.max(0, ((root:GetAttribute("MoveSlideReadyAt") :: number?) or 0) - now)
	local wall = math.max(0, ((root:GetAttribute("MoveWallReadyAt") :: number?) or 0) - now)
	movement.Position = UDim2.new(0.5, 0, 1, if size.X < 650 then -24 - 100 * left.Scale else -22)
	movement.Visible = (keyboard or amount > 0 or active ~= nil)
	speed.Visible = amount > 0 or active ~= nil
	pace.Visible = speed.Visible
	speed.Text = (if active then string.upper(active) .. "    " else "") .. tostring(amount) .. " st/s"
	progress.Size = UDim2.fromScale(math.min(1, amount / config.SlideMaxSpeed), 1)
	progress.BackgroundColor3 = if amount >= config.SprintSpeed then colors.Orange else colors.White
	hints[1].Text = if slide > 0
		then string.format("%.1fs", slide)
		elseif keyboard then "Ctrl  Slide"
		else "Slide"
	hints[2].Text = if keyboard then "Shift  Run" else "Run"
	hints[3].Text = if wall > 0
		then string.format("%.1fs", wall)
		elseif charges < config.MaxWallJumps then "Wall  ×" .. charges
		elseif keyboard then "Space  Wall"
		else "Wall"
	hints[1].TextColor3 = if state == "Slide" then colors.Orange else colors.Muted
	hints[2].TextColor3 = if state == "Sprint" then colors.Orange else colors.Muted
	hints[3].TextColor3 = if state == "WallRun" or state == "WallJump" then colors.Orange else colors.Muted
end
local connection = RunService.PreRender:Connect(update)
script.Destroying:Connect(function()
	connection:Disconnect()
	gui:Destroy()
end)
