--!strict
-- Server side of a tower coming down: the uprights that hold it, the start, who it kills, the heap's solid boxes
-- and the rebuild. Nothing calls Start in the match (only the tower test place), so it is off there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local TowerFall = require(ReplicatedStorage.Shared.Destruction.TowerFall)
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
	clock, crushed, killed, ramped = 0, false, 0, false
	model:SetAttribute("FallAt", time())
	model:SetAttribute("TowerState", "Falling")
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

local function inside(cframe: CFrame, half: Vector3, point: Vector3): boolean
	local at = cframe:PointToObjectSpace(point)
	return math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z
end

-- Anyone inside a moving band or a flying shard dies. The downer's teammates do not.
local function kill()
	local by = killer()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		if by and player ~= by and player.Team and player.Team == by.Team then
			continue
		end
		local point, struck = root.Position, false
		for _, band in bands do
			local strike = TowerFall.strikeTime(Config, band.fall)
			if clock < strike then
				local half = Vector3.new(band.fall.halfX, band.fall.halfY, 42)
				struck = struck
					or (clock > 1 and inside(TowerModel.bandCFrame(Config, band, clock), half, point))
			else
				for _, shard in band.shards do
					local track = tracks[shard.name]
					if not track or shard.size.Y == 0 then
						continue
					end
					local now = TowerPlayback.at(track, step, clock)
					local moved = (now.Position - TowerPlayback.at(track, step, clock - step).Position).Magnitude
					struck = struck
						or (moved / step > 12 and inside(now, shard.size / 2 + Vector3.one, point))
				end
			end
		end
		if struck then
			humanoid.Health = 0
			killed += 1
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
	for _, band in bands do
		for _, shard in band.shards do
			solids[shard.name] = TowerModel.solids(Config, band, shard)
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
