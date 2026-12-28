--!strict
-- A badge for A, B and C where they are in the world, held at the screen edge when out of view.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.Maps.Current).Match
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Style = require(script.Parent.Style)
local Theme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer
local EDGE = 34
local ABOVE = Vector3.new(0, 10, 0)

local WorldMarkers = {}

function WorldMarkers.new(state: Folder)
	local gui = Style.gui("MatchMarkers", 1)
	gui.ScreenInsets = Enum.ScreenInsets.None -- positions match the camera's viewport
	local markers = {}
	for _, zone in Layout.Zones do
		local box = Style.box(gui, zone.name, 20, 20, Style.ink)
		box.Rotation = 45
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		local stroke = Style.edge(box, Style.white, 1)
		local letter = Style.text(box, "Letter", 13, true)
		letter.Rotation = -45
		letter.Size = UDim2.fromScale(1, 1)
		letter.Text = zone.name
		local distance = Style.text(box, "Distance", 11)
		distance.Size = UDim2.fromOffset(60, 14)
		distance.Rotation = -45
		distance.TextColor3 = Style.white
		Style.at(distance, 26, 26, 0.5, 0.5)
		table.insert(
			markers,
			{ zone = zone, box = box, stroke = stroke, letter = letter, distance = distance }
		)
	end

	local api = {}

	function api.update(camera: Camera)
		gui.Enabled = not Theme.inLoadout()
		local placed: { Vector2 } = {}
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
			local child = state:FindFirstChild(zone.name)
			-- A closed point has no marker in the world.
			marker.box.Visible = not MatchRules.inZone(from, zone)
				and not (child and child:GetAttribute("Open") == false)
			if not marker.box.Visible then
				continue
			end
			-- Spread coincident bearings along the screen edge.
			local vertical = at.X <= EDGE + 1 or at.X >= view.X - EDGE - 1
			local step = if vertical then Vector2.new(0, 56) else Vector2.new(48, 0)
			for _, offset in { 0, 1, -1, 2, -2 } do
				local candidate = at + step * offset
				if
					candidate.X < EDGE - 1
					or candidate.X > view.X - EDGE + 1
					or candidate.Y < EDGE
					or candidate.Y > view.Y - EDGE - 60
				then
					continue
				end
				local clear = true
				for _, other in placed do
					if math.abs(candidate.X - other.X) < 44 and math.abs(candidate.Y - other.Y) < 54 then
						clear = false
						break
					end
				end
				if clear then
					at = candidate
					break
				end
			end
			table.insert(placed, at)
			marker.box.Position = UDim2.fromOffset(at.X, at.Y)

			local owner = child and child:GetAttribute("Owner")
			local held = owner == "North" or owner == "South"
			-- Fade out of the way of the crosshair.
			local fade = if (at - centre).Magnitude < 70 then 0.7 else 0
			marker.box.BackgroundColor3 = if held then Style.color(owner) else Style.ink
			marker.box.BackgroundTransparency = math.max(fade, if held then 0.1 else 0.38)
			marker.stroke.Color = if held then Style.color(owner) else Style.white
			marker.stroke.Transparency = math.max(0.4, fade)
			marker.letter.TextStrokeTransparency = math.max(fade, 0.5)
			marker.letter.TextTransparency = fade
			marker.distance.TextTransparency = fade
			marker.distance.TextStrokeTransparency = math.max(fade, 0.45)
			marker.distance.Text = tostring(math.round((zone.center - from).Magnitude))
		end
	end

	return api
end

return WorldMarkers
