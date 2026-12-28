--!strict
-- Shows a tower coming down: copies of its parts are posed from the clock and the recorded shatter, the parts the
-- server owns are only hidden. Nothing here runs unless a script starts it (today only the tower test place).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local Dust = require(script.Dust)
local LiftConfig = require(ReplicatedStorage.Shared.Config.Lifts)
local Rubble = require(script.Rubble)
local Shock = require(script.Shock)
local TowerFall = require(ReplicatedStorage.Shared.Destruction.TowerFall)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)
local TowerPlayback = require(ReplicatedStorage.Shared.Destruction.TowerPlayback)

-- what a falling wall turns to as it is caked in its own dust, so the slabs stay readable in the heap
local CAKED = Color3.fromRGB(172, 166, 160)
local DEAD_GLASS = Color3.fromRGB(150, 164, 188)

type Piece = {
	original: BasePart,
	copy: BasePart,
	offset: CFrame,
	dark: number?,
	flicker: number?,
	light: PointLight?,
	bit: boolean,
}
type Shard = {
	pieces: { Piece },
	offset: CFrame,
	root: Part, -- the copies are welded to it, so one move carries the whole shard
	track: TowerPlayback.Track?,
	settled: boolean,
}
-- A look that changes once, at its time.
type Change = { at: number, piece: Piece, caked: boolean }
type Band = { data: TowerModel.Band, strike: number, shards: { Shard }, struck: boolean }

local TowerCollapse = {}

local SIGN = { letter = true, picture = true, ["sign board"] = true, ["sign frame"] = true }

