--!strict
-- Redesigned arcade sci-fi MovementHUD.
-- Clean cyan/navy panels with dynamic state colors (Lime on slide boost,
-- Orange-Gold on burst ready, Coral Red on low fuel/cooldown), snappy TweenService
-- animations, and a subtle peripheral speed-lines/glow overlay.
-- Reads predicted movement state attributes only; never mutates gameplay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiTheme = require(script.Parent.UiTheme)
local config = require(ReplicatedStorage.Shared.Config.MovementConfig)

local player = Players.LocalPlayer
if not player then
	return
end

local Colors = UiTheme.Colors
local Fonts = UiTheme.Fonts
local CENTER = Vector2.new(0.5, 0.5)

local SEGMENTS = 10
local SEGMENT_GAP = 0.018
local LOW_FUEL = 0.25
local SPEED_LINE_START = config.WalkSpeed * 1.12
local SPEED_LINE_FULL = config.SlideMaxSpeed
local METER_TICKS = 12
local BAR_TWEEN = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local COLOR_TWEEN = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local COOLDOWN_TWEEN = TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

-- Scale-only helper builders
local function makeFrame(parent: Instance, name: string, pos: UDim2, size: UDim2, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor or CENTER
	f.Position = pos
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end

local function makeLabel(
	parent: Instance,
	name: string,
	pos: UDim2,
	size: UDim2,
	font: Enum.Font,
	color: Color3,
	text: string,
	align: Enum.TextXAlignment,
	minText: number,
	maxText: number
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.AnchorPoint = CENTER
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Font = font
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Colors.Ink
	lbl.TextStrokeTransparency = 0.55
	lbl.TextXAlignment = align
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Text = text
	lbl.Parent = parent
	UiTheme.textConstraint(lbl, minText, maxText)
	return lbl
end

local function makeScaleTicks(parent: Instance, count: number, color: Color3): { Frame }
	local strip = makeFrame(parent, "AccentTicks", UDim2.fromScale(0.22, 0.04), UDim2.fromScale(0.32, 0.08))
	local ticks: { Frame } = {}
	local slotW = 1 / count
	for i = 1, count do
		local t = Instance.new("Frame")
		t.Name = "Tick" .. tostring(i)
		t.AnchorPoint = CENTER
		t.Position = UDim2.fromScale((i - 0.5) * slotW, 0.5)
		t.Size = UDim2.fromScale(slotW * 0.55, 1)
		t.BorderSizePixel = 0
		t.BackgroundColor3 = color
		t.BackgroundTransparency = if i == count then 0.35 else 0.05
		t.Rotation = 20
		t.Parent = strip
		table.insert(ticks, t)
	end
	return ticks
end

local function makeScaleBrackets(parent: Instance, color: Color3): { Frame }
	local frames: { Frame } = {}
	local corners = {
		{ ax = 0, ay = 0, px = 0.025, py = 0.06 },
		{ ax = 1, ay = 0, px = 0.975, py = 0.06 },
		{ ax = 0, ay = 1, px = 0.025, py = 0.94 },
		{ ax = 1, ay = 1, px = 0.975, py = 0.94 },
	}
	for _, cfg in corners do
		local h = Instance.new("Frame")
		h.Name = "BracketH"
		h.AnchorPoint = Vector2.new(cfg.ax, cfg.ay)
		h.Position = UDim2.fromScale(cfg.px, cfg.py)
		h.Size = UDim2.fromScale(0.06, 0.028)
		h.BackgroundColor3 = color
		h.BorderSizePixel = 0
		h.ZIndex = 5
		h.Parent = parent
		table.insert(frames, h)

		local v = Instance.new("Frame")
		v.Name = "BracketV"
		v.AnchorPoint = Vector2.new(cfg.ax, cfg.ay)
		v.Position = UDim2.fromScale(cfg.px, cfg.py)
		v.Size = UDim2.fromScale(0.012, 0.14)
		v.BackgroundColor3 = color
		v.BorderSizePixel = 0
		v.ZIndex = 5
		v.Parent = parent
		table.insert(frames, v)
	end
	return frames
end

local function makeHudGui(): (ScreenGui, ScreenGui)
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

	local fxGui = Instance.new("ScreenGui")
	fxGui.Name = "MovementSpeedFx"
	fxGui.ResetOnSpawn = false
	fxGui.IgnoreGuiInset = true
	fxGui.DisplayOrder = 0
	fxGui.ScreenInsets = Enum.ScreenInsets.None
	fxGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	fxGui.Parent = playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "MovementHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	return gui, fxGui
end

local gui, fxGui = makeHudGui()

-- Subtle peripheral speed-lines and edge glow overlay (never covers crosshair).
type Streak = { frame: Frame, baseAlpha: number }
local edgeGlows: { Frame } = {}
local speedStreaks: { Streak } = {}

for _, side in { -1, 1 } do
	local glow = makeFrame(
		fxGui,
		if side < 0 then "EdgeGlowLeft" else "EdgeGlowRight",
		UDim2.fromScale(if side < 0 then 0.05 else 0.95, 0.5),
		UDim2.fromScale(0.12, 1)
	)
	glow.BackgroundColor3 = Colors.Cyan
	glow.BackgroundTransparency = 1
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = if side < 0 then 0 else 180
	g.Parent = glow
	table.insert(edgeGlows, glow)

	-- Clean crisp radial-ish edge speed streaks along the outer 12% of the viewport.
	local specs = {
		{ y = 0.18, len = 0.085, thick = 0.0025, rot = 18 * side, alpha = 0.45 },
		{ y = 0.34, len = 0.065, thick = 0.002, rot = 9 * side, alpha = 0.55 },
		{ y = 0.50, len = 0.05, thick = 0.002, rot = 0, alpha = 0.62 },
		{ y = 0.66, len = 0.068, thick = 0.002, rot = -9 * side, alpha = 0.55 },
		{ y = 0.82, len = 0.085, thick = 0.0025, rot = -18 * side, alpha = 0.45 },
	}
	for idx, spec in specs do
		local line = makeFrame(
			fxGui,
			"Streak" .. tostring(side) .. "_" .. tostring(idx),
			UDim2.fromScale(if side < 0 then 0.04 else 0.96, spec.y),
			UDim2.fromScale(spec.len, spec.thick)
		)
		line.Rotation = spec.rot
		line.BackgroundColor3 = Colors.CyanSoft
		line.BackgroundTransparency = 1
		local lg = Instance.new("UIGradient")
		lg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		lg.Rotation = if side < 0 then 0 else 180
		lg.Parent = line
		table.insert(speedStreaks, { frame = line, baseAlpha = spec.alpha })
	end
end

-- Root wrapper so we can hide/show everything cleanly when dead.
local rootContainer = makeFrame(gui, "Root", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))

-- 1) JETPACK FUEL PANEL (chunky segmented fuel bar + Burst Ready indicator)
local jetPanel =
	makeFrame(rootContainer, "JetpackPanel", UDim2.fromScale(0.115, 0.805), UDim2.fromScale(0.195, 0.115))
