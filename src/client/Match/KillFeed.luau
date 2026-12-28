--!strict
-- Who took out whom, top right. Your own rows have an edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local Style = require(script.Parent.Style)

local KillFeed = {}

function KillFeed.new()
	local gui = Style.gui("MatchFeed", 3)
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(1, 0)
	list.Position = UDim2.new(1, -12, 0, 78)
	list.Size = UDim2.fromOffset(330, 150)
	list.Parent = gui
	local scale = Style.scaled(list)
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = list

	local rows: { { frame: Frame, ends: number } } = {}
	local order = 0

	local api = {}

	local function who(id: number?, name: string?, side: unknown): (string, Color3)
		if not id then
			return "", Style.white
		end
		return name or "PLAYER", Style.color(side)
	end

	function api.add(message: any)
		local mine = Players.LocalPlayer.UserId
		local killer, killerColour = who(message.killer, message.killerName, message.killerSide)
		local victim, victimColour = who(message.victim, message.victimName, message.victimSide)
		local how = if message.kind == "shot"
			then string.upper(message.weapon or "SHOT") .. (if message.head then " HEADSHOT" else "")
			elseif message.kind == "left" then "LEFT"
			elseif message.kind == "bot" then message.killerName or "BOT"
			elseif message.killer then "PUSHED"
			else "FELL"
		order += 1
		local frame = Style.box(list, "Row", 330, 24)
		frame.LayoutOrder = order
		local mineInvolved = message.killer == mine or message.victim == mine
		Style.edge(frame, if mineInvolved then Style.cyan else nil, if mineInvolved then 1.8 else 1)
		local accent = Style.box(
			frame,
			"Accent",
			3,
			24,
			if message.killer == mine
				then Style.lime
				elseif message.victim == mine then Style.coral
				else killerColour
		)
		Style.at(accent, 0, 0)
		local function cell(
			text: string,
			x: number,
			width: number,
			colour: Color3,
			align: Enum.TextXAlignment
		)
			local label = Style.text(frame, "Cell", 12)
			label.Size = UDim2.fromOffset(width, 24)
			Style.at(label, x, 0)
			label.TextXAlignment = align
			label.TextColor3 = colour
			label.Text = text
		end
		cell(killer, 8, 96, killerColour, Enum.TextXAlignment.Right)
		cell(how, 108, 130, Style.muted, Enum.TextXAlignment.Center)
		cell(victim, 242, 82, victimColour, Enum.TextXAlignment.Left)
		table.insert(rows, { frame = frame, ends = os.clock() + Config.Feed.seconds })
		while #rows > Config.Feed.rows do
			(table.remove(rows, 1) :: any).frame:Destroy()
		end
	end

	function api.clear()
		for _, row in rows do
			row.frame:Destroy()
		end
		table.clear(rows)
	end

	function api.update(viewport: Vector2)
		-- On a narrow screen the feed sits under the top bar, smaller.
		local size = math.min(Style.scale(viewport), viewport.X / 700)
		scale.Scale = math.max(size, 0.6)
		list.Position = UDim2.new(1, -12, 0, 78 + Style.barOffset(viewport))
		while rows[1] and os.clock() >= rows[1].ends do
			(table.remove(rows, 1) :: any).frame:Destroy()
		end
	end

	return api
end

return KillFeed
