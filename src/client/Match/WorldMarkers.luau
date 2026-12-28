--!strict
-- A badge for A, B and C where they are in the world, held at the screen edge when out of view.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.Maps.CityMatch)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Style = require(script.Parent.Style)

local player = Players.LocalPlayer
local EDGE = 34
local ABOVE = Vector3.new(0, 10, 0)

local WorldMarkers = {}

function WorldMarkers.new(state: Folder)
	local gui = Style.gui("MatchMarkers", 1)
	gui.ScreenInsets = Enum.ScreenInsets.None -- positions match the camera's viewport
	local markers = {}
	for _, zone in Layout.Zones do
		local box = Style.box(gui, zone.name, 26, 26)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		local stroke = Style.edge(box, Style.cyan, 1.8)
		local letter = Style.text(box, "Letter", 15, true)
		letter.Size = UDim2.fromScale(1, 1)
		letter.Text = zone.name
		local distance = Style.text(box, "Distance", 11)
		distance.Size = UDim2.fromOffset(60, 14)
		distance.TextColor3 = Style.white
		Style.at(distance, 13, 29, 0.5, 0)
		table.insert(
			markers,
			{ zone = zone, box = box, stroke = stroke, letter = letter, distance = distance }
		)
	end

	local api = {}

	function api.update(camera: Camera)
		local view = camera.ViewportSize
		local centre = view / 2
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local from = if root and root:IsA("BasePart") then root.Position else camera.CFrame.Position
		for _, marker in markers do
			local zone = marker.zone
			local world = zone.center + ABOVE
			local local_ = camera.CFrame:PointToObjectSpace(world)
			local projected = camera:WorldToViewportPoint(world)
			local at = Vector2.new(projected.X, projected.Y)
			local outside = local_.Z >= 0
				or at.X < EDGE
				or at.X > view.X - EDGE
				or at.Y < EDGE + 60
				or at.Y > view.Y - EDGE - 80
			if outside then
				-- Point from the middle of the screen towards it, also when it is behind.
				local direction = Vector2.new(local_.X, -local_.Y)
				if direction.Magnitude < 0.01 then
					direction = Vector2.new(0, 1)
				end
				local reach = math.min(
					(centre.X - EDGE) / math.max(math.abs(direction.X), 0.001),
					(centre.Y - EDGE - 80) / math.max(math.abs(direction.Y), 0.001)
				)
				at = centre + direction * reach
			end
			marker.box.Position = UDim2.fromOffset(at.X, at.Y)
			marker.box.Visible = not MatchRules.inZone(from, zone)

			local child = state:FindFirstChild(zone.name)
			local owner = child and child:GetAttribute("Owner")
			local held = owner == "North" or owner == "South"
			-- Fade out of the way of the crosshair.
			local fade = if (at - centre).Magnitude < 70 then 0.7 else 0
			marker.box.BackgroundColor3 = if held then Style.color(owner) else Style.ink
			marker.box.BackgroundTransparency = math.max(fade, if held then 0.1 else Style.inkFade)
			marker.stroke.Color = if held then Style.color(owner) else Style.cyan
			marker.stroke.Transparency = fade
			marker.letter.TextTransparency = fade
			marker.distance.TextTransparency = fade
			marker.distance.TextStrokeTransparency = math.max(fade, 0.45)
			marker.distance.Text = tostring(math.round((zone.center - from).Magnitude))
		end
	end

	return api
end

return WorldMarkers
