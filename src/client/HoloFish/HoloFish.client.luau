--!strict
--!native
--!optimize 2
-- The two holographic fish over the plaza. Their parts and beams are made here, on the client, so streaming leaves no
-- gaps and the bake carries nothing. Nothing collides, can be hit or casts a shadow; the server clock puts them in the
-- same place for all (but for those with reduced motion, who see no dive).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Body = require("./Body")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HoloFish"))
local Fins = require("./Fins")
local Path = require("./Path")
local Ripple = require("./Ripple")

-- Only where the city is: other places built from this project have no plaza to swim over.
local Current = require(ReplicatedStorage.Shared.Config.Maps.Current)
if not Workspace:WaitForChild("City", 10) then
	return
end

local folder = Instance.new("Folder")
folder.Name = "HoloFish"
folder.Parent = Workspace

local function color(rgb: { number }, level: number?): Color3
	local l = level or 1
	return Color3.fromRGB(rgb[1] * l, rgb[2] * l, rgb[3] * l)
end

local function makePart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Parent = folder
	return part
end

type Item = {
	part: Part,
	color: Color3,
	rim: boolean, -- caps, eyes and collar stay as the outline
	base: number, -- transparency in the open
	size: Vector3,
	line: number, -- 0 solid fish, 1 line drawing
	wantClear: number,
	wantLevel: number,
	clear: number,
	level: number,
}
type Strand = {
	beam: Beam,
	from: Attachment,
	to: Attachment,
	strand: Fins.Strand,
}
type Carrier = {
	part: Part,
	group: Fins.Group,
	strands: { Strand },
	line: number,
	shown: number, -- the transparency step last written, 1 to 5
	dim: boolean,
}
type Fish = {
	name: string,
	def: any,
	items: { Item },
	flanks: { BasePart }, -- by segment
	carriers: { Carrier },
	frames: { Body.Frame },
	path: Path.Path,
	folded: number, -- the tuck, in twentieths, the attachments were last placed for
	colors: { ColorSequence },
	middle: Vector3,
	close: boolean, -- some part of it is within `fair.within` of the camera
}

-- Five ready-made strand transparencies, from the open fish to the faintest outline.
local fades: { NumberSequence } = {}
for step = 0, 4 do
	local keys = {}
	for i, clear in Config.beam.clear do
		table.insert(
			keys,
			NumberSequenceKeypoint.new((i - 1) / 2, 1 - (1 - clear) * (1 - Config.fair.strands * step / 4))
		)
	end
	fades[step + 1] = NumberSequence.new(keys)
end

local paths: { [string]: Path.Path } = {}
for name, def in Config.fish :: { [string]: any } do
	paths[name] = Path.new(def.path)
end
local calmPath = Path.new(Config.calmPath)

local fishes: { Fish } = {}
-- Poses are worked out `Config.rate` times a second; the frames between blend from one pose to the next.
local parts: { BasePart } = {}
local before: { CFrame } = {}
local after: { CFrame } = {}
local cframes: { CFrame } = {}
local items: { Item } = {} -- every fish's, for the write limit

for _, name in Config.order do
	local def = (Config.fish :: any)[name]
	local from, to = def.strand[1], def.strand[2]
	local fish: Fish = {
		name = name,
		def = def,
		items = {},
		flanks = {},
		carriers = {},
		frames = {},
		path = paths[name],
		folded = 0,
		colors = {
			ColorSequence.new(color(from), color(to)),
			ColorSequence.new(color(from, Config.night), color(to, Config.night)),
		},
		middle = Vector3.new(0, 100, 0),
		close = false,
	}
	for _, group in Fins.groups(Config, def) do
		local part = makePart("tips")
		part.Size = Vector3.one * 0.2
		local carrier: Carrier =
			{ part = part, group = group, strands = {}, line = 0, shown = 1, dim = false }
		for _, strand in group.strands do
			local beam = Instance.new("Beam")
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			beam.Attachment0, beam.Attachment1 = a, b
			beam.Width0, beam.Width1 = Config.beam.width0, Config.beam.width1
			beam.Segments = Config.beam.segments
			beam.FaceCamera = true
			beam.LightInfluence = 0
			beam.LightEmission = Config.beam.emission
			beam.Brightness = Config.beam.brightness
			beam.Color = fish.colors[1]
			beam.Transparency = fades[1]
			b.Parent = part
			beam.Parent = folder
			table.insert(carrier.strands, { beam = beam, from = a, to = b, strand = strand })
		end
		table.insert(fish.carriers, carrier)
	end
	table.insert(fishes, fish)
end

local holder = makePart("light")
holder.Size = Vector3.one
local light = Instance.new("PointLight")
light.Color = color(Config.light.rgb)
light.Range, light.Brightness, light.Shadows = Config.light.range, Config.light.bright, false
light.Enabled = false
light.Parent = holder

