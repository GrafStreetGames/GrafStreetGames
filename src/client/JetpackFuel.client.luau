--!strict
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local player = Players.LocalPlayer
if not player then
	return
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fuelCapacity = require(ReplicatedStorage.Shared.Config.MovementConfig).FuelCapacity
local SEGMENTS, GAP_SCALE, LOW = 10, 0.012, 0.25
local CYAN, AMBER = Color3.fromRGB(56, 224, 255), Color3.fromRGB(255, 178, 48)
local BG, TRACK = Color3.fromRGB(14, 18, 26), Color3.fromRGB(28, 36, 48)
local TEXT, MUTED, STROKE_IDLE =
	Color3.fromRGB(232, 240, 248), Color3.fromRGB(148, 166, 186), Color3.fromRGB(48, 62, 78)
local function round(p: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0, px), p
end
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.ScreenInsets =
	"JetpackFuelHud", false, Enum.ZIndexBehavior.Sibling, Enum.ScreenInsets.CoreUISafeInsets
local panel = Instance.new("Frame")
panel.Name, panel.AnchorPoint, panel.Position, panel.Size =
	"Panel", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -134), UDim2.new(0.3, 0, 0, 38)
panel.BackgroundColor3, panel.BackgroundTransparency, panel.BorderSizePixel, panel.Parent = BG, 0.16, 0, gui
round(panel, 8)
local limit = Instance.new("UISizeConstraint")
limit.MinSize, limit.MaxSize, limit.Parent = Vector2.new(168, 36), Vector2.new(248, 42), panel
local stroke = Instance.new("UIStroke")
stroke.Thickness, stroke.Color, stroke.Transparency, stroke.Parent = 1, STROKE_IDLE, 0.45, panel
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom, pad.Parent =
	UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 6), UDim.new(0, 7), panel
local function label(
	name: string,
	align: Enum.TextXAlignment,
	pos: UDim2,
	color: Color3,
	font: Enum.Font,
	text: string
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name, lbl.BackgroundTransparency, lbl.BorderSizePixel, lbl.Size, lbl.Position =
		name, 1, 0, UDim2.new(0.5, 0, 0, 14), pos
	lbl.Font, lbl.TextSize, lbl.TextColor3, lbl.TextXAlignment, lbl.Text, lbl.Parent =
		font, 12, color, align, text, panel
	return lbl
end
local jetLabel =
	label("JetLabel", Enum.TextXAlignment.Left, UDim2.fromScale(0, 0), MUTED, Enum.Font.GothamBold, "JET")
local pctLabel = label(
	"PctLabel",
	Enum.TextXAlignment.Right,
	UDim2.fromScale(0.5, 0),
	TEXT,
	Enum.Font.GothamMedium,
	"100%"
)
local bar = Instance.new("Frame")
bar.Name, bar.BackgroundTransparency, bar.BorderSizePixel = "Segments", 1, 0
bar.AnchorPoint, bar.Position, bar.Size, bar.Parent =
	Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 6), panel
local layout = Instance.new("UIListLayout")
layout.FillDirection, layout.SortOrder, layout.Padding, layout.Parent =
	Enum.FillDirection.Horizontal, Enum.SortOrder.LayoutOrder, UDim.new(GAP_SCALE, 0), bar
local segWidth = (1 - GAP_SCALE * (SEGMENTS - 1)) / SEGMENTS
local segFills: { Frame }, segVals: { number } = {}, {}
for i = 1, SEGMENTS do
	local slot = Instance.new("Frame")
	slot.Name, slot.LayoutOrder, slot.BorderSizePixel, slot.BackgroundColor3, slot.Size =
		"Slot" .. tostring(i), i, 0, TRACK, UDim2.fromScale(segWidth, 1)
	local fill = Instance.new("Frame")
	fill.Name, fill.BorderSizePixel, fill.BackgroundColor3, fill.Size, fill.Parent =
		"Fill", 0, CYAN, UDim2.fromScale(1, 1), slot
	round(slot, 2)
	round(fill, 2)
	slot.Parent, segFills[i], segVals[i] = bar, fill, 1
end
local lastDisplay, lastPct, lastLow, lastJet = 1, 100, false, false
local render = RunService.PreRender:Connect(function()
	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	panel.Visible = hrp ~= nil and humanoid ~= nil and humanoid.Health > 0
	if not hrp then
		return
	end
	local raw = hrp:GetAttribute("MoveFuel")
	local display = math.clamp((if typeof(raw) == "number" then raw else fuelCapacity) / fuelCapacity, 0, 1)
	local jet = hrp:GetAttribute("MoveState") == "Jetpack"
	if display == lastDisplay and jet == lastJet then
		return
	end
	local low = display <= LOW
	if low ~= lastLow or jet ~= lastJet then
		local accent = if low then AMBER else CYAN
		stroke.Color, stroke.Transparency =
			if jet or low then accent else STROKE_IDLE, if jet then 0.2 else 0.45
		jetLabel.TextColor3, pctLabel.TextColor3 =
			if jet or low then accent else MUTED, if low then AMBER else TEXT
		for _, f in segFills do
			f.BackgroundColor3 = accent
		end
		lastLow, lastJet = low, jet
	end
	if display ~= lastDisplay then
		for i, f in segFills do
			local v = math.clamp(display * SEGMENTS - (i - 1), 0, 1)
			if v ~= segVals[i] then
				f.Visible, f.Size, segVals[i] = v > 0.01, UDim2.fromScale(v, 1), v
			end
		end
		lastDisplay = display
	end
	local pct = math.floor(display * 100 + 0.5)
	if pct ~= lastPct then
		pctLabel.Text, lastPct = tostring(pct) .. "%", pct
	end
end)
script.Destroying:Connect(function()
	render:Disconnect()
	gui:Destroy()
end)
-- Leave the support hand and weapon visible beside the combat status strip.
local function layoutPanel()
	local wide = gui.AbsoluteSize.X >= 860
	panel.AnchorPoint = Vector2.new(if wide then 0 else 0.5, 1)
	panel.Position = if wide then UDim2.new(0, 16, 1, -16) else UDim2.new(0.5, 0, 1, -134)
	panel.Size = if wide then UDim2.fromOffset(176, 38) else UDim2.new(0.3, 0, 0, 38)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPanel)
gui.Parent = playerGui
layoutPanel()
