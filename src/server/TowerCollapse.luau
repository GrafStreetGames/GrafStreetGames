--!strict
-- Server side of a tower coming down: the uprights that hold it, the start, who it kills, the heap's solid boxes
-- and the rebuild. Nothing calls Start in the match (only the tower test place), so it is off there.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local LiftConfig = require(ReplicatedStorage.Shared.Config.Lifts)
local TowerFall = require(ReplicatedStorage.Shared.Destruction.TowerFall)
local TowerKill = require(ReplicatedStorage.Shared.Destruction.TowerKill)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)
local TowerPlayback = require(ReplicatedStorage.Shared.Destruction.TowerPlayback)

local TowerCollapse = {}

local tower: Model? = nil
local bands: { TowerModel.Band } = {}
local tracks: { [string]: TowerPlayback.Track } = {}
local step = 0.1
local health: { [BasePart]: number } = {}
local lost = { W = 0, E = 0 }
local damage: { [Player]: number } = {}
local undo: { () -> () } = {}
local solid: { [string]: boolean } = {}
local solids: { [string]: { TowerModel.Solid } } = {}
local ramped = false
local heap: Folder? = nil
local clock, crushed = 0, false
local killed = 0
local dead: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local reaches: { [string]: number } = {}
local frame = CFrame.identity
local swept = 0 -- the clock of the last kill check
local falling: { TowerKill.Falling } = {}

local function set(instance: any, property: string, value: any)
	local old = instance[property]
	instance[property] = value
	table.insert(undo, function()
		instance[property] = old
	end)
end

local function open(part: Instance)
	if part:IsA("BasePart") then
		set(part, "CanCollide", false)
		set(part, "CanQuery", false)
	end
end

function TowerCollapse.Drop()
	local model = tower
	if not model or model:GetAttribute("FallAt") then
		return
	end
	clock, crushed, killed, ramped, swept = 0, false, 0, false, 0
	model:SetAttribute("FallAt", time())
	model:SetAttribute("TowerState", "Falling")
	TowerCollapse.killUpstairs()
	TowerCollapse.takeLifts()
	for _, band in bands do
		for _, shard in band.shards do
			for _, part in shard.model:GetDescendants() do
				open(part)
			end
		end
	end
end

function TowerCollapse.Rebuild()
	local model = tower
	if not model then
		return
	end
	for i = #undo, 1, -1 do
		undo[i]()
	end
	table.clear(undo)
	table.clear(solid)
	table.clear(damage)
	lost.W, lost.E = 0, 0
	for part in health do
		health[part] = Config.uprightHealth
	end
	if heap then
		heap:ClearAllChildren()
	end
	model:SetAttribute("FallAt", nil)
	model:SetAttribute("TowerState", "Standing")
end

-- A bullet on anything; only the tower's uprights care.
function TowerCollapse.Hit(part: BasePart, points: number, attacker: Player?)
	local side = part:GetAttribute("TowerUpright") :: string?
	local left = health[part]
	if not side or not left or left <= 0 then
		return
	end
	left -= points
	health[part] = left
	if attacker then
		damage[attacker] = (damage[attacker] or 0) + points
	end
	if left > 0 then
		return
	end
	set(part, "Transparency", 1)
	open(part)
	local key = side :: "W" | "E"
	lost[key] += 1
	if lost[key] >= Config.uprightsNeeded then
		TowerCollapse.Drop()
	end
end

local function killer(): Player?
	local best, most = nil, 0
	for player, points in damage do
		if points > most then
			best, most = player, points
		end
	end
	return best
end

-- A position in the building's own frame, and whether it is within the footprint.
local function within(point: Vector3): (boolean, Vector3)
	local at = frame:PointToObjectSpace(point)
	local f = Config.footprint
	return at.X > f.x0 and at.X < f.x1 and at.Z > f.z0 and at.Z < f.z1, at
end

-- One life dies once, through the match's own path (src/server/Match/Deaths reads the health and who did it).
-- The downer's teammates are spared.
local function strike(test: (point: Vector3) -> boolean)
	local by = killer()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not root or not root:IsA("BasePart") or not humanoid then
			continue
		end
		if dead[character] or humanoid.Health <= 0 then
			continue
		end
		if by and player ~= by and player.Team and player.Team == by.Team then
			continue
		end
		if not test(root.Position) then
			continue
		end
		dead[character] = true
		if by and by ~= player then
			humanoid:SetAttribute("CombatEliminatedBy", by.UserId)
		end
		root:SetAttribute("CombatHealth", 0)
		humanoid.Health = 0
		killed += 1
		(tower :: Model):SetAttribute("Killed", killed)
	end
end

-- Whoever is up in the building when it goes (lift, shaft, gallery, roof, rooms) goes with it.
function TowerCollapse.killUpstairs()
	strike(function(point)
		local over, at = within(point)
		return over and at.Y > Config.stumpTop + 3
	end)
end

