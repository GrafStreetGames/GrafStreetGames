--!strict
-- Shared HUD typography and surfaces.
-- Never use glowing violet (hue 245-310); violet is reserved for portals.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local UiTheme = {}

UiTheme.Colors = table.freeze({
	Navy = Color3.fromRGB(22, 26, 32),
	NavyTop = Color3.fromRGB(36, 42, 50),
	NavyDeep = Color3.fromRGB(15, 18, 23),
	NavyPanel = Color3.fromRGB(39, 45, 53),
	Track = Color3.fromRGB(18, 21, 26),
	Cyan = Color3.fromRGB(144, 207, 255),
	CyanSoft = Color3.fromRGB(198, 228, 255),
	Lime = Color3.fromRGB(145, 233, 188),
	Orange = Color3.fromRGB(255, 193, 87),
	Coral = Color3.fromRGB(255, 94, 80),
	White = Color3.fromRGB(255, 253, 246),
	Muted = Color3.fromRGB(204, 211, 220),
	Ink = Color3.fromRGB(7, 10, 15),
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

-- Use quiet edges so selected controls stand out.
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
	local border =
		UiTheme.stroke(frame, accent or UiTheme.Colors.Cyan, math.min(strokeThickness or 1, 1), 0.74)
	return border
end

function UiTheme.hudScale(viewport: Vector2): number
	return math.min(viewport.X / 795, math.clamp(viewport.Y / 860, 0.78, 1.4))
end

function UiTheme.inLoadout(): boolean
	local gui = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local menu = gui and gui:FindFirstChild("LoadoutMenu")
	return menu ~= nil and menu:IsA("ScreenGui") and menu.Enabled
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
