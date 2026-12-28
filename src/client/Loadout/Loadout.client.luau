--!strict
-- Opens the loadout panel, and keeps the controls it uses away from the weapon.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local DeathCard = require(script.Parent.Parent.Match.DeathCard)
local Menu = require(script.Parent.Menu)
local UiTheme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer

-- Above GameplayContext (3000). The blocking context sinks what it binds.
local TOGGLE_PRIORITY = 3500
local BLOCK_PRIORITY = 4000

local function context(name: string, priority: number, sink: boolean): InputContext
	local instance = Instance.new("InputContext")
	instance.Name = name
	instance.Priority = priority
	instance.Sink = sink
	instance.Parent = ReplicatedStorage
	return instance
end

local function action(parent: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local instance = Instance.new("InputAction")
	instance.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = instance
	end
	instance.Parent = parent
	return instance
end

local toggles = context("LoadoutToggle", TOGGLE_PRIORITY, false)
local toggle = action(toggles, "Toggle", { Enum.KeyCode.B })
-- Only opens: while the menu is up, D-pad down moves the selection.
local padOpen = action(toggles, "PadOpen", { Enum.KeyCode.DPadDown })

local blocking = context("LoadoutBlock", BLOCK_PRIORITY, true)
blocking.Enabled = false
local block = action(blocking, "Block", {
	Enum.KeyCode.MouseLeftButton,
	Enum.KeyCode.MouseRightButton,
	Enum.KeyCode.ButtonR2,
	Enum.KeyCode.ButtonL2,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.R,
	Enum.KeyCode.V,
	Enum.KeyCode.F,
	Enum.KeyCode.G,
	Enum.KeyCode.C,
	Enum.KeyCode.DPadUp,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.KeypadOne,
	Enum.KeyCode.KeypadTwo,
	Enum.KeyCode.KeypadThree,
	Enum.KeyCode.KeypadFour,
	Enum.KeyCode.KeypadFive,
	Enum.KeyCode.KeypadSix,
})
local back = action(blocking, "Back", { Enum.KeyCode.ButtonB })
local previous = action(blocking, "Previous", { Enum.KeyCode.ButtonL1 })
local following = action(blocking, "Next", { Enum.KeyCode.ButtonR1 })

local hint = Instance.new("ScreenGui")
hint.Name = "LoadoutHint"
hint.ResetOnSpawn = false
hint.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
local open = Instance.new("TextButton")
open.AnchorPoint = Vector2.new(0, 1)
open.Size = UDim2.fromOffset(186, 40)
open.Font = UiTheme.Fonts.Header
open.TextSize = 13
open.TextColor3 = UiTheme.Colors.White
open.Selectable = false
open.Parent = hint
UiTheme.stylePanel(open, UiTheme.Colors.Cyan, 0.16, 5, 1.5)
UiTheme.brackets(open, UiTheme.Colors.Cyan, 6, 2, 2)
-- Reminds a locked player what they have already chosen.
local pendingLine = Instance.new("TextLabel")
pendingLine.BackgroundTransparency = 1
pendingLine.Size = UDim2.fromOffset(300, 18)
pendingLine.Font = UiTheme.Fonts.Header
pendingLine.TextSize = 12
pendingLine.TextColor3 = UiTheme.Colors.Orange
pendingLine.TextStrokeColor3 = UiTheme.Colors.Ink
pendingLine.TextStrokeTransparency = 0.4
pendingLine.Text = ""
pendingLine.Parent = hint
hint.Parent = player:WaitForChild("PlayerGui")

-- Hugs the bottom-left edge now that MovementHUD sits cleanly above it; lifts over the death card.
local HINT_BOTTOM = 16
local raised = HINT_BOTTOM

local function relabel()
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		-- A top corner: clear of the targets, the movement stick and jump.
		open.AnchorPoint = Vector2.new(1, 0)
		open.Position = UDim2.new(1, -8, 0, 8)
		open.Size = UDim2.fromOffset(112, 44)
		pendingLine.AnchorPoint = Vector2.new(1, 0)
		pendingLine.Position = UDim2.new(1, -8, 0, 56)
		pendingLine.TextXAlignment = Enum.TextXAlignment.Right
	else
		-- Bottom-left corner below MovementHUD.
		open.Size = UDim2.fromOffset(186, 40)
		open.AnchorPoint = Vector2.new(0, 1)
		open.Position = UDim2.new(0, 16, 1, -raised)
		pendingLine.AnchorPoint = Vector2.new(0, 1)
		pendingLine.Position = UDim2.new(0, 16, 1, -raised - 44)
		pendingLine.TextXAlignment = Enum.TextXAlignment.Left
	end
	open.Text = if input == Enum.PreferredInput.KeyboardAndMouse
		then "[B]  LOADOUT"
		elseif input == Enum.PreferredInput.Gamepad then "D-PAD DOWN  LOADOUT"
		else "LOADOUT"
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(relabel)
relabel()

-- Tells the simulation to ignore the weapon controls. It stays set after closing
-- until they are let go, so a held button neither fires nor counts as a new press.
local quiet = false
local function hush()
	local gameplay = player:FindFirstChild("GameplayContext")
	local signal = gameplay and gameplay:FindFirstChild("CombatMenuOpen")
	local source = signal and signal:FindFirstChild("Source")
	if not gameplay or not signal or not signal:IsA("InputAction") then
		return
	end
	local held = false
	for _, name in { "CombatShoot", "CombatZoom", "CombatGadget", "CombatReload" } do
		local weaponAction = gameplay:FindFirstChild(name)
		if weaponAction and weaponAction:IsA("InputAction") and weaponAction:GetState() == true then
			held = true
		end
	end
	quiet = Menu.isOpen() or (quiet and held)
	if source and source:IsA("InputBinding") and signal:GetState() ~= quiet then
		source:Fire(quiet)
	end
end

local function show()
	blocking.Enabled = true
	hint.Enabled = false
	Menu.open()
	hush()
end

Menu.closed = function()
	hint.Enabled = true
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Combat hides the icon while alive. The camera lock comes back by itself.
	UserInputService.MouseIconEnabled = not (humanoid and humanoid.Health > 0)
end

open.Activated:Connect(show)
toggle.Pressed:Connect(function()
	if Menu.isOpen() then
		Menu.close()
	else
		show()
	end
end)
padOpen.Pressed:Connect(function()
	if not Menu.isOpen() then
		show()
	end
end)
back.Pressed:Connect(Menu.close)
previous.Pressed:Connect(function()
	Menu.turn(-1)
end)
following.Pressed:Connect(function()
	Menu.turn(1)
end)

local function reminder(): string
	if Menu.appliesNow() then
		return ""
	end
	local names = {}
	for _, slot in { "Primary", "Sidearm", "Gadget" } :: { "Primary" | "Sidearm" | "Gadget" } do
		local held = Menu.carried(slot)
		if held and Menu.next(slot) ~= held then
			table.insert(names, string.upper(Menu.next(slot)))
		end
	end
	return if #names > 0 then "NEXT: " .. table.concat(names, ", ") else ""
end

RunService:BindToRenderStep("LoadoutMenu", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
	Menu.pump(os.clock())
	hush()
	local camera = Workspace.CurrentCamera
	local at = player:GetAttribute("RespawnAt")
	local bottom = if camera
			and type(at) == "number"
			and at > 0
		then math.max(HINT_BOTTOM, DeathCard.space(camera.ViewportSize))
		else HINT_BOTTOM
	if bottom ~= raised then
		raised = bottom
		relabel()
	end
	if Menu.isOpen() then
		UserInputService.MouseIconEnabled = true
		Menu.step(dt)
		return
	end
	pendingLine.Text = reminder()
	if blocking.Enabled and block:GetState() ~= true and back:GetState() ~= true then
		-- Keep blocking until every held button is let go, so closing never fires.
		blocking.Enabled = false
	end
end)
