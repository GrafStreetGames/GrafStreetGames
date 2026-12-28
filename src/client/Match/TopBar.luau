--!strict
-- The slim bar: your score, A, B and C, their score, the clock. Also the capture bar while you stand in a zone.
-- An objective is never told apart by colour alone: held is filled, neutral is an outline, contested is split
-- and pulses, and your team's objectives carry a notch underneath.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.Maps.Current).Match
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Style = require(script.Parent.Style)
local Config = require(ReplicatedStorage.Shared.Config.Match).TopBar

local player = Players.LocalPlayer

local TopBar = {}

type Badge = { name: string, box: Frame, half: Frame, stroke: UIStroke, letter: TextLabel, notch: Frame }

-- `tapped` runs when the bar is clicked or touched.
function TopBar.new(state: Folder, tapped: () -> ())
	local gui = Style.gui("MatchTopBar", 2)
	local bar = Style.box(gui, "Bar", 360, Config.height)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	Style.edge(bar)
	local scale = Style.scaled(bar)

	local clock = Style.text(bar, "Clock", 13)
	Style.at(clock, 0, 1)
	local function score(x: number, name: string): (TextLabel, TextLabel)
		local value = Style.text(bar, name, 24)
		value.Size = UDim2.fromOffset(90, 26)
		Style.at(value, x, 16)
		local who = Style.text(bar, name .. "Team", 10)
		who.Size = UDim2.fromOffset(90, 12)
		who.TextColor3 = Style.muted
		Style.at(who, x, 42)
		return value, who
	end
	local mine, mineName = score(12, "Mine")
	local theirs, theirsName = score(258, "Theirs")

	local badges: { Badge } = {}
	-- The badges sit round the middle of the bar; more than three stand closer, between the two scores.
	local gap = if #Layout.Zones > 3 then 31 else 40
	for index, zone in Layout.Zones do
		local x = 180 + (index - (#Layout.Zones + 1) / 2) * gap
		local box = Style.box(bar, zone.name, 28, 28)
		Style.at(box, x, 34, 0.5, 0.5)
		box.ClipsDescendants = true
		local half = Style.box(box, "Half", 14, 28, Style.white)
		local letter = Style.text(box, "Letter", 16)
		letter.Size = UDim2.fromScale(1, 1)
		letter.Text = zone.name
		letter.ZIndex = 2
		local notch = Style.box(bar, zone.name .. "Notch", 12, 3, Style.white)
		Style.at(notch, x, 52, 0.5, 0)
		table.insert(badges, {
			name = zone.name,
			box = box,
			half = half,
			stroke = Style.edge(box, Style.white, 2),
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

	local below = Style.box(gui, "Below", 260, 34)
	below.AnchorPoint = Vector2.new(0.5, 0)
	local belowScale = Style.scaled(below)
	local notice = Style.text(below, "Notice", 13)
	Style.at(notice, 0, 2)
	local track = Style.box(below, "Track", 240, 6, Style.muted)
	track.BackgroundTransparency = 0.6
	Style.at(track, 10, 23)
	local fill = Style.box(track, "Fill", 0, 6, Style.white)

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
				fill.Size = UDim2.fromOffset(240 * math.abs(progress), 6)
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
		mineName.Text = if mySide == "" then "" else Style.teamName(ours) .. " (YOU)"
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
			local contested = child ~= nil and child:GetAttribute("Contested") == true
			local held = owner == "North" or owner == "South"
			badge.box.BackgroundColor3 = if held then Style.color(owner) else Style.ink
			badge.box.BackgroundTransparency = if held then 0 else Style.inkFade
			badge.stroke.Color = if held then Style.color(owner) else Style.white
			badge.stroke.Transparency = if contested then pulse * 0.7 else 0
			badge.letter.TextColor3 = Style.white
			badge.half.Visible = contested
			if contested then
				badge.box.BackgroundColor3 = Style.color(ours)
				badge.box.BackgroundTransparency = 0
				badge.half.Position = UDim2.fromOffset(14, 0)
				badge.half.BackgroundColor3 = Style.color(enemy)
				badge.half.BackgroundTransparency = pulse * 0.5
			end
			badge.notch.Visible = owner == mySide and mySide ~= ""
		end

		if os.clock() < movedUntil then
			notice.Text = moved
			track.Visible = false
			below.Visible = true
		else
			below.Visible = phase ~= "End" and objectiveLine(mySide)
		end
	end

	return api
end

return TopBar
