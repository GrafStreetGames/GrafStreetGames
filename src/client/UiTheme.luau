--!strict
-- Shared arcade sci-fi UI palette, fonts, panel builders, and animation helpers.
-- Visual language: translucent dark navy panels with subtle vertical depth,
-- crisp cyan borders, angled accent ticks, and dynamic state colors.
-- Never use glowing violet (hue 245-310); violet is reserved for portals.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local UiTheme = {}

UiTheme.Colors = table.freeze({
	Navy = Color3.fromRGB(16, 27, 51), -- #101B33
	NavyTop = Color3.fromRGB(24, 41, 74), -- #18294A
	NavyDeep = Color3.fromRGB(9, 16, 32), -- #091020
	NavyPanel = Color3.fromRGB(22, 36, 66), -- #162442
	Track = Color3.fromRGB(10, 20, 38), -- #0A1426
	Cyan = Color3.fromRGB(0, 229, 255), -- #00E5FF
	CyanSoft = Color3.fromRGB(115, 242, 255), -- #73F2FF
	Lime = Color3.fromRGB(168, 255, 0), -- #A8FF00
	Orange = Color3.fromRGB(255, 158, 0), -- #FF9E00
	Coral = Color3.fromRGB(255, 59, 92), -- #FF3B5C
	White = Color3.fromRGB(240, 248, 255), -- #F0F8FF
	Muted = Color3.fromRGB(143, 170, 200), -- #8FAAC8
	Ink = Color3.fromRGB(6, 11, 22), -- #060B16
})

UiTheme.Fonts = table.freeze({
	Header = Enum.Font.GothamBlack,
	Label = Enum.Font.GothamBold,
})

UiTheme.PanelTransparency = 0.16

local COLOR_TWEEN = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP_UP_TWEEN = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP_DOWN_TWEEN = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

function UiTheme.corner(parent: Instance, px: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or 5)
	c.Parent = parent
	return c
end

function UiTheme.gradient(
	parent: Instance,
	topColor: Color3?,
	bottomColor: Color3?,
	rotation: number?
): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor or UiTheme.Colors.NavyTop),
		ColorSequenceKeypoint.new(1, bottomColor or UiTheme.Colors.NavyDeep),
	})
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

function UiTheme.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UiTheme.Colors.Cyan
	s.Thickness = thickness or 1.5
	s.Transparency = if transparency ~= nil then transparency else 0.15
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UiTheme.aspect(parent: Instance, ratio: number): UIAspectRatioConstraint
	local constraint = Instance.new("UIAspectRatioConstraint")
	constraint.AspectRatio = ratio
	constraint.Parent = parent
	return constraint
end

function UiTheme.textConstraint(
	label: TextLabel | TextButton,
	minSize: number,
	maxSize: number
): UITextSizeConstraint
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minSize
	constraint.MaxTextSize = maxSize
	constraint.Parent = label
	return constraint
end

-- Creates a styled dark navy panel with subtle depth gradient and crisp cyan border.
function UiTheme.stylePanel(
	frame: GuiObject,
	accent: Color3?,
	transparency: number?,
	radius: number?,
	strokeThickness: number?
): UIStroke
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = UiTheme.Colors.Navy
	frame.BackgroundTransparency = if transparency ~= nil then transparency else UiTheme.PanelTransparency
	UiTheme.corner(frame, radius or 5)
	-- UIGradient also multiplies glyph colors on text buttons and labels.
	if frame:IsA("Frame") then
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		UiTheme.gradient(frame, UiTheme.Colors.NavyTop, UiTheme.Colors.NavyDeep, 90)
	end
	local border = UiTheme.stroke(frame, accent or UiTheme.Colors.Cyan, strokeThickness or 1.5, 0.15)
	return border
end