UiTheme.aspect(jetPanel, 3.0)
local jetBorder = UiTheme.stylePanel(jetPanel, Colors.Cyan, 0.16, 6, 1.8)
local jetScale = Instance.new("UIScale")
jetScale.Parent = jetPanel
local jetBrackets = makeScaleBrackets(jetPanel, Colors.Cyan)
local jetTicks = makeScaleTicks(jetPanel, 7, Colors.Cyan)
local jetTopAccent =
	makeFrame(jetPanel, "TopAccent", UDim2.fromScale(0.72, 0.02), UDim2.fromScale(0.46, 0.03))
jetTopAccent.BackgroundColor3 = Colors.Cyan
jetTopAccent.BackgroundTransparency = 0.05

makeLabel(
	jetPanel,
	"JetHeader",
	UDim2.fromScale(0.27, 0.25),
	UDim2.fromScale(0.44, 0.22),
	Fonts.Header,
	Colors.White,
	"JETPACK",
	Enum.TextXAlignment.Left,
	9,
	16
)

local burstBadge = makeFrame(jetPanel, "BurstBadge", UDim2.fromScale(0.73, 0.25), UDim2.fromScale(0.44, 0.25))
burstBadge.BackgroundColor3 = Colors.Track
burstBadge.BackgroundTransparency = 0.2
UiTheme.corner(burstBadge, 4)
local burstBorder = UiTheme.stroke(burstBadge, Colors.Orange, 1.2, 0.15)
local burstScale = Instance.new("UIScale")
burstScale.Parent = burstBadge
local burstLabel = makeLabel(
	burstBadge,
	"BurstLabel",
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromScale(0.92, 0.82),
	Fonts.Header,
	Colors.Orange,
	"BURST READY",
	Enum.TextXAlignment.Center,
	7,
	12
)