function TowerCollapse.start(tower: Model)
	local module = ReplicatedStorage.Shared.Destruction:FindFirstChild("TowerRecording")
	local recording = if module then require(module) :: any else { step = 0.1, shards = {} }

	local copies = Instance.new("Folder")
	copies.Name = "TowerCopies"

	local bands: { Band } = {}
	local made, lamps, lights = 0, 0, 0
	local changes: { Change } = {}
	local lamped: { Piece } = {} -- the few that flicker, looked at every frame
	local strikeOfLights = Config.west[#Config.west].strike + 5
	for _, data in TowerModel.read(tower) do
		local strike = TowerFall.strikeTime(Config, data.fall)
		local base = TowerModel.base(data)
		local tear = if data.fall.side == "W" then Config.west[data.fall.index].tear else strike - 0.9
		local band: Band = { data = data, strike = strike, shards = {}, struck = false }
		for _, shard in data.shards do
			local text = recording.shards[shard.name]
			local root = Instance.new("Part")
			root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false
			root.Transparency = 1
			root.Size = Vector3.one
			root.CFrame = base * shard.offset
			root.Parent = copies
			local entry: Shard = {
				root = root,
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
				copy.Anchored = false
				copy.Massless = true
				-- studs would snap copies of different shards together and hold them in the air
				copy.TopSurface, copy.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				-- a joint the engine snapped onto the original comes along and would hold the copy where it was
				for _, child in copy:GetChildren() do
					if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
						child:Destroy()
					end
				end
				-- unseen until the fall, so nothing has to be parented at the drop
				copy.LocalTransparencyModifier = 1
				-- a Weld with its own offset: a WeldConstraint stayed inactive on some of the copies
				local weld = Instance.new("Weld")
				weld.C0 = root.CFrame:ToObjectSpace(copy.CFrame)
				weld.Part0, weld.Part1 = root, copy
				weld.Parent = copy
				-- only the big pieces cast: the heap stays light underneath and costs less
				if part.Size.X * part.Size.Y * part.Size.Z < 120 then
					copy.CastShadow = false
				end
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
				local light: PointLight? = nil
				if flicker and lights < Config.lampLights then
					lights += 1
					local lamp = Instance.new("PointLight")
					lamp.Color = part.Color
					lamp.Range = 26
					lamp.Brightness = 2.5
					lamp.Enabled = false
					lamp.Parent = copy
					light = lamp
				end
				local piece: Piece = {
					light = light,
					flicker = flicker,
					original = part,
					copy = copy,
					offset = base:ToObjectSpace(part.CFrame),
					dark = dark,
					bit = part:GetAttribute("Bit") == true,
				}
				table.insert(entry.pieces, piece)
				if caked then
					table.insert(changes, { at = caked, piece = piece, caked = true })
				end
				if dark then
					if flicker then
						table.insert(lamped, piece)
					else
						table.insert(changes, { at = dark, piece = piece, caked = false })
					end
				end
				made += 1
				if made % 60 == 0 then
					task.wait()
				end
			end
			table.insert(band.shards, entry)
		end
		table.insert(bands, band)
	end

	table.sort(changes, function(a: Change, b: Change)
		return a.at < b.at
	end)
	local due = 1
	copies.Parent = workspace
	local function show(shown: boolean)
		for _, band in bands do
			for _, shard in band.shards do
				for _, piece in shard.pieces do
					piece.copy.LocalTransparencyModifier = if shown then 0 else 1
				end
			end
		end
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
	local hidden: { BasePart } = {}
	local function hide(part: Instance)
		if not part:IsA("BasePart") then
			return
		end
		part.LocalTransparencyModifier = 1
		table.insert(hidden, part)
		if part.CastShadow then
			set(part, "CastShadow", false)
		end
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
	local crush, stump, ramp = copyFamily("Crush"), copyFamily("Stump"), copyFamily("Ramp")
	local ramped = false

	local dust = Dust.new(bands)
	local datas, strikes: { [string]: number } = {}, {}
	for _, band in bands do
		table.insert(datas, band.data)
		strikes[band.data.name] = band.strike
	end
	-- where every visible piece will lie, for the rubble to rest on
	local lying = {}
	for _, band in bands do
		local base = TowerModel.base(band.data)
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
	for _, part in ramp do
		table.insert(lying, { cframe = part.CFrame, size = part.Size })
	end
	local ignore: { Instance } = { tower, copies }
	-- the lift is gone with the tower, so no lump may rest on it
	for _, model in CollectionService:GetTagged(LiftConfig.tag) do
		table.insert(ignore, model)
	end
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
		show(false)
		for i = #undo, 1, -1 do
			undo[i]()
		end
		table.clear(undo)
		for _, part in hidden do
			part.LocalTransparencyModifier = 0
		end
		table.clear(hidden)
		due = 1
		dust.clear()
		rubble.clear()
		shock.clear()
		for _, band in bands do
			band.struck = false
			local base = TowerModel.base(band.data)
			for _, shard in band.shards do
				shard.settled = false
				shard.root.CFrame = base * shard.offset
				for _, piece in shard.pieces do
					piece.copy.Transparency = piece.original.Transparency
					piece.copy.Material = piece.original.Material
					piece.copy.Color = piece.original.Color
					if piece.light then
						piece.light.Enabled = false
					end
				end
			end
		end
		crushed, ramped = false, false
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
				table.insert(parts, shard.root)
				if struck and track then
					table.insert(poses, TowerPlayback.at(track, recording.step, clock))
					shard.settled = clock > track.start + recording.step * #track.poses
				else
					table.insert(poses, bandCFrame * shard.offset)
				end
			end
		end
		while changes[due] and clock >= changes[due].at do
			local change = changes[due]
			due += 1
			local piece = change.piece
			if change.caked then
				piece.copy.Color = piece.original.Color:Lerp(CAKED, 0.55)
			else
				piece.copy.Material = Enum.Material.SmoothPlastic
				-- the company colour stays on its bands, unlit; a dead window stays readable against the wall
				piece.copy.Color = if piece.original.Name == "amber band"
					then piece.original.Color
					else piece.original.Color:Lerp(DEAD_GLASS, 0.75)
			end
		end
		for _, piece in lamped do
			local dark = piece.dark :: number
			if clock < dark then
				continue
			end
			local lit = clock <= strikeOfLights
				and math.noise(clock * 9, piece.flicker :: number * 0.37) > 0.1
			local material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if piece.copy.Material ~= material then
				piece.copy.Material = material
				piece.copy.Color = if lit
					then piece.original.Color
					else piece.original.Color:Lerp(DEAD_GLASS, 0.75)
				if piece.light then
					piece.light.Enabled = lit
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
			show(true)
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
		if clock >= Config.west[1].strike and not ramped then
			ramped = true
			for _, part in ramp do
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