-- Adds crisp L-shaped sci-fi corner brackets inside a panel using Scale-relative sizing.
function UiTheme.brackets(
	parent: Instance,
	color: Color3?,
	armPx: number?,
	thickPx: number?,
	insetPx: number?
): { Frame }
	local col = color or UiTheme.Colors.Cyan
	local arm = armPx or 8
	local thick = thickPx or 2
	local inset = insetPx or 3
	local bars: { Frame } = {}
	local corners = {
		{ ax = 0, ay = 0, sx = 1, sy = 1 },
		{ ax = 1, ay = 0, sx = -1, sy = 1 },
		{ ax = 0, ay = 1, sx = 1, sy = -1 },
		{ ax = 1, ay = 1, sx = -1, sy = -1 },
	}
	for _, cfg in corners do
		local h = Instance.new("Frame")
		h.Name = "BracketH"
		h.AnchorPoint = Vector2.new(cfg.ax, cfg.ay)
		h.Position = UDim2.new(cfg.ax, cfg.sx * inset, cfg.ay, cfg.sy * inset)
		h.Size = UDim2.fromOffset(arm, thick)
		h.BackgroundColor3 = col
		h.BackgroundTransparency = 0.05
		h.BorderSizePixel = 0
		h.ZIndex = 4
		h.Parent = parent
		table.insert(bars, h)

		local v = Instance.new("Frame")
		v.Name = "BracketV"
		v.AnchorPoint = Vector2.new(cfg.ax, cfg.ay)
		v.Position = UDim2.new(cfg.ax, cfg.sx * inset, cfg.ay, cfg.sy * inset)
		v.Size = UDim2.fromOffset(thick, arm)
		v.BackgroundColor3 = col
		v.BackgroundTransparency = 0.05
		v.BorderSizePixel = 0
		v.ZIndex = 4
		v.Parent = parent
		table.insert(bars, v)
	end
	return bars
end

-- Adds a clean strip of angled cyan accent ticks (like the reference panel caps).
function UiTheme.slantTicks(
	parent: Instance,
	count: number,
	color: Color3?,
	width: number?,
	height: number?,
	gap: number?
): { Frame }
	local col = color or UiTheme.Colors.Cyan
	local w = width or 4
	local h = height or 6
	local g = gap or 3
	local strip = Instance.new("Frame")
	strip.Name = "AccentTicks"
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Size = UDim2.fromOffset(count * (w + g), h)
	strip.Parent = parent

	local frames: { Frame } = {}
	for i = 1, count do
		local tick = Instance.new("Frame")
		tick.Name = "Tick" .. tostring(i)
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = col
		tick.BackgroundTransparency = if i == count then 0.35 else 0.05
		tick.Size = UDim2.fromOffset(w, h)
		tick.Position = UDim2.fromOffset((i - 1) * (w + g), 0)
		tick.Rotation = 22
		tick.Parent = strip
		table.insert(frames, tick)
	end
	return frames
end

-- Adds a sharp glowing top accent bar along the top edge of a panel.
function UiTheme.topBar(parent: Instance, color: Color3?, heightPx: number?): Frame
	local bar = Instance.new("Frame")
	bar.Name = "TopAccent"
	bar.AnchorPoint = Vector2.new(0, 0)
	bar.Position = UDim2.fromScale(0, 0)
	bar.Size = UDim2.new(1, 0, 0, heightPx or 2)
	bar.BackgroundColor3 = color or UiTheme.Colors.Cyan
	bar.BackgroundTransparency = 0.05
	bar.BorderSizePixel = 0
	bar.ZIndex = 4
	bar.Parent = parent
	return bar
end

function UiTheme.reducedMotion(): boolean
	return GuiService.ReducedMotionEnabled
end

-- Snappy arcade scale-pop on a UIScale (e.g. entering slide boost or burst ready).
function UiTheme.pop(scaleObj: UIScale, peak: number?)
	if UiTheme.reducedMotion() then
		return
	end
	local target = peak or 1.09
	scaleObj.Scale = 1
	local up = TweenService:Create(scaleObj, POP_UP_TWEEN, { Scale = target })
	up.Completed:Connect(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed then
			TweenService:Create(scaleObj, POP_DOWN_TWEEN, { Scale = 1 }):Play()
		end
	end)
	up:Play()
end

-- Smoothly shifts a panel's border stroke and accent parts to a dynamic state color.
function UiTheme.tint(accent: Color3, stroke: UIStroke?, parts: { Frame }?, strokeTransparency: number?)
	if stroke then
		TweenService:Create(stroke, COLOR_TWEEN, {
			Color = accent,
			Transparency = if strokeTransparency ~= nil then strokeTransparency else 0.15,
		}):Play()
	end
	if parts then
		for _, p in parts do
			TweenService:Create(p, COLOR_TWEEN, { BackgroundColor3 = accent }):Play()
		end
	end
end

return UiTheme
