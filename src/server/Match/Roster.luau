--!strict
-- Who is on which team, and each player's numbers for this match. Kept by UserId, so a rejoin gets them back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared.Config.Match)
local TeamRules = require(shared.TeamRules)

export type Stats = { side: string, kills: number, deaths: number, captures: number, movedAt: number }

local Roster = {}

local teams: { [string]: Team } = {}
local stats: { [number]: Stats } = {}
local last = "South"

for side, info in Config.Teams :: { [string]: { name: string, brick: BrickColor } } do
	local team = Instance.new("Team")
	team.Name = info.name
	team.TeamColor = info.brick
	team.AutoAssignable = false
	team:SetAttribute("Side", side)
	team.Parent = Teams
	teams[side] = team
end

function Roster.side(player: Player): string
	local team = player.Team
	local side = team and team:GetAttribute("Side")
	return if type(side) == "string" then side else ""
end

function Roster.counts(): { North: number, South: number }
	local counts = { North = 0, South = 0 }
	for _, player in Players:GetPlayers() do
		local side = Roster.side(player)
		if side == "North" then
			counts.North += 1
		elseif side == "South" then
			counts.South += 1
		end
	end
	return counts
end

local function show(player: Player, record: Stats)
	player:SetAttribute("MatchKills", record.kills)
	player:SetAttribute("MatchDeaths", record.deaths)
	player:SetAttribute("MatchCaptures", record.captures)
end

local function place(player: Player, record: Stats, side: string)
	record.side = side
	player.Neutral = false
	player.Team = teams[side]
end

-- Gives a joining player a team. `scores` breaks a tie.
function Roster.join(player: Player, scores: { North: number, South: number })
	local counts = Roster.counts()
	local record = stats[player.UserId]
	local side: string
	if record and TeamRules.canRejoin(record.side, counts, Config.Balance.gap) then
		side = record.side
	else
		side = TeamRules.pickTeam(counts, scores, last)
		last = side
	end
	if not record then
		record = { side = side, kills = 0, deaths = 0, captures = 0, movedAt = -math.huge }
		stats[player.UserId] = record
	end
	place(player, record, side)
	show(player, record)
end

function Roster.count(player: Player, field: "kills" | "deaths" | "captures")
	local record = stats[player.UserId]
	if record then
		if field == "kills" then
			record.kills += 1
		elseif field == "deaths" then
			record.deaths += 1
		else
			record.captures += 1
		end
		show(player, record)
	end
end

-- Moves a player to the other team, unless that happened to them recently.
function Roster.move(player: Player, now: number): boolean
	local record = stats[player.UserId]
	if not record or now - record.movedAt < Config.Balance.sameAgain then
		return false
	end
	record.movedAt = now
	place(player, record, TeamRules.other(record.side))
	return true
end

-- A new match: forget leavers, clear the numbers and even out the teams.
function Roster.reset()
	table.clear(stats)
	for _, player in Players:GetPlayers() do
		local side = Roster.side(player)
		if side ~= "" then
			local record: Stats = { side = side, kills = 0, deaths = 0, captures = 0, movedAt = -math.huge }
			stats[player.UserId] = record
			show(player, record)
		end
	end
	while true do
		local larger = TeamRules.needsMove(Roster.counts(), Config.Balance.gap)
		if not larger then
			break
		end
		local moved = false
		for _, player in Players:GetPlayers() do
			if Roster.side(player) == larger then
				place(player, stats[player.UserId], TeamRules.other(larger))
				moved = true
				break
			end
		end
		if not moved then
			break
		end
	end
end

return Roster
