--!strict
-- A short cross at the centre of the screen when the simulation refuses a portal, and one line saying why. Greybox UI.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local PortalRegistry = require(game:GetService("ReplicatedStorage").Shared.PortalRegistry)
local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)
local UiTheme = require(script.Parent.Parent.UiTheme)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local RefusedCue = {}

local gui = Instance.new("ScreenGui")
gui.Name = "PortalRefused_greybox"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Enabled = false

local group = Instance.new("CanvasGroup")
group.AnchorPoint = Vector2.new(0.5, 0.5)
group.Position = UDim2.fromScale(0.5, 0.5)
group.Size = UDim2.fromOffset(48, 48)
group.BackgroundTransparency = 1
group.Parent = gui

for _, angle in { 45, -45 } do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.fromScale(0.5, 0.5)
	bar.Size = UDim2.fromOffset(40, 5)
	bar.Rotation = angle
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = UiTheme.Colors.Coral
	UiTheme.corner(bar, 2)
	local outline = Instance.new("UIStroke")
	outline.Color = UiTheme.Colors.Ink
	outline.Parent = bar
	bar.Parent = group
end

local reason = Instance.new("TextLabel")
reason.Name = "Reason"
reason.AnchorPoint = Vector2.new(0.5, 0)
reason.Position = UDim2.new(0.5, 0, 0.5, PortalView.RefusedTextOffset)
reason.Size = UDim2.fromOffset(380, 28)
reason.Font = UiTheme.Fonts.Header
reason.TextSize = 14
reason.TextColor3 = UiTheme.Colors.Coral
reason.TextStrokeColor3 = UiTheme.Colors.Ink
reason.TextStrokeTransparency = 0.3
UiTheme.stylePanel(reason, UiTheme.Colors.Coral, 0.18, 5, 1.5)
reason.Parent = gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local fade = TweenService:Create(
	group,
	TweenInfo.new(PortalView.RefusedTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	{ GroupTransparency = 1 }
)
local seenRoot: BasePart? = nil
local seenAt = 0
local shownCount = 0 -- so only the latest refusal's timer hides the cue

local seenOwn: { [BasePart]: number } = {}

-- Whether one of your own portals has just been placed or moved.
local function hasPlaced(): boolean
	local own: { [BasePart]: number } = {}
	local placed = false
	for _, portal in PortalRegistry.getPlaced() do
		if portal.part:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			local count = (portal.part:GetAttribute("PlacedCount") :: number?) or 0
			own[portal.part] = count
			placed = placed or seenOwn[portal.part] ~= count
		end
	end
	seenOwn = own
	return placed
end

function RefusedCue.update()
	if hasPlaced() then
		gui.Enabled = false
		shownCount += 1
	end
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end
	local at = (portalState(root):GetAttribute("PortalRefusedAt") :: number?) or 0
	if root == seenRoot and at ~= seenAt then
		fade:Cancel()
		group.GroupTransparency = 0
		gui.Enabled = at > seenAt -- a smaller value means the refusal was rolled back
		shownCount += 1
		if gui.Enabled then
			local why = (portalState(root):GetAttribute("PortalRefusedWhy") :: number?) or 0
			reason.Text = PortalView.RefusedText[why] or ""
			fade:Play()
			local count = shownCount
			task.delay(PortalView.RefusedTextTime, function()
				if count == shownCount then
					gui.Enabled = false
				end
			end)
		end
	end
	seenRoot, seenAt = root, at
end

return RefusedCue
