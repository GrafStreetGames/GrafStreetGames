--!strict
-- Fills the painted ring of each objective with the colour of who is taking it. Client only. The ring is found in
-- any folder called Objectives, and nothing happens when a map has none. The map's own letters are hidden.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.Maps.CityMatch)
local Map = require(ReplicatedStorage.Shared.Config.Maps.City)
local Style = require(script.Parent.Style)

local ZoneRing = {}

function ZoneRing.new(state: Folder)
	local original: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any
	local rings: { [string]: { BasePart } } = {}
	local nextLook = 0

	-- Parts stream in and out, so look again now and then.
	local function collect()
		table.clear(rings)
		local city = Workspace:FindFirstChild(Map.Model)
		if not city then
			return
		end
		for _, item in city:GetDescendants() do
			if item:IsA("BillboardGui") then
				local label = item:FindFirstChildWhichIsA("TextLabel", true)
				for _, zone in Layout.Zones do
					if label and label.Text == zone.name then
						item.Enabled = false
					end
				end
			end
		end
		local folder = city:FindFirstChild("Objectives", true)
		if not folder then
			return
		end
		for _, zone in Layout.Zones do
			local ring = {}
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") and part.Name == zone.name then
					original[part] = original[part] or part.Color
					table.insert(ring, part)
				end
			end
			local function angle(part: BasePart): number
				return math.atan2(part.Position.Z - zone.center.Z, part.Position.X - zone.center.X)
			end
			table.sort(ring, function(a, b)
				return angle(a) < angle(b)
			end)
			rings[zone.name] = ring
		end
	end

	local api = {}

	function api.update()
		if os.clock() >= nextLook then
			nextLook = os.clock() + 2
			collect()
		end
		for name, ring in rings do
			local child = state:FindFirstChild(name)
			local progress = child and (child:GetAttribute("Progress") :: number?) or 0
			local colour = Style.color(if progress > 0 then "North" else "South")
			local filled = math.abs(progress) * #ring
			for index, part in ring do
				local wanted = if index <= filled + 0.01 then colour else original[part]
				if part.Color ~= wanted then
					part.Color = wanted
				end
			end
		end
	end

	return api
end

return ZoneRing