local segBar = makeFrame(jetPanel, "FuelSegments", UDim2.fromScale(0.40, 0.68), UDim2.fromScale(0.70, 0.30))
local segLayout = Instance.new("UIListLayout")
segLayout.FillDirection = Enum.FillDirection.Horizontal
segLayout.VerticalAlignment = Enum.VerticalAlignment.Center
segLayout.SortOrder = Enum.SortOrder.LayoutOrder
segLayout.Padding = UDim.new(SEGMENT_GAP, 0)
segLayout.Parent = segBar

local segWidth = (1 - SEGMENT_GAP * (SEGMENTS - 1)) / SEGMENTS
local segFills: { Frame } = {}
local segValues: { number } = {}
for i = 1, SEGMENTS do
	local slot = Instance.new("Frame")
	slot.Name = "Slot" .. tostring(i)
	slot.LayoutOrder = i
	slot.BorderSizePixel = 0
	slot.BackgroundColor3 = Colors.Track
	slot.BackgroundTransparency = 0.15
	slot.Size = UDim2.fromScale(segWidth, 1)
	UiTheme.corner(slot, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.fromScale(0, 0.5)
	fill.Size = UDim2.fromScale(1, 0.86)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Colors.Cyan
	fill.Parent = slot
	UiTheme.corner(fill, 2)
	slot.Parent = segBar
	segFills[i] = fill
	segValues[i] = 1
end

local fuelPctLabel = makeLabel(
	jetPanel,
	"FuelPct",
	UDim2.fromScale(0.86, 0.68),
	UDim2.fromScale(0.20, 0.34),
	Fonts.Header,
	Colors.White,
	"100%",
	Enum.TextXAlignment.Right,
	10,
	20
)

-- 2) VERTICAL REGEN / FUEL METER (beside Jetpack panel, inspired by reference vertical bar)
local regenPanel =
	makeFrame(rootContainer, "RegenMeter", UDim2.fromScale(0.242, 0.78), UDim2.fromScale(0.042, 0.215))
UiTheme.aspect(regenPanel, 0.34)
local regenBorder = UiTheme.stylePanel(regenPanel, Colors.Cyan, 0.16, 6, 1.8)
local regenScale = Instance.new("UIScale")
regenScale.Parent = regenPanel
local regenTopAccent =
	makeFrame(regenPanel, "TopAccent", UDim2.fromScale(0.5, 0.018), UDim2.fromScale(0.76, 0.016))
regenTopAccent.BackgroundColor3 = Colors.Cyan

local regenHeader = makeLabel(
	regenPanel,
	"RegenHeader",
	UDim2.fromScale(0.5, 0.105),
	UDim2.fromScale(0.86, 0.10),
	Fonts.Header,
	Colors.White,
	"FUEL",
	Enum.TextXAlignment.Center,
	7,
	12
)

local regenTrack = makeFrame(regenPanel, "Track", UDim2.fromScale(0.60, 0.56), UDim2.fromScale(0.32, 0.72))
regenTrack.BackgroundColor3 = Colors.Track
regenTrack.BackgroundTransparency = 0.1
regenTrack.ClipsDescendants = true
UiTheme.corner(regenTrack, 3)

local regenFill =
	makeFrame(regenTrack, "Fill", UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 1), Vector2.new(0.5, 1))
regenFill.BackgroundColor3 = Colors.Cyan
regenFill.BackgroundTransparency = 0
local regenGrad = Instance.new("UIGradient")
regenGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Colors.White),
	ColorSequenceKeypoint.new(0.35, Colors.Cyan),
	ColorSequenceKeypoint.new(1, Colors.NavyTop),
})
regenGrad.Rotation = 90
regenGrad.Parent = regenFill