local function kill()
	local from = swept
	swept = clock
	strike(function(point)
		for _, band in bands do
			local struck = TowerFall.strikeTime(Config, band.fall)
			if clock > 1 and from < struck then
				-- the band as one body, up to its strike
				local half = Vector3.new(band.fall.halfX * 2, band.fall.halfY * 2, 84)
				local whole = { { at = CFrame.identity, size = half } }
				local a = TowerModel.bandCFrame(Config, band, from)
				local b = TowerModel.bandCFrame(Config, band, math.min(clock, struck))
				if TowerKill.swept(whole, a, b, half.Magnitude / 2, point, Config.body) then
					return true
				end
			end
		end
		return TowerKill.hit(falling, TowerPlayback.at, step, from, clock, point, Vector3.yAxis, Config)
	end)
end

-- The tower's lift goes into the dust: it takes no more calls (src/server/Lifts), and nothing of it is left to see,
-- stand on or shoot until the rebuild.
function TowerCollapse.takeLifts()
	for _, model in CollectionService:GetTagged(LiftConfig.tag) do
		local floor: BasePart? = nil
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("LiftState") then
				floor = item
			end
		end
		if not floor or not within(floor.Position) then
			continue
		end
		-- whoever rides the car, at whatever height, goes with it
		local car = floor.CFrame
		strike(function(point)
			local at = car:PointToObjectSpace(point)
			local half = LiftConfig.half + 0.5
			return math.abs(at.X) < half
				and math.abs(at.Z) < half
				and at.Y > -1
				and at.Y < LiftConfig.height + 1
		end)
		model:SetAttribute("Down", true)
		table.insert(undo, function()
			model:SetAttribute("Down", nil)
		end)
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				set(item, "Transparency", 1)
				set(item, "CastShadow", false)
				open(item)
			elseif item:IsA("Light") or item:IsA("ProximityPrompt") then
				set(item, "Enabled", false)
			end
		end
	end
end

local function settle()
	local folder = heap :: Folder
	local made = 0
	for _, band in bands do
		for _, shard in band.shards do
			local track = tracks[shard.name]
			if solid[shard.name] or not track or shard.size.Y == 0 then
				continue
			end
			if clock < track.start + step * (#track.poses - 1) or made >= 40 then
				continue
			end
			solid[shard.name] = true
			local rest = track.poses[#track.poses]
			for _, piece in solids[shard.name] do
				made += 1
				local part = Instance.new("Part")
				part.Name = shard.name
				part.Anchored = true
				part.CanTouch = false
				part.CastShadow = false
				part.Transparency = 1
				part.Size = piece.size
				part.CFrame = rest * piece.at
				part.Parent = folder
			end
		end
	end
end

function TowerCollapse.Start(model: Model)
	tower = model
	bands = TowerModel.read(model)
	frame = (model:GetAttribute("Frame") :: CFrame?) or CFrame.identity
	for _, band in bands do
		for _, shard in band.shards do
			solids[shard.name] = TowerModel.solids(Config, band, shard)
			reaches[shard.name] = TowerKill.reach(solids[shard.name])
		end
	end
	local module = ReplicatedStorage.Shared.Destruction:FindFirstChild("TowerRecording")
	if module then
		local recording = require(module) :: any
		step = recording.step
		for _, band in bands do
			for _, shard in band.shards do
				local text = recording.shards[shard.name]
				if text then
					tracks[shard.name] = TowerPlayback.decode(text, TowerFall.strikeTime(Config, band.fall))
				end
			end
		end
	end
	table.clear(falling)
	for name, track in tracks do
		if solids[name] and #solids[name] > 0 then
			table.insert(falling, { boxes = solids[name], reach = reaches[name], track = track })
		end
	end
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("TowerUpright") then
			health[part] = Config.uprightHealth
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "TowerHeap"
	folder.Parent = workspace
	heap = folder
	model:SetAttribute("TowerState", "Standing")

	RunService.PostSimulation:Connect(function(dt: number)
		if not model:GetAttribute("FallAt") then
			return
		end
		local began = os.clock()
		local speed = (workspace:GetAttribute("TowerSpeed") :: number?) or 1
		local hold = (workspace:GetAttribute("TowerHold") :: number?) or math.huge
		clock = math.min(clock + dt * speed, hold)
		if clock >= Config.crushAt and not crushed then
			crushed = true
			local crush = model:FindFirstChild("Crush")
			local stump = model:FindFirstChild("Stump")
			strike(function(point)
				local over, at = within(point)
				return over and at.Y > Config.ground + 1 and at.Y < Config.bandFoot
			end)
			for _, part in if crush then crush:GetDescendants() else {} do
				open(part)
			end
			for _, part in if stump then stump:GetDescendants() else {} do
				if part:IsA("BasePart") then
					set(part, "CanCollide", true)
					set(part, "CanQuery", true)
				end
			end
		end
		if clock >= Config.west[1].strike and not ramped then
			ramped = true
			local ramp = model:FindFirstChild("Ramp")
			for _, part in if ramp then ramp:GetDescendants() else {} do
				if part:IsA("BasePart") then
					set(part, "CanCollide", true)
					set(part, "CanQuery", true)
				end
			end
		end
		if clock < Config.recordEnd then
			kill()
		end
		settle()
		if clock >= Config.recordEnd then
			model:SetAttribute("TowerState", "Fallen")
		end
		model:SetAttribute("ServerMs", (os.clock() - began) * 1000)
		model:SetAttribute("Killed", killed)
	end)
end

return TowerCollapse
