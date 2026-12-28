--!strict
-- Shows a tower coming down: copies of its parts are posed from the clock and the recorded shatter, the parts the
-- server owns are only hidden. Nothing here runs unless a script starts it (today only the tower test place).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local Dust = require(script.Dust)
local Rubble = require(script.Rubble)
local Shock = require(script.Shock)
local TowerFall = require(ReplicatedStorage.Shared.Destruction.TowerFall)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)
local TowerPlayback = require(ReplicatedStorage.Shared.Destruction.TowerPlayback)

-- what a falling wall turns to as it is caked in its own dust, so the slabs stay readable in the heap
local CAKED = Color3.fromRGB(148, 138, 126)

type Piece = {
	original: BasePart,
	copy: BasePart,
	offset: CFrame,
	dark: number?,
	flicker: number?,
	caked: number?, -- when it takes the dust colour
	bit: boolean,
}
type Shard = { pieces: { Piece }, offset: CFrame, track: TowerPlayback.Track?, settled: boolean }
type Band = { data: TowerModel.Band, strike: number, shards: { Shard }, struck: boolean }

local TowerCollapse = {}

local SIGN = { letter = true, picture = true, ["sign board"] = true, ["sign frame"] = true }

function TowerCollapse.start(tower: Model)
	local module = ReplicatedStorage.Shared.Destruction:FindFirstChild("TowerRecording")
	local recording = if module then require(module) :: any else { step = 0.1, shards = {} }

	local copies = Instance.new("Folder")
	copies.Name = "TowerCopies"

	local bands: { Band } = {}
	local made, lamps = 0, 0
	for _, data in TowerModel.read(tower) do
		local strike = TowerFall.strikeTime(Config, data.fall)
		local base = CFrame.new(data.fall.x, data.fall.y, data.z)
		local tear = if data.fall.side == "W" then Config.west[data.fall.index].tear else strike - 0.9
		local band: Band = { data = data, strike = strike, shards = {}, struck = false }
		for _, shard in data.shards do
			local text = recording.shards[shard.name]
			local entry: Shard = {
				pieces = {},
				offset = shard.offset,
				track = if text then TowerPlayback.decode(text, strike) else nil,
				settled = false,
			}
			for _, part in shard.model:GetDescendants() do
				if not part:IsA("BasePart") then
					continue
				end
				local copy = part:Clone()
				copy.CanCollide = false
				copy.CanQuery = false
				copy.CanTouch = false
				copy.Parent = copies
				local dark: number? = nil
				if SIGN[part.Name] then
					dark = Config.west[#Config.west].tear
				elseif part.Material == Enum.Material.Neon then
					-- window rows die from the tear downwards in 0.8 s
					local up = math.clamp(
						(part.Position.Y - (data.fall.y - data.fall.halfY)) / (2 * data.fall.halfY),
						0,
						1
					)
					dark = tear + math.floor((1 - up) * 6) / 6 * 0.8
				end
				local flicker: number? = nil
				if part.Name == "window" then
					lamps += 1
					if lamps % Config.flickerEvery == 0 then
						flicker = lamps
					end
				end
				local caked: number? = nil
				if not dark and not SIGN[part.Name] then
					caked = tear
				end
				table.insert(entry.pieces, {
					caked = caked,
					flicker = flicker,
					original = part,
					copy = copy,
					offset = base:ToObjectSpace(part.CFrame),
					dark = dark,
					bit = part:GetAttribute("Bit") == true,
				})
				made += 1
				if made % 60 == 0 then
					task.wait()
				end
			end
			table.insert(band.shards, entry)
		end
		table.insert(bands, band)
	end

	-- What this client changed, to put back on a rebuild.
	local undo: { () -> () } = {}
	local function set(instance: any, property: string, value: any)
		local old = instance[property]
		instance[property] = value
		table.insert(undo, function()
			instance[property] = old
		end)
	end
	local function hide(part: Instance)
		if not part:IsA("BasePart") then
			return
		end
		set(part, "Transparency", 1)
		set(part, "CastShadow", false)
		for _, child in part:GetDescendants() do
			if child:IsA("Decal") then
				set(child, "Transparency", 1)
			elseif child:IsA("SurfaceGui") or child:IsA("BillboardGui") or child:IsA("Light") then
				set(child, "Enabled", false)
			end
		end
	end

	local function copyFamily(name: string): { BasePart }
		local folder = tower:FindFirstChild(name)
		local out = {}
		if folder then
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(out, part)
				end
			end
		end
		return out
	end
	local crush, stump = copyFamily("Crush"), copyFamily("Stump")

	local dust = Dust.new(bands)
	local datas, strikes: { [string]: number } = {}, {}
	for _, band in bands do
		table.insert(datas, band.data)
		strikes[band.data.name] = band.strike
	end
	-- where every visible piece will lie, for the rubble to rest on
	local lying = {}
	for _, band in bands do
		local base = CFrame.new(band.data.fall.x, band.data.fall.y, band.data.z)
		for _, shard in band.data.shards do
			local text = recording.shards[shard.name]
			if text and shard.size.Y > 0 then
				local poses = TowerPlayback.decode(text, 0).poses
				local from = poses[#poses] * shard.offset:Inverse()
				for _, part in shard.model:GetDescendants() do
					if
						part:IsA("BasePart")
						and part:GetAttribute("Bit") ~= true
						and part.Transparency < 0.9
					then
						table.insert(
							lying,
							{ cframe = from * base:ToObjectSpace(part.CFrame), size = part.Size }
						)
					end
				end
			end
		end
	end
	local ignore: { Instance } = { tower, copies }
	local serverHeap = workspace:FindFirstChild("TowerHeap")
	if serverHeap then
		table.insert(ignore, serverHeap)
	end
	local rubble = Rubble.new(datas, strikes, ignore, lying)
	local shock = Shock.new(datas, strikes)
	rubble.start()
	local fallAt: number? = nil
	local clock, crushed = 0, false

	local function rebuild()
		copies.Parent = nil
		for i = #undo, 1, -1 do
			undo[i]()
		end
		table.clear(undo)
		dust.clear()
		rubble.clear()
		shock.clear()
		for _, band in bands do
			band.struck = false
			for _, shard in band.shards do
				shard.settled = false
				for _, piece in shard.pieces do
					if piece.dark == nil and not SIGN[piece.original.Name] then
						piece.caked = if band.data.fall.side == "W"
							then Config.west[band.data.fall.index].tear
							else band.strike - 0.9
					end
					piece.copy.Transparency = piece.original.Transparency
					piece.copy.Material = piece.original.Material
					piece.copy.Color = piece.original.Color
				end
			end
		end
		crushed = false
	end

	local parts: { BasePart } = {}
	local poses: { CFrame } = {}
	local function move()
		table.clear(parts)
		table.clear(poses)
		for _, band in bands do
			local bandCFrame = TowerModel.bandCFrame(Config, band.data, clock)
			local struck = clock >= band.strike
			if struck and not band.struck then
				band.struck = true
				for _, shard in band.shards do
					for _, piece in shard.pieces do
						if piece.bit or not shard.track then
							piece.copy.Transparency = 1
						end
					end
				end
			end
			for _, shard in band.shards do
				if struck and shard.settled then
					continue
				end
				local track = shard.track
				local from: CFrame? = nil
				if struck and track then
					from = TowerPlayback.at(track, recording.step, clock) * shard.offset:Inverse()
					shard.settled = clock > track.start + recording.step * #track.poses
				end
				for _, piece in shard.pieces do
					table.insert(parts, piece.copy)
					table.insert(poses, (from or bandCFrame) * piece.offset)
					local caked = piece.caked
					if caked and clock >= caked then
						piece.caked = nil
						piece.copy.Color = piece.original.Color:Lerp(CAKED, 0.3)
					end
					local dark = piece.dark
					if dark and clock >= dark then
						-- a dead window stays readable against the wall; a few lamps flicker on
						local lit = piece.flicker ~= nil
							and math.noise(clock * 9, piece.flicker :: number * 0.37) > 0.1
						local material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
						if piece.copy.Material ~= material then
							piece.copy.Material = material
							piece.copy.Color = if lit
								then piece.original.Color
								else piece.original.Color:Lerp(Color3.fromRGB(118, 128, 146), 0.75)
						end
					end
				end
			end
		end
		workspace:BulkMoveTo(parts, poses, Enum.BulkMoveMode.FireCFrameChanged)
		tower:SetAttribute("MovedParts", #parts)
	end

	RunService.PreRender:Connect(function(dt: number)
		local started = tower:GetAttribute("FallAt") :: number?
		if started ~= fallAt then
			if fallAt then
				rebuild()
			end
			fallAt = started
			if not started then
				return
			end
			clock = math.max(time() - started, 0)
			for _, band in bands do
				for _, shard in band.shards do
					for _, piece in shard.pieces do
						hide(piece.original)
					end
				end
			end
			copies.Parent = workspace
		end
		if not fallAt then
			return
		end
		local began = os.clock()
		local speed = (workspace:GetAttribute("TowerSpeed") :: number?) or 1
		local hold = (workspace:GetAttribute("TowerHold") :: number?) or math.huge
		local nextClock = math.min(clock + dt * speed, hold)
		local rate = if nextClock > clock then speed else 0
		clock = nextClock
		if clock >= Config.crushAt and not crushed then
			crushed = true
			for _, part in crush do
				hide(part)
			end
			for _, part in stump do
				set(part, "Transparency", 0)
			end
		end
		move()
		dust.step(clock, rate)
		rubble.step(clock)
		shock.step(clock, rate)
		tower:SetAttribute("Clock", clock)
		tower:SetAttribute("PlaybackMs", (os.clock() - began) * 1000)
	end)
	tower:SetAttribute("CopiesReady", made)
end

return TowerCollapse
