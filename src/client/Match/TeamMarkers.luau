--!strict
-- Who is on your side: a thin chevron over every teammate, through walls. Protected teammates carry an outline, so
-- it is clear why shots do nothing. Roblox's own name tags are off, since they would show enemies. Enemies in view
-- are outlined by EnemyOutline.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local EnemyOutline = require(script.Parent.EnemyOutline)
local Style = require(script.Parent.Style)

local player = Players.LocalPlayer

local TeamMarkers = {}

type Marker = { gui: BillboardGui, arms: { Frame }, name: TextLabel, outline: Highlight? }

function TeamMarkers.new()
	-- A BillboardGui inside a ScreenGui does not draw, so each one sits in PlayerGui itself.
	local holder = player:WaitForChild("PlayerGui")
	local markers: { [Player]: Marker } = {}
	local enemies = EnemyOutline.new()

	local function create(): Marker
		local gui = Instance.new("BillboardGui")
		gui.Name = "MatchMate"
		gui.ResetOnSpawn = false
		gui.Size = UDim2.fromOffset(120, 30)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		local arms = {}
		for _, side in { -1, 1 } do
			local arm = Style.box(gui, "Arm", 9, 3, Style.white)
			arm.AnchorPoint = Vector2.new(0.5, 0.5)
			arm.Position = UDim2.new(0.5, side * 3, 1, -5)
			arm.Rotation = -side * 40
			Style.edge(arm, Style.ink)
			table.insert(arms, arm)
		end
		local name = Style.text(gui, "Name", 12)
		Style.at(name, 0, 4)
		gui.Parent = holder
		return { gui = gui, arms = arms, name = name }
	end

	local function drop(other: Player)
		local marker = markers[other]
		if marker then
			marker.gui:Destroy()
			if marker.outline then
				marker.outline:Destroy()
			end
			markers[other] = nil
		end
	end
	Players.PlayerRemoving:Connect(drop)

	local api = {}

	function api.update(camera: Camera)
		local mine = Style.side(player)
		local targets: { EnemyOutline.Target } = {}
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			if other == player then
				continue
			end
			-- The drawn body (src/client/RemoteBody), which the marker has to stay over.
			local shown = character and character:FindFirstChild("VisibleAvatar")
			local head = shown and shown:FindFirstChild("Head")
				or character and character:FindFirstChild("Head")
			local alive = humanoid ~= nil and humanoid.Health > 0 and head ~= nil and head:IsA("BasePart")
			if not alive then
				drop(other)
				continue
			end
			local marker = markers[other] or create()
			markers[other] = marker
			local side = Style.side(other)
			local mate = mine ~= "" and side == mine
			marker.gui.Enabled = mate
			marker.gui.Adornee = head :: BasePart
			if mate then
				local position = (head :: BasePart).Position
				local distance = (position - camera.CFrame.Position).Magnitude
				local fade = if distance > Config.Markers.mateFade then 0.55 else 0
				for _, arm in marker.arms do
					arm.BackgroundColor3 = Style.color(side)
					arm.BackgroundTransparency = fade
				end
				local point, onScreen = camera:WorldToViewportPoint(position)
				local near = onScreen
					and distance <= Config.Markers.mateNames
					and (Vector2.new(point.X, point.Y) - camera.ViewportSize / 2).Magnitude < 160
				marker.name.Text = if near then other.DisplayName else ""
			end

			local protected = (character :: Model):FindFirstChildOfClass("ForceField") ~= nil
			if not mate and mine ~= "" and side ~= "" then
				table.insert(targets, {
					model = character :: Model,
					color = if protected then Style.white else Style.color(side),
				})
			end
			if protected and mate then
				local outline = marker.outline
				if not outline then
					local new = Instance.new("Highlight")
					new.FillTransparency = 1
					new.DepthMode = Enum.HighlightDepthMode.Occluded
					new.Parent = camera
					outline = new
					marker.outline = new
				end
				if outline then
					outline.Adornee = character
					outline.OutlineColor = Style.white
				end
			elseif marker.outline then
				marker.outline:Destroy()
				marker.outline = nil
			end
		end
		if Config.EnemyOutline then
			enemies.update(camera, targets)
		end
	end

	return api
end

return TeamMarkers