-- Clean left scale tick marks on the vertical meter.
local tickColumn = makeFrame(regenPanel, "Ticks", UDim2.fromScale(0.24, 0.56), UDim2.fromScale(0.22, 0.72))
for i = 0, METER_TICKS do
	local major = i % 3 == 0
	local tk = Instance.new("Frame")
	tk.AnchorPoint = Vector2.new(1, 0.5)
	tk.Position = UDim2.fromScale(1, i / METER_TICKS)
	tk.Size = UDim2.fromScale(if major then 1 else 0.55, 0.012)
	tk.BorderSizePixel = 0
	tk.BackgroundColor3 = if major then Colors.CyanSoft else Colors.Muted
	tk.BackgroundTransparency = if major then 0.2 else 0.55
	tk.Parent = tickColumn
end

-- 3) SPEED + MOMENTUM PANEL (bottom-right, bold arcade speedometer)
local speedPanel =
	makeFrame(rootContainer, "SpeedPanel", UDim2.fromScale(0.885, 0.885), UDim2.fromScale(0.195, 0.115))
UiTheme.aspect(speedPanel, 3.0)
local speedBorder = UiTheme.stylePanel(speedPanel, Colors.Cyan, 0.16, 6, 1.8)
local speedScale = Instance.new("UIScale")
speedScale.Parent = speedPanel
local speedBrackets = makeScaleBrackets(speedPanel, Colors.Cyan)
local speedTicks = makeScaleTicks(speedPanel, 7, Colors.Cyan)
local speedTopAccent =
	makeFrame(speedPanel, "TopAccent", UDim2.fromScale(0.72, 0.02), UDim2.fromScale(0.46, 0.03))
speedTopAccent.BackgroundColor3 = Colors.Cyan

makeLabel(
	speedPanel,
	"SpeedHeader",
	UDim2.fromScale(0.25, 0.22),
	UDim2.fromScale(0.40, 0.18),
	Fonts.Label,
	Colors.Muted,
	"SPEED",
	Enum.TextXAlignment.Left,
	8,
	13
)

local statePill = makeLabel(
	speedPanel,
	"StateTag",
	UDim2.fromScale(0.74, 0.22),
	UDim2.fromScale(0.42, 0.20),
	Fonts.Header,
	Colors.Cyan,
	"READY",
	Enum.TextXAlignment.Right,
	8,
	13
)

local speedNumber = makeLabel(
	speedPanel,
	"SpeedValue",
	UDim2.fromScale(0.22, 0.56),
	UDim2.fromScale(0.36, 0.50),
	Fonts.Header,
	Colors.White,
	"0",
	Enum.TextXAlignment.Left,
	16,
	36
)

makeLabel(
	speedPanel,
	"SpeedUnit",
	UDim2.fromScale(0.22, 0.85),
	UDim2.fromScale(0.36, 0.16),
	Fonts.Label,
	Colors.Muted,
	"ST/S",
	Enum.TextXAlignment.Left,
	7,
	11
)

local momTrack =
	makeFrame(speedPanel, "MomentumTrack", UDim2.fromScale(0.70, 0.66), UDim2.fromScale(0.50, 0.22))
momTrack.BackgroundColor3 = Colors.Track
momTrack.BackgroundTransparency = 0.1
momTrack.ClipsDescendants = true
UiTheme.corner(momTrack, 3)

local momFill =
	makeFrame(momTrack, "Fill", UDim2.fromScale(0, 0.5), UDim2.fromScale(0, 1), Vector2.new(0, 0.5))
momFill.BackgroundColor3 = Colors.Cyan
momFill.BackgroundTransparency = 0
UiTheme.corner(momFill, 3)

-- Sprint speed reference marker notch on momentum bar.
local sprintFrac = math.clamp(config.SprintSpeed / config.SlideMaxSpeed, 0.1, 0.9)
local sprintNotch =
	makeFrame(momTrack, "SprintNotch", UDim2.fromScale(sprintFrac, 0.5), UDim2.fromScale(0.018, 1))
sprintNotch.BackgroundColor3 = Colors.White
sprintNotch.BackgroundTransparency = 0.35
sprintNotch.ZIndex = 3