local gameSettings = UserSettings():GetService("UserGameSettings")
local function isLow(): boolean
	local level = gameSettings.SavedQualityLevel
	return level ~= Enum.SavedQualitySetting.Automatic and level.Value <= Config.lowQuality
end

local count = 0
local clock, dt = 0, 0
local eye = Vector3.zero
local calm, low = false, false

local function lookOf(fish: Fish, look: string): (Color3, number, boolean)
	if look == "eye" then
		return color(Config.eye.rgb), 0, true
	elseif look == "pupil" then
		return color(Config.eye.dark), 0, true
	elseif look == "scan" then
		return color(fish.def.looks.edge.rgb), Config.scan.clear, false
	end
	local of = fish.def.looks[look]
	return color(of.rgb), of.clear, look == "edge"
end

local function add(part: BasePart, cf: CFrame)
	count += 1
	if not calm and Ripple.busy() then
		cf += Ripple.offset(Config, cf.Position, clock)
	end
	parts[count], after[count] = part, cf
end

local function body(fish: Fish)
	local index = 0
	Body.pose(Config, fish.def, fish.frames, function(seg, cf, size, look)
		index += 1
		local item = fish.items[index]
		if not item then
			local tint, clear, rim = lookOf(fish, look)
			local part = makePart(look)
			part.Color = tint
			part.Size = size
			item = {
				part = part,
				color = tint,
				rim = rim,
				base = clear,
				size = size,
				line = 0,
				wantClear = clear,
				wantLevel = 1,
				clear = 1,
				level = 1,
			}
			fish.items[index] = item
			table.insert(items, item)
			if look == "flank" then
				fish.flanks[seg] = part
			end
		end
		if (size - item.size).Magnitude > Config.resize then
			item.size = size
			item.part.Size = size
		end

		local position = cf.Position
		local fair = Config.fair
		local far = (position - eye).Magnitude
		local see = if position.Y < fair.below or far < fair.within then 1 else 0
		item.line += math.clamp(see - item.line, -dt / fair.over, dt / fair.over)
		local faint = item.base
		if item.rim then
			local nearer = math.clamp((fair.within - far) / (fair.within - fair.closest), 0, 1)
			faint = math.max(faint, fair.edge + (fair.edgeClosest - fair.edge) * nearer)
		else
			faint = math.max(faint, if fish.close then fair.body else fair.fill)
		end
		item.wantClear = item.base + (faint - item.base) * item.line
		-- Neon still glows when see-through, so a line drawing is dimmed as well.
		local night = if position.Y < Config.light.below then Config.night else 1
		item.wantLevel = night * (1 - (1 - fair.dim) * item.line)
		add(item.part, cf)
	end)
end

local function fins(fish: Fish, nose: number, t: number)
	local tuck = fish.frames[1].tuck
	local step = math.floor(tuck * 20 + 0.5)
	local refold = step ~= fish.folded or fish.carriers[1].strands[1].from.Parent == nil
	fish.folded = step
	local scale = 1 - Config.shrink * step / 20
	for _, carrier in fish.carriers do
		local cf =
			Fins.pose(Config, fish.def, carrier.group, fish.path, nose, t, tuck, if calm then 0.4 else 1)
		add(carrier.part, cf)
		if refold then
			local middle = Fins.fold(Config, carrier.group.middle, step / 20)
			for _, s in carrier.strands do
				local strand = s.strand
				local ring = fish.def.body[strand.seg]
				local _, top, bottom = Body.caps(Config, ring)
				local flank = fish.flanks[strand.seg]
				local out, back = Fins.aims(Config, strand)
				local root = Vector3.new(
					strand.root.X,
					strand.root.Y - (top + bottom) / 2,
					strand.root.Z - (strand.seg - 0.5) * fish.def.segment
				) * scale
				-- A beam bends along its attachments' X axis.
				s.from.CFrame = CFrame.fromMatrix(root, out.Unit, out.Unit:Cross(Vector3.xAxis).Unit)
				s.from.Parent = flank
				s.to.CFrame = CFrame.fromMatrix(
					Fins.fold(Config, strand.tip, step / 20) - middle,
					back.Unit,
					Vector3.yAxis
				)
				s.beam.CurveSize0, s.beam.CurveSize1 = out.Magnitude * scale, back.Magnitude * scale
			end
		end

		local fair = Config.fair
		local position = cf.Position
		local see = if position.Y < fair.below
				or (position - eye).Magnitude < fair.within
				or fish.close
			then 1
			else 0
		carrier.line += math.clamp(see - carrier.line, -dt / fair.over, dt / fair.over)
		local shown = math.floor(carrier.line * 4 + 0.5) + 1
		if shown ~= carrier.shown then
			carrier.shown = shown
			for _, s in carrier.strands do
				s.beam.Transparency = fades[shown]
			end
		end
		local dim = position.Y < Config.light.below
		if dim ~= carrier.dim then
			carrier.dim = dim
			for _, s in carrier.strands do
				s.beam.Color = fish.colors[if dim then 2 else 1]
			end
		end
	end
