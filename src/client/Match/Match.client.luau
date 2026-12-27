--!strict
-- Everything the player sees of the match. It only reads what the server publishes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

-- Only a place that runs a match has this.
local state = ReplicatedStorage:WaitForChild("MatchState", 30) :: Folder?
if not state then
	return
end
local feed = ReplicatedStorage:WaitForChild("MatchFeed") :: RemoteEvent

local DeathCard = require(script.Parent.DeathCard)
local KillFeed = require(script.Parent.KillFeed)
local Scoreboard = require(script.Parent.Scoreboard)
local TeamMarkers = require(script.Parent.TeamMarkers)
local TopBar = require(script.Parent.TopBar)
local WorldMarkers = require(script.Parent.WorldMarkers)
local ZoneRing = require(script.Parent.ZoneRing)

local player = Players.LocalPlayer

-- The scoreboard replaces the player list, which also uses Tab.
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)

local context = Instance.new("InputContext")
context.Name = "MatchInput"
local action = Instance.new("InputAction")
action.Name = "Scoreboard"
for _, key in { Enum.KeyCode.Tab, Enum.KeyCode.DPadLeft } do
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
end
action.Parent = context
context.Parent = ReplicatedStorage

local tapped = false
local topBar = TopBar.new(state, function()
	tapped = not tapped
end)
local scoreboard = Scoreboard.new(state)
local markers = WorldMarkers.new(state)
local rings = ZoneRing.new(state)
local mates = TeamMarkers.new()
local killFeed = KillFeed.new()
local card = DeathCard.new()

feed.OnClientEvent:Connect(function(message: any)
	if message.kind == "moved" then
		topBar.moved(message.side)
		return
	end
	killFeed.add(message)
	if message.victim == player.UserId then
		card.died(message)
	end
end)
state:GetAttributeChangedSignal("MatchId"):Connect(killFeed.clear)

-- A first-person camera keeps its old direction over a respawn: look where the pad does.
local function face(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	task.wait(0.1)
	local camera = Workspace.CurrentCamera
	if camera and player.Character == character then
		local look = root.CFrame.LookVector
		camera.CFrame =
			CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + Vector3.new(look.X, 0, look.Z))
	end
end
player.CharacterAdded:Connect(face)
if player.Character then
	task.spawn(face, player.Character)
end

RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	topBar.update(viewport)
	scoreboard.update(viewport, tapped or action:GetState() == true)
	markers.update(camera)
	rings.update()
	mates.update(camera)
	killFeed.update(viewport)
	card.update(viewport)
end)