-- 4) Keyboard bindings from MovementSetup.
type Badge = {
	frame: Frame,
	scale: UIScale,
	border: UIStroke,
	keyBox: Frame,
	keyBorder: UIStroke,
	keyLabel: TextLabel,
	nameLabel: TextLabel,
	fill: Frame,
	lastState: string,
}

local badgeStrip =
	makeFrame(rootContainer, "AbilityBadges", UDim2.fromScale(0.885, 0.775), UDim2.fromScale(0.195, 0.068))
UiTheme.aspect(badgeStrip, 5.2)

local badgeLayout = Instance.new("UIListLayout")
badgeLayout.FillDirection = Enum.FillDirection.Horizontal
badgeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
badgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center
badgeLayout.SortOrder = Enum.SortOrder.LayoutOrder
badgeLayout.Padding = UDim.new(0.028, 0)
badgeLayout.Parent = badgeStrip

local function createBadge(order: number, keyText: string, nameText: string, widthScale: number): Badge
	local frame = Instance.new("Frame")
	frame.Name = nameText:gsub(" ", "") .. "Badge"
	frame.LayoutOrder = order
	frame.AnchorPoint = CENTER
	frame.Size = UDim2.fromScale(widthScale, 1)
	local border = UiTheme.stylePanel(frame, Colors.Cyan, 0.16, 4, 1.5)
	frame.ClipsDescendants = true
	frame.Parent = badgeStrip

	local scaleObj = Instance.new("UIScale")
	scaleObj.Parent = frame

	local keyBox = makeFrame(frame, "KeyCap", UDim2.fromScale(0.5, 0.34), UDim2.fromScale(0.80, 0.38))
	keyBox.BackgroundColor3 = Colors.Track
	keyBox.BackgroundTransparency = 0.05
	UiTheme.corner(keyBox, 3)
	local keyBorder = UiTheme.stroke(keyBox, Colors.Cyan, 1, 0.25)

	local keyLabel = makeLabel(
		keyBox,
		"Key",
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(0.92, 0.86),
		Fonts.Header,
		Colors.CyanSoft,
		keyText,
		Enum.TextXAlignment.Center,
		7,
		11
	)

	local nameLabel = makeLabel(
		frame,
		"Action",
		UDim2.fromScale(0.5, 0.72),
		UDim2.fromScale(0.92, 0.26),
		Fonts.Label,
		Colors.White,
		nameText,
		Enum.TextXAlignment.Center,
		6,
		10
	)

	local fill =
		makeFrame(frame, "CooldownBar", UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.10), Vector2.new(0, 1))
	fill.BackgroundColor3 = Colors.Cyan
	fill.BackgroundTransparency = 0.05

	return {
		frame = frame,
		scale = scaleObj,
		border = border,
		keyBox = keyBox,
		keyBorder = keyBorder,
		keyLabel = keyLabel,
		nameLabel = nameLabel,
		fill = fill,
		lastState = "ready",
	}
end

-- Display requested labels; live bindings read MovementSetup/MovementRules attributes.
local slideBadge = createBadge(1, "CTRL", "SLIDE", 0.285)
local sprintBadge = createBadge(2, "SHIFT", "SPRINT", 0.315)
local wallBadge = createBadge(3, "SPACE", "WALL JUMP", 0.344)

-- Responsive mobile-safe layout (clears thumbstick, jump button, and CombatHud bottom strip).
local function layoutHud()
	local size = gui.AbsoluteSize
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local compact = touch or size.X < 860
	if compact then
		-- Move panels up & inward, away from bottom-left thumbstick and bottom-right jump button.
		jetPanel.Position = UDim2.fromScale(0.18, 0.56)
		jetPanel.Size = UDim2.fromScale(0.30, 0.13)
		regenPanel.Position = UDim2.fromScale(0.385, 0.56)
		regenPanel.Size = UDim2.fromScale(0.058, 0.18)
		speedPanel.Position = UDim2.fromScale(0.82, 0.56)
		speedPanel.Size = UDim2.fromScale(0.30, 0.13)
		badgeStrip.Position = UDim2.fromScale(0.82, 0.445)
		badgeStrip.Size = UDim2.fromScale(0.30, 0.08)
	else
		-- Desktop: bottom-left clears LoadoutHint at bottom edge; bottom-right mirrors cleanly.
		jetPanel.Position = UDim2.fromScale(0.115, 0.805)
		jetPanel.Size = UDim2.fromScale(0.195, 0.115)
		regenPanel.Position = UDim2.fromScale(0.242, 0.780)
		regenPanel.Size = UDim2.fromScale(0.042, 0.215)
		speedPanel.Position = UDim2.fromScale(0.885, 0.885)
		speedPanel.Size = UDim2.fromScale(0.195, 0.115)
		badgeStrip.Position = UDim2.fromScale(0.885, 0.775)
		badgeStrip.Size = UDim2.fromScale(0.195, 0.068)
	end
