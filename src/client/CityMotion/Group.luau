--!strict
-- One moving group of the baked map. Every part keeps its first CFrame and brightness, and is set relative to them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityMotion"))
local Path = require("../Ambient/Path")
local Rules = require("./Rules")

-- Parts that stream out and back in may still stand where we moved them, so what they were at first is kept.
local bases: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local levels: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local offsets: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local paths: { [string]: Path.Path } = {}

local LEVEL_STEP = 0.02 -- smaller changes of brightness are not written

local Group = {}
Group.__index = Group

local function values(root: Instance, kind: string): { [string]: any }
	local found = {}
	for key, default in Config.kinds[kind] do
		local given = root:GetAttribute(kind .. key)
		found[key] = if given == nil then default else given
	end
	return found
end

local MOVES = {
	spin = true,
	bob = true,
	sway = true,
	travel = true,
	lift = true,
	drop = true,
	slide = true,
	ripple = true,
}

function Group.new(root: Instance)
	local pivot = root:GetAttribute("Pivot")
	local self = setmetatable({
		root = root,
		pivot = if typeof(pivot) == "CFrame" then pivot else CFrame.identity,
		phase = (root:GetAttribute("Phase") or 0) :: number,
		range = (root:GetAttribute("Range") or Config.range) :: number,
		moves = {} :: { { kind: string, v: { [string]: any } } },
		glows = {} :: { { kind: string, v: { [string]: any } } },
		scroll = nil :: { [string]: any }?,
		pictures = nil :: { [string]: any }?,
		shown = {} :: { [number]: boolean },
		parts = {} :: { [BasePart]: boolean },
		partCount = 0,
		lit = {} :: { [Instance]: boolean },
		litCount = 0,
		slides = {} :: { [Instance]: boolean },
		screens = {} :: { [Instance]: boolean },
		level = 1,
		gust = Config.gust[root.Name],
		place = Vector3.zero,
		links = {} :: { RBXScriptConnection },
	}, Group)
	self.place = self.pivot.Position
	for word in string.gmatch((root:GetAttribute("Motion") or "") :: string, "%a+") do
		if not Config.kinds[word] then
			warn(`CityMotion: {root:GetFullName()} has the unknown motion {word}`)
			continue
		end
		local item = { kind = word, v = values(root, word) }
		if MOVES[word] then
			table.insert(self.moves, item)
		elseif word == "scroll" then
			self.scroll = item.v
		elseif word == "pictures" then
			self.pictures = item.v
		else
			table.insert(self.glows, item)
		end
		if word == "stage" then
			for state in string.gmatch(item.v.Show :: string, "%d+") do
				self.shown[tonumber(state) :: number] = true
			end
		end
	end
	return self
end

export type Group = typeof(Group.new(nil :: any))

function Group.take(self: Group, item: Instance)
	if item:IsA("BasePart") and #self.moves > 0 and not self.parts[item] then
		bases[item] = bases[item] or item.CFrame
		self.parts[item] = true
		self.partCount += 1
	end
	if #self.glows > 0 and not self.lit[item] then
		local level: number? = if item:IsA("BasePart")
			then item.Transparency
			elseif item:IsA("Light") or item:IsA("SurfaceGui") or item:IsA("Beam") then item.Brightness
			else nil
		if level then
			levels[item] = levels[item] or level
			self.lit[item] = true
			self.litCount += 1
		end
	end
	if self.scroll and (item:IsA("Texture") or (item:IsA("GuiObject") and item.Name == "Strip")) then
		offsets[item] = offsets[item] or (if item:IsA("GuiObject") then item.Position.Y.Scale else 0)
		self.slides[item] = true
	end
	if self.pictures and item:IsA("SurfaceGui") then
		self.screens[item] = true
	end
end

function Group.drop(self: Group, item: Instance)
	if self.parts[item :: BasePart] then
		self.parts[item :: BasePart] = nil
		self.partCount -= 1
	end
	if self.lit[item] then
		self.lit[item] = nil
		self.litCount -= 1
	end
	self.slides[item] = nil
	self.screens[item] = nil
end

function Group.start(self: Group)
	table.insert(
		self.links,
		self.root.DescendantAdded:Connect(function(item)
			self:take(item)
			self.level = -1
		end)
	)
	table.insert(
		self.links,
		self.root.DescendantRemoving:Connect(function(item)
			self:drop(item)
		end)
	)
	self:take(self.root)
	for _, item in self.root:GetDescendants() do
		self:take(item)
	end
end

function Group.stop(self: Group)
	for _, link in self.links do
		link:Disconnect()
	end
end

