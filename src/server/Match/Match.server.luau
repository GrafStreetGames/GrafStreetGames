--!strict
-- The match, decided here and nowhere else: warm-up, the fight over A, B and C, the end screen, a clean reset.
-- Nothing here is predicted and clients send nothing. It only runs where the city map is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Map = require(shared.Config.Maps.Current).Bounds
local city = Workspace:FindFirstChild(Map.Model)
if not city then
	return
end
Players.CharacterAutoLoads = false

local Config = require(shared.Config.Match)
local Deaths = require(script.Parent.Deaths)
local MatchRules = require(shared.MatchRules)
local Objectives = require(script.Parent.Objectives)
local PortalRegistry = require(shared.PortalRegistry)
local Roster = require(script.Parent.Roster)
local Spawning = require(script.Parent.Spawning)
local State = require(script.Parent.State)
local TeamRules = require(shared.TeamRules)

local phase = "Warmup"
local remaining = Config.Warmup
local matchId = 1
local score = MatchRules.newScore()
local saved = 0
local unbalancedFor = 0

local function publishScore()
	State.set("ScoreNorth", MatchRules.shown(score.north, Config.Score.target))
	State.set("ScoreSouth", MatchRules.shown(score.south, Config.Score.target))
end

local function publishClock()
	local ends = Workspace:GetServerTimeNow() + remaining
	local shown = State.folder:GetAttribute("PhaseEndsAt")
	if type(shown) ~= "number" or math.abs(shown - ends) > 0.5 then
		State.set("PhaseEndsAt", ends)
	end
end

local function begin(name: string, seconds: number)
	phase, remaining = name, seconds
	State.set("Phase", name)
	State.set("PhaseEndsAt", Workspace:GetServerTimeNow() + seconds)
end

local function clearBoard()
	score = MatchRules.newScore()
	saved = 0
	Objectives.reset()
	publishScore()
	State.set("Winner", "")
end

-- All portals, or only that player's.
local function closePortals(of: Player?)
	local container = PortalRegistry.getContainer()
	if container then
		for _, part in container:GetChildren() do
			if not of or part:GetAttribute("OwnerId") == of.UserId then
				part:SetAttribute("Placed", false)
			end
		end
	end
end

-- Everyone back to base with no portals. Reloads are spread out, so a player still waiting can place one more;
-- it closes when their new body arrives.
local function startOver()
	closePortals()
	Spawning.reloadAll(0.05, closePortals)
end

local function reset()
	matchId += 1
	State.set("MatchId", matchId)
	clearBoard()
	for _, player in Roster.reset(time()) do
		State.feed:FireClient(player, { kind = "moved", side = Roster.side(player) })
	end
	unbalancedFor = 0
	begin("Warmup", Config.Warmup)
	startOver()
end

local function onDeath(player: Player, character: Model, left: boolean?)
	local attacker = Deaths.record(player, character, phase == "Live", left)
	if attacker and phase == "Live" and Config.PointsPerKill > 0 then
		local side = Roster.side(attacker)
		if side == "North" then
			score.north += Config.PointsPerKill
		elseif side == "South" then
			score.south += Config.PointsPerKill
		end
		publishScore()
	end
end

-- Teams are evened by moving someone from the larger one as they come back.
local function beforeRespawn(player: Player)
	if unbalancedFor < Config.Balance.after or (phase == "Live" and remaining < Config.Balance.notInLast) then
		return
	end
	local larger = TeamRules.needsMove(Roster.counts(), Config.Balance.gap)
	if larger == Roster.side(player) and Roster.move(player, time()) then
		unbalancedFor = 0
		State.feed:FireClient(player, { kind = "moved", side = Roster.side(player) })
	end
end

local joined: { [Player]: boolean } = {}

local function join(player: Player)
	if joined[player] then
		return
	end
	joined[player] = true
	-- A player is only in the game once their device has loaded it.
	while player.Parent == Players and player.Presence ~= Enum.PlayerPresence.Connected do
		player:GetPropertyChangedSignal("Presence"):Wait()
	end
	if player.Parent ~= Players then
		return
	end
	Roster.join(player, { North = score.north, South = score.south })
	Spawning.add(player)
end

local function leave(player: Player)
	-- Leaving does not dodge a kill. The body is the server's own note of it: player.Character is already nil.
	local character = Spawning.body(player)
	if character then
		Deaths.watch(player, character)
		if Deaths.underFire(player) then
			onDeath(player, character, true)
		end
	end
	Spawning.remove(player)
	Deaths.forget(player)
	joined[player] = nil
end

Spawning.createPads(city)
State.publish(Objectives.names())
State.set("Target", Config.Score.target)
State.set("MatchId", matchId)
clearBoard()
begin("Warmup", Config.Warmup)

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

RunService.PostSimulation:Connect(function(dt: number)
	local count
	count, saved = MatchRules.ticks(saved, dt, Config.Capture.tick, Config.MaxCatchUp)
	local players = #Players:GetPlayers()
	for _ = 1, count do
		local step = Config.Capture.tick
		remaining = math.max(0, remaining - step)
		if phase == "Live" then
			Objectives.turn(Config.Live - remaining, Config.Live)
			Objectives.step(step)
			MatchRules.stepScore(score, Objectives.owners(), step, Config.Score)
			publishScore()
		end
		local larger = TeamRules.needsMove(Roster.counts(), Config.Balance.gap)
		unbalancedFor = if larger then unbalancedFor + step else 0

		local winner = if phase == "Live"
			then MatchRules.winner(score, Config.Score.target, remaining <= 0)
			else nil
		local next = MatchRules.stepPhase(phase, remaining, winner, players, Config.MinPlayers)
		if next == "Live" then
			clearBoard()
			begin("Live", Config.Live)
			if Config.ReloadAtLive then
				-- Warm-up positions and portals give nobody a head start.
				startOver()
			end
		elseif next == "End" then
			State.set("Winner", winner)
			begin("End", Config.End)
		elseif next == "Reset" then
			reset()
		end
	end
	if phase == "Warmup" and players == 0 then
		remaining = Config.Warmup
	end
	publishClock()
	for _, player in Players:GetPlayers() do
		local body = Spawning.body(player)
		if body then
			Deaths.watch(player, body)
		end
	end
	Spawning.step(phase == "End", onDeath, beforeRespawn)
end)