end

local function updateBadge(badge: Badge, mode: string, fillFrac: number, activeColor: Color3)
	local targetFill = math.clamp(fillFrac, 0, 1)
	TweenService:Create(badge.fill, COOLDOWN_TWEEN, { Size = UDim2.fromScale(targetFill, 0.10) }):Play()
	if mode == badge.lastState then
		return
	end
	badge.lastState = mode
	local color = if mode == "active"
		then activeColor
		elseif mode == "cooldown" then Colors.Coral
		elseif mode == "boost" then Colors.Orange
		else Colors.Cyan
	local keyColor = if mode == "cooldown" then Colors.Coral else Colors.CyanSoft
	TweenService:Create(badge.border, COLOR_TWEEN, {
		Color = color,
		Transparency = if mode == "active" or mode == "boost" then 0 else 0.22,
	}):Play()
	TweenService:Create(badge.keyBorder, COLOR_TWEEN, { Color = color }):Play()
	TweenService:Create(badge.fill, COLOR_TWEEN, { BackgroundColor3 = color }):Play()
	badge.keyLabel.TextColor3 = if mode == "active" then activeColor else keyColor
	badge.nameLabel.TextColor3 = if mode == "cooldown" then Colors.Muted else Colors.White
	if mode == "active" or mode == "boost" then
		UiTheme.pop(badge.scale, 1.12)
	end
end

local lastSpeed = -1
local lastMomFrac = -1
local lastFuelFrac = -1
local lastPct = -1
local lastJetAccent: Color3? = nil
local lastSpeedAccent: Color3? = nil
local lastBurstReady = false
local lastRegenMode = ""
local lastMoveState = ""
local lastFxLevel = -1
local lastFxColor: Color3? = nil

local function setJetAccent(accent: Color3)
	if lastJetAccent == accent then
		return
	end
	lastJetAccent = accent
	local parts: { Frame } = { jetTopAccent, regenTopAccent }
	for _, b in jetBrackets do
		table.insert(parts, b)
	end
	for _, t in jetTicks do
		table.insert(parts, t)
	end
	UiTheme.tint(accent, jetBorder, parts, 0.12)
	TweenService:Create(regenBorder, COLOR_TWEEN, { Color = accent }):Play()
	for _, f in segFills do
		TweenService:Create(f, COLOR_TWEEN, { BackgroundColor3 = accent }):Play()
	end
	TweenService:Create(regenFill, COLOR_TWEEN, { BackgroundColor3 = accent }):Play()
	regenGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Colors.White),
		ColorSequenceKeypoint.new(0.45, accent),
		ColorSequenceKeypoint.new(1, Colors.NavyTop),
	})
end

local function setSpeedAccent(accent: Color3)
	if lastSpeedAccent == accent then
		return
	end
	lastSpeedAccent = accent
	local parts: { Frame } = { speedTopAccent, momFill }
	for _, b in speedBrackets do
		table.insert(parts, b)
	end
	for _, t in speedTicks do
		table.insert(parts, t)
	end
	UiTheme.tint(accent, speedBorder, parts, 0.12)
	statePill.TextColor3 = accent
end

