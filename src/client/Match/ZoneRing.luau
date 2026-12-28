--!strict
-- Fills the painted ring of each objective with the colour of who is taking it. Client only. The ring is found in
-- any folder called Objectives, and nothing happens when a map has none. The map's own letters are hidden.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local Layout = require(ReplicatedStorage.Shared.Config.Maps.Current).Match
local Map = require(ReplicatedStorage.Shared.Config.Maps.Current).Bounds
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)

local ZoneRing = {}

function ZoneRing.new(state: Folder)
	local original: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any
	local rings: { [string]: { BasePart } } = {}
	local unsorted: { [string]: boolean } = {}
	local zones: { [string]: MatchRules.Zone } = {}
	for _, zone in Layout.Zones do
		zones[zone.name] = zone
		rings[zone.name] = {}
	end

	local function isLetter(label: TextLabel)
		local sign = label:FindFirstAncestorWhichIsA("BillboardGui")
		if sign and zones[label.Text] then
			sign.Enabled = false
		end
	end

	-- Called once for everything in the city, then for whatever streams in.
	local function add(item: Instance)
		if item:IsA("TextLabel") then
			isLetter(item)
		elseif item:IsA("BasePart") and zones[item.Name] and item:FindFirstAncestor("Objectives") then
			original[item] = original[item] or item.Color
			if not table.find(rings[item.Name], item) then
				table.insert(rings[item.Name], item)
				unsorted[item.Name] = true
			end
		end
	end

	local function remove(item: Instance)
		if item:IsA("BasePart") and zones[item.Name] then
			local index = table.find(rings[item.Name], item)
			if index then
				table.remove(rings[item.Name], index)
			end
		end
	end

	local function watch(city: Instance)
		city.DescendantAdded:Connect(add)
		city.DescendantRemoving:Connect(remove)
		for _, item in city:GetDescendants() do
			add(item)
		end
	end

	local city = Workspace:FindFirstChild(Map.Model)
	if city then
		watch(city)
	else
		local waiting: RBXScriptConnection
		waiting = Workspace.ChildAdded:Connect(function(child)
			if child.Name == Map.Model then
				waiting:Disconnect()
				watch(child)
			end
		end)
	end

	local function sort(name: string)
		local center = zones[name].center
		local function angle(part: BasePart): number
			return math.atan2(part.Position.Z - center.Z, part.Position.X - center.X)
		end
		table.sort(rings[name], function(a, b)
			return angle(a) < angle(b)
		end)
	end

	local api = {}

	function api.update()
		for name, ring in rings do
			if unsorted[name] then
				unsorted[name] = nil
				sort(name)
			end
			local child = state:FindFirstChild(name)
			local progress = child and (child:GetAttribute("Progress") :: number?) or 0
			local team = if progress > 0 then Config.Teams.North else Config.Teams.South
			local filled = math.abs(progress) * #ring
			local live = state:GetAttribute("Phase") == "Live"
			-- A closed point has no ring on the ground.
			local hidden = if child and child:GetAttribute("Open") == false then 1 else 0
			for index, part in ring do
				if part.LocalTransparencyModifier ~= hidden then
					part.LocalTransparencyModifier = hidden
				end
				local wanted = if index <= filled + 0.01
					then team.ringColor
					elseif live then Config.neutralRingColor
					else original[part]
				if part.Color ~= wanted then
					part.Color = wanted
				end
			end
		end
	end

	return api
end

return ZoneRing
