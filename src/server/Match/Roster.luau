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
-- Names and sides by UserId, kept after a player leaves and over a reset, for the feed.
local known: { [number]: { name: string, side: string } } = {}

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

-- The name and side of someone who is or was in this server.
function Roster.info(userId: number): (string?, string)
	local entry = known[userId]
	if entry then
		return entry.name, entry.side
	end
	return nil, ""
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
	known[player.UserId] = { name = player.DisplayName, side = side }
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

-- A new match: forget leavers, clear the numbers and even out the teams. Returns the players it moved.
function Roster.reset(now: number): { Player }
	local movedAt: { [number]: number } = {}
	for id, record in stats do
		movedAt[id] = record.movedAt
	end
	table.clear(stats)
	for _, player in Players:GetPlayers() do
		local side = Roster.side(player)
		if side ~= "" then
			local record: Stats = {
				side = side,
				kills = 0,
				deaths = 0,
				captures = 0,
				movedAt = movedAt[player.UserId] or -math.huge,
			}
			stats[player.UserId] = record
			show(player, record)
		end
	end
	local moved: { Player } = {}
	while true do
		local larger = TeamRules.needsMove(Roster.counts(), Config.Balance.gap)
		if not larger then
			break
		end
		local candidates: { Player } = {}
		local times: { number } = {}
		for _, player in Players:GetPlayers() do
			if Roster.side(player) == larger then
				table.insert(candidates, player)
				table.insert(times, stats[player.UserId].movedAt)
			end
		end
		local player = candidates[TeamRules.pickMover(times, now, Config.Balance.sameAgain)]
		if not player then
			break
		end
		local record = stats[player.UserId]
		record.movedAt = now
		place(player, record, TeamRules.other(larger))
		table.insert(moved, player)
	end
	return moved
end

return Roster