local render = RunService.PreRender:Connect(function()
	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local alive = hrp ~= nil and hrp:IsA("BasePart") and humanoid ~= nil and humanoid.Health > 0
	rootContainer.Visible = alive
	fxGui.Enabled = alive
	if not alive or not hrp or not hrp:IsA("BasePart") or not humanoid then
		return
	end

	local now = time()
	local rawState = hrp:GetAttribute("MoveState")
	local state = if typeof(rawState) == "string" then rawState else "Idle"
	local rawFuel = hrp:GetAttribute("MoveFuel")
	local fuel = math.clamp(
		if typeof(rawFuel) == "number" then rawFuel else config.FuelCapacity,
		0,
		config.FuelCapacity
	)
	local fuelFrac = fuel / config.FuelCapacity
	local wasGrounded = hrp:GetAttribute("MoveWasGrounded") == true
	local rawJetReadyAt = hrp:GetAttribute("MoveJetReadyAt")
	local jetReadyAt = if typeof(rawJetReadyAt) == "number" then rawJetReadyAt else 0
	local boostSpent = humanoid:GetAttribute("MoveBoostSpent") == true
	local rawSlideReadyAt = hrp:GetAttribute("MoveSlideReadyAt")
	local slideReadyAt = if typeof(rawSlideReadyAt) == "number" then rawSlideReadyAt else 0
	local rawWallCount = hrp:GetAttribute("MoveWallCount")
	local wallCount = if typeof(rawWallCount) == "number" then rawWallCount else 0
	local rawWallReadyAt = hrp:GetAttribute("MoveWallReadyAt")
	local wallReadyAt = if typeof(rawWallReadyAt) == "number" then rawWallReadyAt else 0

	local vel = hrp.AssemblyLinearVelocity
	local planarSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local speedInt = math.floor(planarSpeed + 0.5)
	if speedInt ~= lastSpeed then
		speedNumber.Text = tostring(speedInt)
		lastSpeed = speedInt
	end

	local momFrac = math.clamp(planarSpeed / config.SlideMaxSpeed, 0, 1)
	if math.abs(momFrac - lastMomFrac) > 0.005 then
		TweenService:Create(momFill, BAR_TWEEN, { Size = UDim2.fromScale(momFrac, 1) }):Play()
		lastMomFrac = momFrac
	end

	local sliding = state == "Slide"
	local walling = state == "WallRun" or state == "WallJump"
	local jetting = state == "Jetpack"
	local lowFuel = fuelFrac <= LOW_FUEL
	local jetCooling = now < jetReadyAt
	local burstReady = not boostSpent and fuel > 0 and not jetCooling
	local regenerating = wasGrounded and fuelFrac < 0.995

	-- Pop animations on state transitions.
	if state ~= lastMoveState then
		if sliding then
			UiTheme.pop(speedScale, 1.09)
		elseif walling then
			UiTheme.pop(speedScale, 1.06)
		elseif jetting then
			UiTheme.pop(jetScale, 1.06)
		end
		lastMoveState = state
	end
	if burstReady and not lastBurstReady then
		UiTheme.pop(burstScale, 1.15)
	end
	lastBurstReady = burstReady

	-- Dynamic colors.
	local speedAccent = if sliding
		then Colors.Lime
		elseif jetting and burstReady then Colors.Orange
		elseif walling then Colors.Lime
		elseif planarSpeed >= config.SprintSpeed then Colors.CyanSoft
		else Colors.Cyan
	setSpeedAccent(speedAccent)
	statePill.Text = if sliding
		then "SLIDE BOOST"
		elseif state == "WallRun" then "WALL RUN"
		elseif state == "WallJump" then "WALL JUMP"
		elseif state == "Mantle" then "MANTLE"
		elseif jetting then "JETPACK"
		elseif state == "Sprint" then "SPRINT"
		elseif state == "Airborne" then "AIRBORNE"
		else "READY"

	local jetAccent = if lowFuel or jetCooling
		then Colors.Coral
		elseif burstReady then Colors.Orange
		elseif regenerating then Colors.Lime
		else Colors.Cyan
	setJetAccent(jetAccent)

	-- Burst Ready badge.
	burstLabel.Text = if jetCooling
		then "COOLING"
		elseif lowFuel then "LOW FUEL"
		elseif burstReady then "BURST READY"
		else "CHARGING"
	local burstColor = if jetCooling or lowFuel
		then Colors.Coral
		elseif burstReady then Colors.Orange
		else Colors.Muted
	burstLabel.TextColor3 = burstColor
	burstBorder.Color = burstColor
	burstBorder.Transparency = if burstReady then 0.05 else 0.45

	-- Vertical meter header.
	local regenMode = if lowFuel then "LOW" elseif regenerating then "REGEN" else "FUEL"
	if regenMode ~= lastRegenMode then
		regenHeader.Text = regenMode
		regenHeader.TextColor3 = if regenMode == "LOW"
			then Colors.Coral
			elseif regenMode == "REGEN" then Colors.Lime
			else Colors.White
		lastRegenMode = regenMode
	end

	-- Fuel bar segments + vertical meter fill.
	if math.abs(fuelFrac - lastFuelFrac) > 0.002 then
		for i, fill in segFills do
			local v = math.clamp(fuelFrac * SEGMENTS - (i - 1), 0, 1)
			if math.abs(v - segValues[i]) > 0.01 then
				fill.Visible = v > 0.02
				TweenService:Create(fill, BAR_TWEEN, { Size = UDim2.fromScale(v, 0.86) }):Play()
				segValues[i] = v
			end
		end
		TweenService:Create(regenFill, BAR_TWEEN, { Size = UDim2.fromScale(1, fuelFrac) }):Play()
		lastFuelFrac = fuelFrac
	end

	local pct = math.floor(fuelFrac * 100 + 0.5)
	if pct ~= lastPct then
		fuelPctLabel.Text = tostring(pct) .. "%"
		fuelPctLabel.TextColor3 = if lowFuel then Colors.Coral else Colors.White
		lastPct = pct
	end

	-- Keybind / Cooldown badges.
	local slideRem = slideReadyAt - now
	if sliding then
		updateBadge(slideBadge, "active", 1, Colors.Lime)
	elseif slideRem > 0 then
		updateBadge(slideBadge, "cooldown", 1 - slideRem / math.max(config.SlideCooldown, 0.01), Colors.Coral)
	else
		updateBadge(slideBadge, "ready", 1, Colors.Cyan)
	end

	if state == "Sprint" then
		updateBadge(sprintBadge, "active", 1, Colors.Lime)
	else
		updateBadge(sprintBadge, "ready", 1, Colors.Cyan)
	end

	local wallRem = wallReadyAt - now
	local wallChargesLeft = math.max(0, config.MaxWallJumps - wallCount)
	if walling then
		updateBadge(wallBadge, "active", wallChargesLeft / math.max(config.MaxWallJumps, 1), Colors.Lime)
	elseif wallRem > 0 then
		updateBadge(wallBadge, "cooldown", 1 - wallRem / math.max(config.WallCooldown, 0.01), Colors.Coral)
	elseif wallChargesLeft <= 0 then
		updateBadge(wallBadge, "cooldown", 0.08, Colors.Coral)
	else
		updateBadge(wallBadge, "ready", wallChargesLeft / math.max(config.MaxWallJumps, 1), Colors.Cyan)
	end

	-- Screen-edge speed-lines / glow overlay.
	local fxLevel = if UiTheme.reducedMotion()
		then 0
		else math.clamp((planarSpeed - SPEED_LINE_START) / (SPEED_LINE_FULL - SPEED_LINE_START), 0, 1)
	local fxColor = if sliding then Colors.Lime else Colors.Cyan
	if math.abs(fxLevel - lastFxLevel) > 0.02 or fxColor ~= lastFxColor then
		lastFxLevel = fxLevel
		lastFxColor = fxColor
		local glowTrans = 1 - fxLevel * 0.42
		for _, glow in edgeGlows do
			glow.BackgroundColor3 = fxColor
			glow.BackgroundTransparency = glowTrans
		end
		for _, s in speedStreaks do
			s.frame.BackgroundColor3 = if sliding then Colors.Lime else Colors.CyanSoft
			s.frame.BackgroundTransparency = 1 - fxLevel * s.baseAlpha
		end
	end
end)

local resizeConn = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutHud)
local inputConn = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layoutHud)

script.Destroying:Connect(function()
	render:Disconnect()
	resizeConn:Disconnect()
	inputConn:Disconnect()
	gui:Destroy()
	fxGui:Destroy()
end)

layoutHud()
