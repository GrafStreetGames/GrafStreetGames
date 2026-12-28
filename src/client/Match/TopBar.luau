--!strict
-- The slim bar: your score, A, B and C, their score, the clock. Also the capture bar while you stand in a zone.
-- An objective is never told apart by colour alone: held is filled, neutral is an outline, contested is split
-- and pulses, and your team's objectives carry a notch underneath. A closed one is small, faint and unframed.
-- Shortly before the open points change, a quiet line under the bar names the next ones.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Match).TopBar
local Layout = require(ReplicatedStorage.Shared.Config.Maps.Current).Match
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Style = require(script.Parent.Style)
local UiTheme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer

local TopBar = {}

type Badge = { name: string, box: Frame, half: Frame, stroke: UIStroke, letter: TextLabel, notch: Frame }

-- `tapped` runs when the bar is clicked or touched.
function TopBar.new(state: Folder, tapped: () -> ())
	local gui = Style.gui("MatchTopBar", 2)
	local bar = Style.box(gui, "Bar", 360, Config.height)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	bar.BackgroundTransparency = 1
	local band = Style.box(bar, "Match", 360, 40, Style.ink)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.18),
		NumberSequenceKeypoint.new(0.82, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = band
	local scale = Style.scaled(bar)

	local clock = Style.text(bar, "Clock", 14, true)
	clock.TextColor3 = Style.white
	Style.at(clock, 0, 11)
	local function score(x: number, name: string): (TextLabel, TextLabel)
		local value = Style.text(bar, name, 25, true)
		value.Size = UDim2.fromOffset(90, 26)
		Style.at(value, x, 6)
		local who = Style.text(bar, name .. "Team", 10)
		who.Size = UDim2.fromOffset(90, 12)
		who.TextColor3 = Style.muted
		Style.at(who, x, 44)
		return value, who
	end
	local mine, mineName = score(12, "Mine")
	local theirs, theirsName = score(258, "Theirs")

	local badges: { Badge } = {}
	-- The badges sit in a row round the middle of the bar, however many zones the map has.
	for index, zone in Layout.Zones do
		local x = 180 + (index - (#Layout.Zones + 1) / 2) * 32
		local box = Style.box(bar, zone.name, 21, 21, Style.ink)
		Style.at(box, x, 46, 0.5, 0.5)
		box.ClipsDescendants = true
		local half = Style.box(box, "Half", 11, 21, Style.white)
		local letter = Style.text(box, "Letter", 13, true)
		letter.Size = UDim2.fromScale(1, 1)
		letter.Text = zone.name
		letter.ZIndex = 2
		local notch = Style.box(bar, zone.name .. "Notch", 14, 3, Style.cyan)
		Style.at(notch, x, 59, 0.5, 0)
		table.insert(badges, {
			name = zone.name,
			box = box,
			half = half,
			stroke = Style.edge(box, Style.cyan, 1.8),
			letter = letter,
			notch = notch,
		})
	end

	local tap = Instance.new("TextButton")
	tap.Size = UDim2.fromScale(1, 1)
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Selectable = false
	tap.ZIndex = 3
	tap.Parent = bar
	tap.Activated:Connect(function()
		tapped()
	end)

	local below = Style.box(gui, "Below", 268, 36)
	below.AnchorPoint = Vector2.new(0.5, 0)
	Style.edge(below, Style.cyan, 1.5)
	local belowScale = Style.scaled(below)
	local notice = Style.text(below, "Notice", 12, true)
	Style.at(notice, 0, 3)
	local track = Style.box(below, "Track", 244, 7, UiTheme.Colors.Track)
	UiTheme.corner(track, 3)
	Style.at(track, 12, 23)
	local fill = Style.box(track, "Fill", 0, 7, Style.cyan)
	UiTheme.corner(fill, 3)

	local nextBox = Style.box(gui, "Next", 196, 20, Style.ink)
	nextBox.AnchorPoint = Vector2.new(0.5, 0)
	nextBox.BackgroundTransparency = Style.inkFade
	nextBox.Visible = false
	local nextScale = Style.scaled(nextBox)
	local nextText = Style.text(nextBox, "Text", 12, true)
	nextText.Size = UDim2.fromScale(1, 1)
	nextText.TextColor3 = Style.white

	local moved, movedUntil = "", 0

	local function objectiveLine(mySide: string): boolean
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return false
		end
		for _, zone in Layout.Zones do
			local child = state:FindFirstChild(zone.name)
			if child and MatchRules.inZone(root.Position, zone) then
				if child:GetAttribute("Open") == false then
					notice.Text = `{zone.name}  -  CLOSED`
					track.Visible = false
					return true
				end
				local owner = child:GetAttribute("Owner")
				local progress = (child:GetAttribute("Progress") :: number?) or 0
				local towards = if progress > 0 then "North" else "South"
				notice.Text = if state:GetAttribute("Phase") ~= "Live"
					then `{zone.name}  -  CAPTURE STARTS WITH THE MATCH`
					elseif child:GetAttribute("Contested") then `{zone.name}  -  CONTESTED`
					elseif
						character and character:FindFirstChildOfClass("ForceField")
					then `{zone.name}  -  PROTECTED, NOT COUNTING`
					elseif owner == mySide and math.abs(progress) >= 1 then `{zone.name}  -  HELD`
					elseif
						owner == mySide or (owner == "" and (progress == 0 or towards == mySide))
					then `{zone.name}  -  CAPTURING`
					elseif owner == "" then `{zone.name}  -  CLEARING`
					else `{zone.name}  -  NEUTRALISING`
				track.Visible = true
				fill.Size = UDim2.fromOffset(244 * math.abs(progress), 7)
				fill.BackgroundColor3 = Style.color(towards)
				return true
			end
		end
		return false
	end

	local api = {}

	function api.moved(side: string)
		moved, movedUntil = `TEAMS BALANCED  -  YOU ARE NOW {Style.teamName(side)}`, os.clock() + 6
	end

	function api.update(viewport: Vector2)
		local size = Style.scale(viewport)
		scale.Scale = size
		belowScale.Scale = size
		local top = Style.barY(viewport)
		bar.Position = UDim2.new(0.5, 0, 0, top)
		below.Position = UDim2.new(0.5, 0, 0, top + 4 + Config.height * size)

		local mySide = Style.side(player)
		local ours, enemy = Style.order(mySide)
		mine.Text = tostring(state:GetAttribute(`Score{ours}`) or 0)
		theirs.Text = tostring(state:GetAttribute(`Score{enemy}`) or 0)
		mine.TextColor3 = Style.color(ours)
		theirs.TextColor3 = Style.color(enemy)
		mineName.Text = if mySide == "" then "" else Style.teamName(ours) .. "  •"
		theirsName.Text = Style.teamName(enemy)

		local phase = state:GetAttribute("Phase")
		local ends = (state:GetAttribute("PhaseEndsAt") :: number?) or 0
		local left = math.max(0, math.ceil(ends - Workspace:GetServerTimeNow()))
		local time = string.format("%d:%02d", left // 60, left % 60)
		clock.Text = if phase == "Warmup"
			then `WARM-UP  {time}`
			elseif phase == "End" then "MATCH OVER"
			else `{time}   TO {state:GetAttribute("Target")}`

		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 8)
		for _, badge in badges do
			local child = state:FindFirstChild(badge.name)
			local owner = child and child:GetAttribute("Owner")
			local closed = child ~= nil and child:GetAttribute("Open") == false
			local contested = child ~= nil and child:GetAttribute("Contested") == true
			local held = owner == "North" or owner == "South"
			badge.box.BackgroundColor3 = if held then Style.color(owner) else Style.ink
			badge.box.BackgroundTransparency = if held then 0 else Style.inkFade
			badge.stroke.Color = if held then Style.color(owner) else Style.muted
			badge.stroke.Transparency = if contested then pulse * 0.7 else 0.65
			badge.letter.TextColor3 = Style.white
			badge.half.Visible = contested
			if contested then
				badge.box.BackgroundColor3 = Style.color(ours)
				badge.box.BackgroundTransparency = 0
				badge.half.Position = UDim2.fromOffset(11, 0)
				badge.half.BackgroundColor3 = Style.color(enemy)
				badge.half.BackgroundTransparency = pulse * 0.5
			end
			badge.notch.Visible = owner == mySide and mySide ~= ""
			badge.box.Size = if closed then UDim2.fromOffset(15, 15) else UDim2.fromOffset(21, 21)
			badge.stroke.Enabled = not closed
			badge.letter.TextColor3 = if closed then Style.muted else Style.white
			badge.letter.TextTransparency = if closed then 0.45 else 0
			badge.letter.TextStrokeTransparency = if closed then 1 else 0.5
			if closed then
				badge.box.BackgroundTransparency = 0.7
			end
		end

		if os.clock() < movedUntil then
			notice.Text = moved
			track.Visible = false
			below.Visible = true
		else
			below.Visible = phase ~= "End" and objectiveLine(mySide)
		end

		local upcoming = state:GetAttribute("NextOpen")
		nextBox.Visible = phase == "Live" and type(upcoming) == "string" and upcoming ~= ""
		if nextBox.Visible then
			local seconds = (state:GetAttribute("NextIn") :: number?) or 0
			nextText.Text = `NEXT  {(upcoming :: string):gsub(" ", "  ")}  IN {seconds}`
			nextScale.Scale = size
			nextBox.Position =
				UDim2.new(0.5, 0, 0, top + 4 + (Config.height + if below.Visible then 40 else 0) * size)
		end
	end

	return api
end

return TopBar
