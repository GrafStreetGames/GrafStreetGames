--!strict
-- The look of the match HUD: translucent dark navy panels, subtle depth gradient, crisp cyan borders,
-- GothamBlack headers and GothamBold labels.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local UiTheme = require(script.Parent.Parent.UiTheme)

local Style = {}

Style.ink = UiTheme.Colors.Navy
Style.white = UiTheme.Colors.White
Style.muted = UiTheme.Colors.Muted
Style.cyan = UiTheme.Colors.Cyan
Style.lime = UiTheme.Colors.Lime
Style.orange = UiTheme.Colors.Orange
Style.coral = UiTheme.Colors.Coral
Style.inkFade = UiTheme.PanelTransparency

function Style.color(side: unknown): Color3
	if side == "North" then
		return Config.Teams.North.color
	elseif side == "South" then
		return Config.Teams.South.color
	end
	return Style.white
end

function Style.teamName(side: unknown): string
	if side == "North" then
		return string.upper(Config.Teams.North.name)
	elseif side == "South" then
		return string.upper(Config.Teams.South.name)
	end
	return ""
end

function Style.side(player: Player): string
	local team = player.Team
	local side = team and team:GetAttribute("Side")
	return if type(side) == "string" then side else ""
end

-- The one order of the two scores everywhere: your own team first, North before you have one.
function Style.order(mine: string): (string, string)
	if mine == "South" then
		return "South", "North"
	end
	return "North", "South"
end

-- The same formula as the combat HUD.
function Style.scale(viewport: Vector2): number
	return math.min(viewport.X / 370, math.clamp(viewport.Y / 850, 0.82, 1.35))
end

-- The top of the match bar, and how far that is below its usual place.
function Style.barY(viewport: Vector2): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local right = viewport.X / 2 + 180 * Style.scale(viewport) -- half of the 360 wide bar
	return if touch and right > viewport.X - Config.TopBar.corner
		then Config.TopBar.touchY
		else Config.TopBar.y
end

function Style.barOffset(viewport: Vector2): number
	return Style.barY(viewport) - Config.TopBar.y
end

function Style.gui(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function Style.box(parent: Instance, name: string, width: number, height: number, color: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromOffset(width, height)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color or Style.ink
	frame.BackgroundTransparency = if color then 0 else Style.inkFade
	if not color then
		UiTheme.corner(frame, 5)
		UiTheme.gradient(frame, UiTheme.Colors.NavyTop, UiTheme.Colors.NavyDeep, 90)
	end
	frame.Parent = parent
	return frame
end

function Style.edge(frame: GuiObject, color: Color3?, thickness: number?): UIStroke
	return UiTheme.stroke(frame, color or Style.cyan, thickness or 1.5, if color then 0.08 else 0.22)
end

function Style.text(parent: Instance, name: string, size: number, header: boolean?): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 0, size + 4)
	text.Font = if header then UiTheme.Fonts.Header else UiTheme.Fonts.Label
	text.TextSize = size
	text.TextColor3 = Style.white
	text.TextStrokeColor3 = UiTheme.Colors.Ink
	text.TextStrokeTransparency = 0.5
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Text = ""
	text.Parent = parent
	return text
end

function Style.at(object: GuiObject, x: number, y: number, anchorX: number?, anchorY: number?)
	object.AnchorPoint = Vector2.new(anchorX or 0, anchorY or 0)
	object.Position = UDim2.fromOffset(x, y)
end

function Style.scaled(object: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = object
	return scale
end

return Style