end

local lowDone = false
local function quality()
	if low == lowDone then
		return
	end
	lowDone = low
	for _, fish in fishes do
		for _, carrier in fish.carriers do
			for _, s in carrier.strands do
				s.beam.Enabled = not low or s.strand.index % 2 == 0
				s.beam.Segments = if low then Config.beam.lowSegments else Config.beam.segments
			end
		end
	end
end

local nextWrite = 1
local function write()
	local total, written = #items, 0
	local start = if nextWrite <= total then nextWrite else 1
	nextWrite = 1
	for offset = 0, total - 1 do
		local at = (start + offset - 1) % total + 1
		if written >= Config.writes then
			nextWrite = at
			break
		end
		local item = items[at]
		local want = item.wantClear
		if
			math.abs(want - item.clear) > Config.step
			or (want ~= item.clear and (want == item.base or want == 0))
		then
			item.clear = want
			item.part.Transparency = want
			written += 1
		end
		if math.abs(item.wantLevel - item.level) > Config.step then
			item.level = item.wantLevel
			local c, l = item.color, item.level
			item.part.Color = Color3.new(math.min(1, c.R * l), math.min(1, c.G * l), math.min(1, c.B * l))
			written += 1
		end
	end
end

local posed, asked, gap = 0, -1, 1 / Config.rate
local spines: { Body.Frame } = {}
-- Average script time of a frame in milliseconds, written on the script once a second, to be read while testing.
local spent, posing, ran, since = 0, 0, 0, os.clock()

-- One pose, for the moment `ahead` seconds from now.
local function pose(ahead: number)
	local now = (Workspace:GetServerTimeNow() + ahead) % Config.wrap
	local wave = if calm then 0.4 else 1
	local noses = {}
	table.clear(spines)
	for i, fish in fishes do
		fish.path = if (calm or not Current.FishDive) and fish.name == "rime"
			then calmPath
			else paths[fish.name]
		local period = if fish.path == calmPath then Config.calmPath.period else fish.def.path.period
		noses[i] = Path.distance(fish.path, (now + fish.def.lead) % period)
		Body.spine(Config, fish.def, fish.path, noses[i], now, wave, fish.frames)
		fish.middle = fish.frames[4].cf.Position
		fish.close = false
		for _, frame in fish.frames do
			table.insert(spines, frame)
			if (frame.cf.Position - eye).Magnitude < Config.fair.within + 8 then
				fish.close = true
			end
		end
	end
	if not calm then
		Ripple.step(Config, spines, clock)
	end

	table.move(after, 1, #after, 1, before)
	count = 0
	for i, fish in fishes do
		body(fish)
		fins(fish, noses[i], now)
		if fish.name == "rime" then
			local at = fish.frames[Config.light.segment].cf
			light.Enabled = at.Position.Y < Config.light.below
			count += 1
			parts[count], after[count] = holder, at
		end
	end
	quality()
	write()
end

local function update()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	clock = os.clock()
	eye = camera.CFrame.Position
	if clock - asked > 0.5 then
		asked = clock
		low = isLow()
		calm = GuiService.ReducedMotionEnabled
	end
	local far, behind = math.huge, true
	for _, fish in fishes do
		local to = fish.middle - eye
		far = math.min(far, to.Magnitude)
		behind = behind and to.Magnitude > 90 and to:Dot(camera.CFrame.LookVector) < 0
	end
	local rate = if behind or low or far > Config.mid then 15 else Config.rate

	local fresh = clock - posed >= gap
	if fresh then
		dt = math.min(0.25, clock - posed)
		posed, gap = clock, 1 / rate
		local start = os.clock()
		pose(gap)
		posing += os.clock() - start
	end
	-- Blending is only worth it close enough to see the steps.
	if far <= Config.near and not behind and not low then
		local f = math.clamp((clock - posed) / gap, 0, 1)
		for i = 1, #parts do
			local a, b = before[i], after[i]
			cframes[i] = if a then a:Lerp(b, f) else b
		end
	elseif fresh then
		table.move(after, 1, #after, 1, cframes)
	else
		return
	end
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

RunService.PreRender:Connect(function()
	local start = os.clock()
	debug.profilebegin("HoloFish")
	update()
	debug.profileend()
	spent += os.clock() - start
	ran += 1
	if os.clock() - since >= 1 then
		script:SetAttribute("Milliseconds", spent / ran * 1000)
		script:SetAttribute("PoseMilliseconds", posing / ran * 1000)
		script:SetAttribute("Parts", #parts)
		spent, posing, ran, since = 0, 0, 0, os.clock()
	end
end)
