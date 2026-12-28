--!strict
-- Both teams with kills, deaths and captures. It is also the end screen, with the winner on top.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Style = require(script.Parent.Style)
local UiTheme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer

local Scoreboard = {}

local WIDTH, COLUMN, ROW = 620, 300, 20

type Row = { frame: Frame, cells: { TextLabel } }

function Scoreboard.new(state: Folder)
	local gui = Style.gui("MatchScoreboard", 20)
	local board = Style.box(gui, "Board", WIDTH, 96 + Config.TeamSize * ROW)
	-- Hung from the bottom, so that it stays clear of the top bar on a small screen.
	board.AnchorPoint = Vector2.new(0.5, 1)
	board.Position = UDim2.new(0.5, 0, 1, -8)
	board.Visible = false
	Style.edge(board, Style.cyan, 2)
	UiTheme.brackets(board, Style.cyan, 10, 2, 4)
	UiTheme.topBar(board, Style.cyan, 2)
	local scale = Style.scaled(board)
	local title = Style.text(board, "Title", 25, true)
	Style.at(title, 0, 8)
	local under = Style.text(board, "Under", 12, true)
	under.TextColor3 = Style.cyan
	Style.at(under, 0, 38)

	local function row(x: number, y: number): Row
		local frame = Style.box(board, "Row", COLUMN, ROW - 1)
		Style.at(frame, x, y)
		local cells = {}
		for index, place in { { 6, 150 }, { 160, 40 }, { 204, 40 }, { 248, 48 } } do
			local label = Style.text(frame, "Cell", 12)
			label.Size = UDim2.fromOffset(place[2], ROW - 1)
			Style.at(label, place[1], 0)
			label.TextXAlignment = if index == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
			table.insert(cells, label)
		end
		return { frame = frame, cells = cells }
	end

	local columns: { { side: string, head: Row, rows: { Row } } } = {}
	for index, side in { "North", "South" } do
		local x = 6 + (index - 1) * (COLUMN + 8)
		local head = row(x, 62)
		for cell, text in { Style.teamName(side), "K", "D", "CAP" } do
			head.cells[cell].Text = text
			head.cells[cell].TextColor3 = Style.color(side)
		end
		local rows = {}
		for line = 1, Config.TeamSize do
			table.insert(rows, row(x, 64 + line * ROW))
		end
		table.insert(columns, { side = side, head = head, rows = rows })
	end

	local nextFill = 0

	local function number(of: Player, name: string): number
		return (of:GetAttribute(name) :: number?) or 0
	end

	local function fill()
		local left = Style.order(Style.side(player))
		for _, column in columns do
			local x = if column.side == left then 6 else 14 + COLUMN
			column.head.frame.Position = UDim2.fromOffset(x, 62)
			for line, entry in column.rows do
				entry.frame.Position = UDim2.fromOffset(x, 64 + line * ROW)
			end
			local members: { Player } = {}
			for _, other in Players:GetPlayers() do
				if Style.side(other) == column.side then
					table.insert(members, other)
				end
			end
			table.sort(members, function(a: Player, b: Player)
				local first = number(a, "MatchKills") + number(a, "MatchCaptures")
				local second = number(b, "MatchKills") + number(b, "MatchCaptures")
				return if first == second then a.UserId < b.UserId else first > second
			end)
			for line, entry in column.rows do
				local member = members[line]
				entry.frame.Visible = member ~= nil
				if member then
					entry.cells[1].Text = member.DisplayName
					entry.cells[2].Text = tostring(number(member, "MatchKills"))
					entry.cells[3].Text = tostring(number(member, "MatchDeaths"))
					entry.cells[4].Text = tostring(number(member, "MatchCaptures"))
					entry.frame.BackgroundColor3 = if member == player
						then UiTheme.Colors.NavyPanel
						else Style.ink
					entry.frame.BackgroundTransparency = if member == player then 0.08 else 0.42
					entry.cells[1].TextColor3 = if member == player then Style.cyan else Style.white
				end
			end
		end
	end

	local api = {}

	function api.update(viewport: Vector2, held: boolean)
		local ended = state:GetAttribute("Phase") == "End"
		local visible = held or ended
		if visible and (not board.Visible or os.clock() >= nextFill) then
			nextFill = os.clock() + 0.25
			fill()
		end
		board.Visible = visible
		if not visible then
			return
		end
		-- The gui is smaller than the screen by Roblox's own bar, so measure the gui.
		local area = gui.AbsoluteSize
		local clear = Style.barY(viewport) + Config.TopBar.height * Style.scale(viewport) + 4
		local size, bottom = MatchRules.placeBoard(area.X, area.Y, WIDTH, board.Size.Y.Offset, clear)
		scale.Scale = size
		board.Position = UDim2.new(0.5, 0, 1, -bottom)
		local ours, enemy = Style.order(Style.side(player))
		local score = `{state:GetAttribute(`Score{ours}`) or 0}  :  {state:GetAttribute(`Score{enemy}`) or 0}`
		if ended then
			local winner = state:GetAttribute("Winner")
			local mine = Style.side(player)
			title.Text = if winner == "Draw"
				then "DRAW"
				else `{Style.teamName(winner)} WINS  -  {if winner == mine then "VICTORY" else "DEFEAT"}`
			title.TextColor3 = Style.color(winner)
			local ends = (state:GetAttribute("PhaseEndsAt") :: number?) or 0
			local left = math.max(0, math.ceil(ends - Workspace:GetServerTimeNow()))
			under.Text = `{score}      NEXT MATCH IN {left}`
		else
			title.Text = score
			title.TextColor3 = Style.white
			under.Text = "SCOREBOARD"
		end
	end

	return api
end

return Scoreboard