-- Adds the new CFrames of all parts to the two lists.
function Group.move(self: Group, now: number, partList: { BasePart }, cframeList: { CFrame })
	local t = now + self.phase
	local change = CFrame.identity
	local spread = 1
	for _, move in self.moves do
		local v = move.v
		if move.kind == "spin" then
			change *= CFrame.Angles(0, Rules.spin(t, v.Seconds, v.Step), 0)
		elseif move.kind == "bob" then
			change *= CFrame.new(0, Rules.wave(t, v.Seconds) * v.Studs, 0)
		elseif move.kind == "sway" then
			local gust = self.gust
			if gust then
				local swing = Rules.sway(t, v.Seconds) + gust.rustle * Rules.wave(t, v.Seconds * 0.23)
				change *= CFrame.Angles(
					math.rad(gust.rustle * Rules.wave(t + 0.8, v.Seconds * 0.31) * v.Degrees),
					0,
					math.rad(swing * v.Degrees * gust.swing)
				)
			else
				change *= CFrame.Angles(0, 0, math.rad(Rules.sway(t, v.Seconds) * v.Degrees))
			end
		elseif move.kind == "lift" then
			change *= CFrame.new(0, Rules.lift(t, v.Seconds, v.Wait) * v.Studs, 0)
		elseif move.kind == "drop" then
			local share = Rules.share(t, v.Seconds)
			change *= CFrame.new(0, -share * share * v.Studs, 0)
		elseif move.kind == "slide" then
			change *= CFrame.new(Rules.share(t, v.Seconds) * v.Studs, 0, 0)
		elseif move.kind == "ripple" then
			spread = 1 + Rules.share(t, v.Seconds) * (v.Scale - 1)
		elseif move.kind == "travel" then
			local lane = Config.paths[v.Path]
			if lane then
				local path = paths[v.Path] or Path.new(lane.points, lane.corner)
				paths[v.Path] = path
				local x, z, dx, dz = Path.at(path, v.At + v.Speed * t)
				local pose = CFrame.lookAlong(Vector3.new(x, lane.y, z), Vector3.new(dx, 0, dz))
				change *= self.pivot:Inverse() * pose
			end
		end
	end
	local whole = self.pivot * change
	self.place = whole.Position
	whole *= self.pivot:Inverse()
	for part in self.parts do
		local base = bases[part]
		if spread ~= 1 then
			local from = self.pivot:PointToObjectSpace(base.Position)
			base = base + self.pivot:VectorToWorldSpace(Vector3.new(from.X, 0, from.Z) * (spread - 1))
		end
		table.insert(partList, part)
		table.insert(cframeList, whole * base)
	end
end

-- A soft band of light that runs across a screen near the camera.
local function sheen(screen: SurfaceGui, t: number, calm: boolean): number
	local set = Config.screens
	local part = screen.Adornee or screen.Parent
	local camera = workspace.CurrentCamera
	if calm or not camera or not part or not part:IsA("BasePart") then
		return 0
	end
	if (part.Position - camera.CFrame.Position).Magnitude > set.sheenRange then
		return 0
	end
	local band = screen:FindFirstChild("Sheen") :: Frame?
	if not band then
		local made = Instance.new("Frame")
		made.Name = "Sheen"
		made.BorderSizePixel = 0
		made.BackgroundColor3 = Color3.fromRGB(235, 248, 255)
		made.BackgroundTransparency = 0.72
		made.Size = UDim2.fromScale(set.sheenWide, 1)
		made.ZIndex = 10
		made.Parent = screen
		band = made
	end
	local share = (t / set.sheenSeconds) % 1
	(band :: Frame).Position = UDim2.fromScale(share * (1 + set.sheenWide) - set.sheenWide, 0)
	return 1
end

-- Brightness, sliding textures and pictures. Returns how many things it wrote.
function Group.glow(self: Group, now: number, calm: boolean): number
	local t = now + self.phase
	local written = 0
	if #self.glows > 0 then
		local level = 1
		for _, glow in self.glows do
			local v = glow.v
			if glow.kind == "stage" then
				-- The clock without the phase: a state begins everywhere at once.
				local cycle = Config.cycles[v.Cycle]
				level *= if cycle then Rules.stage(now, cycle, self.shown, Config.stageFade) else 1
			elseif calm then
				continue
			elseif glow.kind == "flicker" then
				level *= Rules.flicker(t, v.Quiet, v.Dim)
			elseif glow.kind == "pulse" then
				level *= Rules.pulse(t, v.Seconds, v.Dim)
			elseif glow.kind == "wane" then
				level *= 1 - Rules.share(t, v.Seconds)
			elseif glow.kind == "chase" then
				level *= Rules.chase(t, v.Seconds, v.At, v.For, v.Dim)
			end
		end
		if
			math.abs(level - self.level) > LEVEL_STEP or (level ~= self.level and (level == 0 or level == 1))
		then
			self.level = level
			for item in self.lit do
				if item:IsA("BasePart") then
					item.Transparency = 1 - (1 - levels[item]) * level
				else
					(item :: any).Brightness = levels[item] * level
				end
				written += 1
			end
		end
	end
	local scroll = self.scroll
	if scroll and not calm then
		for item in self.slides do
			if item:IsA("Texture") then
				item.OffsetStudsU = scroll.U * t % item.StudsPerTileU
				item.OffsetStudsV = scroll.V * t % item.StudsPerTileV
			elseif item:IsA("GuiObject") then
				-- A strip holds its picture twice, one above the other, and jumps back after half its height.
				local high = item.Size.Y.Scale / 2
				local slid = offsets[item] - (scroll.V * t % 1) * high
				item.Position = UDim2.new(item.Position.X, UDim.new(slid, 0))
			end
			written += 1
		end
	end
	local pictures = self.pictures
	if pictures then
		for screen in self.screens do
			local list = {}
			for _, picture in screen:GetChildren() do
				local number = tonumber(picture.Name:match("^Picture (%d+)$"))
				if number and picture:IsA("GuiObject") then
					list[number] = picture
				end
			end
			if screen:IsA("SurfaceGui") then
				written += sheen(screen, t, calm)
			end
			if #list > 0 then
				local shown = math.floor(t / (pictures.Seconds * Config.screens.pace)) % #list + 1
				for number, picture in list do
					if picture.Visible ~= (number == shown) then
						picture.Visible = number == shown
						written += 1
					end
				end
			end
		end
	end
	return written
end

return Group
