--!strict
-- The rails and readout live on the weapon. The collimated aiming point
-- stays on the camera axis as the housing moves under recoil.
local Display = {}
local cyan = Color3.fromRGB(80, 226, 241)
local pale = Color3.fromRGB(198, 244, 248)

local function line(parent: SurfaceGui, x: number, y: number, w: number, h: number, fade: number)
	local part = Instance.new("Frame")
	part.BorderSizePixel = 0
	part.BackgroundColor3 = cyan
	part.BackgroundTransparency = fade
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromOffset(x, y)
	part.Size = UDim2.fromOffset(w, h)
	part.Parent = parent
end

local function digits(parent: SurfaceGui, x: number, y: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(136, 44)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(x, y)
	label.BackgroundTransparency = 1
	label.TextColor3 = pale
	label.TextStrokeTransparency = 0.42
	label.Font = Enum.Font.Code
	label.TextSize = 38
	label.Text = ""
	label.Parent = parent
	return label
end

function Display.mount(model: Model, sight: Attachment, baseFov: number, zoom: number): TextLabel
	local lens = Instance.new("Part")
	lens.Name = "ProjectionGlass"
	lens.Anchored = true
	lens.CanQuery = false
	lens.CanTouch = false
	lens.CanCollide = false
	lens.CastShadow = false
	lens.Size = Vector3.new(0.49, 0.325, 0.012)
	lens.CFrame = sight.WorldCFrame * CFrame.new(0, 0, -0.373)
	lens.Color = Color3.fromRGB(16, 111, 137)
	lens.Material = Enum.Material.SmoothPlastic
	lens.Transparency = 0.86
	lens.Parent = model
	local panel = Instance.new("SurfaceGui")
	panel.Name = "OpticalDisplay"
	panel.Face = Enum.NormalId.Back
	panel.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	panel.CanvasSize = Vector2.new(960, 640)
	panel.LightInfluence = 0
	panel.Brightness = 2.25
	panel.Parent = lens
	for _, sign in { -1, 1 } do
		local x = 480 + sign * 424
		for _, edge in { -1, 1 } do
			local y = 320 + edge * 269
			line(panel, x - sign * 40, y, 84, 4, 0.1)
			line(panel, x, y - edge * 24, 4, 48, 0.1)
			line(panel, x - sign * 73, y - edge * 12, 21, 3, 0.34)
		end
		for tick = -3, 3 do
			local width = if tick == 0 then 38 elseif tick % 2 == 0 then 22 else 11
			line(panel, x - sign * width / 2, 320 + tick * 32, width, 3, 0.26)
		end
	end
	local angle = math.rad(baseFov / 2)
	digits(panel, 230, 54).Text = string.format("%.1fX", math.tan(angle) / math.tan(angle * zoom))
	return digits(panel, 730, 54)
end
return Display
