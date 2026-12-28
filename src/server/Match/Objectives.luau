--!strict
-- A, B and C: who stands where, and what that does.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared.Config.Match)
local Layout = require(shared.Config.Maps.Current).Match
local MatchRules = require(shared.MatchRules)
local Roster = require(script.Parent.Roster)
local Spawning = require(script.Parent.Spawning)
local State = require(script.Parent.State)

local Objectives = {}

local states: { MatchRules.Objective } = {}
-- Maps without a rotation (the old city) have every point open for good.
local rotation: MatchRules.Rotation? = (Layout :: any).Rotation
local open: { string } = {}

function Objectives.names(): { string }
	local names = {}
	for index, zone in Layout.Zones do
		names[index] = zone.name
	end
	return names
end

function Objectives.owners(): { string }
	local owners = {}
	for index, objective in states do
		owners[index] = objective.owner
	end
	return owners
end

local function publish(index: number, north: number, south: number)
	local objective, child = states[index], State.folder:FindFirstChild(Layout.Zones[index].name)
	if child then
		State.write(child, "Open", table.find(open, Layout.Zones[index].name) ~= nil)
		State.write(child, "Owner", objective.owner)
		State.write(child, "Progress", math.round(objective.progress * 100) / 100)
		State.write(child, "Contested", objective.contested)
		State.write(child, "North", north)
		State.write(child, "South", south)
	end
end

-- Opens the points of this moment, `elapsed` live seconds into a match of `total` (0 before it starts), and announces
-- the next ones. NextOpen is their names with spaces between, "" while there is nothing to announce.
function Objectives.turn(elapsed: number, total: number)
	if not rotation then
		return
	end
	local turn = MatchRules.turn(rotation, elapsed, total)
	State.set("NextOpen", if turn.upcoming then table.concat(turn.upcoming, " ") else "")
	-- Live seconds; the match turns it into server time.
	State.set("NextIn", if turn.nextAt then math.ceil(turn.nextAt - elapsed - 0.001) else 0)
	if turn.open ~= open then
		open = turn.open
		MatchRules.applyOpen(states, Objectives.names(), open)
		for index in Layout.Zones do
			publish(index, 0, 0)
		end
	end
end

function Objectives.reset()
	open = if rotation then rotation.sets[1] else Objectives.names()
	State.set("NextOpen", "")
	State.set("NextIn", 0)
	for index in Layout.Zones do
		states[index] = MatchRules.newObjective()
		publish(index, 0, 0)
	end
end

-- One tick of capture. Dead and protected players count for nothing.
function Objectives.step(dt: number)
	for index, zone in Layout.Zones do
		if not table.find(open, zone.name) then
			continue
		end
		local inside: { [string]: { Player } } = { North = {}, South = {} }
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local side = Roster.side(player)
			if
				side ~= ""
				and character
				and Spawning.isAlive(player)
				and not character:FindFirstChildOfClass("ForceField")
			then
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and MatchRules.inZone(root.Position, zone) then
					table.insert(inside[side], player)
				end
			end
		end
		local objective = states[index]
		local event = MatchRules.stepObjective(objective, #inside.North, #inside.South, dt, Config.Capture)
		if event == "captured" then
			for _, player in inside[objective.owner] do
				Roster.count(player, "captures")
			end
		end
		publish(index, #inside.North, #inside.South)
	end
end

return Objectives
