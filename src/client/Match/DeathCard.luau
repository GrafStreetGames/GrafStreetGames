--!strict
-- Who got you, with what, from how far, and when you are back. Nothing to press.
--
-- For the team that builds the menu on the death screen, this card is all the match puts there:
--   ScreenGui "MatchDeathCard", DisplayOrder 5, 420 x 72, bottom centre, 16 from the edge.
--   Player:GetAttribute("RespawnAt")   server time of the next spawn, 0 while alive
--   ReplicatedStorage.MatchState:GetAttribute("Phase")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Style = require(script.Parent.Style)
local UiTheme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer

local DeathCard = {}

local function scaleFor(viewport: Vector2): number
	return math.min(Style.scale(viewport), viewport.X / 440)
end

-- How much of the bottom of the screen the card takes while it shows, with a gap. Menus stay above it.
function DeathCard.space(viewport: Vector2): number
	return 16 + 72 * scaleFor(viewport) + 8
end

function DeathCard.new()
	local gui = Style.gui("MatchDeathCard", 5)
	local card = Style.box(gui, "Card", 420, 72)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -16)
	card.Visible = false
	Style.edge(card, Style.coral, 2)
	UiTheme.topBar(card, Style.coral, 2)
	local scale = Style.scaled(card)
	local title = Style.text(card, "Killer", 21, true)
	Style.at(title, 0, 6)
	local detail = Style.text(card, "Detail", 12)
	detail.TextColor3 = Style.muted
	Style.at(detail, 0, 31)
	local countdown = Style.text(card, "Countdown", 13, true)
	countdown.TextColor3 = Style.orange
	Style.at(countdown, 0, 49)

	local api = {}

	-- The feed message about your own death. It can arrive just before or after RespawnAt.
	function api.died(message: any)
		title.TextColor3 = if message.killer then Style.color(message.killerSide) else Style.white
		title.Text = if message.killer
			then message.killerName or "PLAYER"
			elseif message.kind == "self" then "YOU"
			elseif message.kind == "bot" then message.killerName or "BOT"
			else "FELL"
		local parts = {}
		if message.kind == "shot" then
			table.insert(parts, string.upper(message.weapon or "SHOT"))
			if message.distance then
				table.insert(parts, `{math.round(message.distance)} STUDS`)
			end
			if message.head then
				table.insert(parts, "HEADSHOT")
			end
		elseif message.killer then
			table.insert(parts, "PUSHED YOU TO YOUR DEATH")
		end
		detail.Text = table.concat(parts, "   ")
	end

	function api.update(viewport: Vector2)
		scale.Scale = scaleFor(viewport)
		local at = (player:GetAttribute("RespawnAt") :: number?) or 0
		card.Visible = at > 0
		if at > 0 then
			local left = math.max(0, math.ceil(at - Workspace:GetServerTimeNow()))
			countdown.Text = if left > 0 then `NEXT SPAWN IN {left}` else "SPAWNING"
		end
	end

	return api
end

return DeathCard
