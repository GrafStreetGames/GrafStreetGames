--!strict
-- The only writer of what clients read about the match:
--   ReplicatedStorage.MatchState   Phase, PhaseEndsAt (server time), MatchId, ScoreNorth, ScoreSouth, Target, Winner
--     NextOpen, NextIn             the points that open next ("D B E") and in how many seconds, "" and 0 if none
--     children A, B, C ...         Open, Owner, Progress (-1 to 1), Contested, North, South (players inside)
--   ReplicatedStorage.MatchFeed    server to clients, one message per death and per team move
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = {}

local folder = Instance.new("Folder")
folder.Name = "MatchState"

local feed = Instance.new("RemoteEvent")
feed.Name = "MatchFeed"

State.folder = folder
State.feed = feed

-- Writes only changes, so nothing is replicated twice.
function State.write(target: Instance, name: string, value: any)
	if target:GetAttribute(name) ~= value then
		target:SetAttribute(name, value)
	end
end

function State.set(name: string, value: any)
	State.write(folder, name, value)
end

function State.publish(objectives: { string })
	for _, name in objectives do
		local child = Instance.new("Configuration")
		child.Name = name
		child.Parent = folder
	end
	feed.Parent = ReplicatedStorage
	folder.Parent = ReplicatedStorage
end

return State
