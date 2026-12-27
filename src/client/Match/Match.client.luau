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
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Match)

local Collapse = require(script.Parent.Collapse)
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
-- The combat HUD shows health; Roblox's own bar would show it a second time.
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)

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
local collapse = Collapse.new()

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

-- A first-person camera keeps its old direction over a respawn and turns the new body with it: hold it towards
-- the plaza until it follows that body.
local FACE_STEP = "MatchSpawnFacing"

local function face(character: Model)
	RunService:UnbindFromRenderStep(FACE_STEP)
	local left, ends = Config.Face.frames, os.clock() + Config.Face.timeout
	-- Just before the camera script, which works out its direction from Camera.CFrame.
	RunService:BindToRenderStep(FACE_STEP, Enum.RenderPriority.Camera.Value - 1, function()
		local camera = Workspace.CurrentCamera
		local look = player:GetAttribute("SpawnFacing")
		if player.Character ~= character or os.clock() > ends then
			RunService:UnbindFromRenderStep(FACE_STEP)
			return
		end
		if not camera or typeof(look) ~= "Vector3" then
			return
		end
		local at = camera.CFrame.Position
		camera.CFrame = CFrame.lookAt(at, at + Vector3.new(look.X, 0, look.Z))
		local subject = camera.CameraSubject
		if subject and subject:IsA("Humanoid") and subject.Parent == character then
			left -= 1
			if left <= 0 then
				RunService:UnbindFromRenderStep(FACE_STEP)
			end
		end
	end)
end
player.CharacterAdded:Connect(face)
if player.Character then
	face(player.Character)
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
	collapse.update()
end)
