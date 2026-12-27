--!strict
--!native
--!optimize 2
-- The holographic fish over the plaza. Its parts are made here, on the client, so streaming leaves no gaps and the bake
-- carries nothing. Nothing collides, can be hit or casts a shadow; the server clock puts it in the same place for all.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Body = require("./Body")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HoloFish"))
local Path = require("./Path")
local Ripple = require("./Ripple")

-- Only where the city is: other places built from this project have no plaza to swim over.
if not Workspace:WaitForChild("City", 10) then
	return
end

local path = Path.new(Config)
local folder = Instance.new("Folder")
folder.Name = "HoloFish"
folder.Parent = Workspace

type Item = {
	part: BasePart,
	kind: string,
	seg: number,
	look: string,
	size: Vector3,
	line: number, -- 0 solid fish, 1 line drawing
	wantClear: number,
	wantLevel: number,
	clear: number,
	level: number,
}

local items: { Item } = {}
local parts: { BasePart } = {}
-- Poses are worked out `Config.rate` times a second; the frames between blend from one pose to the next.
local before: { CFrame } = {}
local after: { CFrame } = {}
local cframes: { CFrame } = {}
local frames: { Body.Frame } = {}

local colours: { [string]: Color3 } = {}
for name, look in Config.looks do
	colours[name] = Color3.fromRGB(look.rgb[1], look.rgb[2], look.rgb[3])
end

local function make(kind: string, seg: number, size: Vector3, look: string): Item
	local part = Instance.new("Part")
	part.Name = kind
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = colours[look]
	part.Transparency = 1
	part.Size = size
	part.Parent = folder
	local item: Item = {
		part = part,
		kind = kind,
		seg = seg,
		look = look,
		size = size,
		line = 0,
		wantClear = 1,
		wantLevel = 1,
		clear = 1,
		level = 1,
	}
	table.insert(items, item)
	return item
end

local holder = Instance.new("Part")
holder.Name = "light"
holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery = true, false, false, false
holder.Transparency, holder.Size = 1, Vector3.one
holder.Parent = folder
local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(Config.light.rgb[1], Config.light.rgb[2], Config.light.rgb[3])
light.Range, light.Brightness, light.Shadows = Config.light.range, Config.light.bright, false
light.Parent = holder

local gameSettings = UserSettings():GetService("UserGameSettings")
local function isLow(): boolean
	local level = gameSettings.SavedQualityLevel
	return level ~= Enum.SavedQualitySetting.Automatic and level.Value <= Config.lowQuality
end

-- What the emitters below share while one update is built.
local count = 0
local now, clock, dt = 0, 0, 0
local eye = Vector3.zero
local calm, low = false, false
local close = false -- some part of the fish is within `fair.within` of the camera
local flickerAt, flickerShows = -10, false
local scanAt = -10
local echoShows = 0

local function emit(kind: string, seg: number, cf: CFrame, size: Vector3, look: string)
	count += 1
	local item = items[count] or make(kind, seg, size, look)
	if (size - item.size).Magnitude > Config.resize then
		item.size = size
		item.part.Size = size
	end

	local base = Config.looks[look]
	local bright = look == "edge" or look == "finEdge" or look == "window" or look == "eye"
	local clear: number, level = base.clear, 1
	local shown = true
	if kind == "echo" then
		shown = echoShows > 0
		clear = 1 - (1 - clear) * echoShows
	elseif kind ~= "fish" then
		shown = not low
		if kind == "trail" then
			clear = math.min(0.9, 0.15 + seg * 0.028)
		end
	end

	local position = cf.Position
	local fair = Config.fair
	local far = (position - eye).Magnitude
	local see = if position.Y < fair.below or far < fair.within then 1 else 0
	item.line += math.clamp(see - item.line, -dt / fair.over, dt / fair.over)
	local faint = clear
	if look == "window" then
		faint = 1
	elseif bright then
		local nearer = math.clamp((fair.within - far) / (fair.within - fair.closest), 0, 1)
		faint = math.max(clear, fair.edge + (fair.edgeClosest - fair.edge) * nearer)
	else
		faint = math.max(clear, if close then fair.body else fair.fill)
	end
	clear += (faint - clear) * item.line

	if kind == "fish" then
		if bright and scanAt >= seg and scanAt < seg + Config.scan.wide then
			level = Config.scan.gain
		end
		if flickerShows and seg >= flickerAt and seg < flickerAt + Config.flicker.segments then
			cf += cf.RightVector * Config.flicker.slip
			clear = math.min(1, clear + Config.flicker.fade)
		end
	end
	if not calm and Ripple.busy() then
		cf += Ripple.offset(Config, cf.Position, clock)
	end
	-- Neon still glows when see-through, so a line drawing is dimmed as well.
	level *= 1 - (1 - fair.dim) * item.line
	item.wantClear = if shown then clear else 1
	item.wantLevel = level
	parts[count] = item.part
	after[count] = cf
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
		if math.abs(want - item.clear) > Config.step or (want ~= item.clear and (want == 1 or want == 0)) then
			item.clear = want
			item.part.Transparency = want
			written += 1
		end
		if math.abs(item.wantLevel - item.level) > Config.step then
			item.level = item.wantLevel
			local c = colours[item.look]
			local l = item.level
			item.part.Color = Color3.new(math.min(1, c.R * l), math.min(1, c.G * l), math.min(1, c.B * l))
			written += 1
		end
	end
end

local posed, asked, gap = 0, -1, 1 / Config.rate
local middle = Vector3.new(0, 100, 0)
-- Average script time of a frame in milliseconds, written on the script once a second, to be read while testing.
local spent, posing, ran, since = 0, 0, 0, os.clock()

-- One pose, for the moment `ahead` seconds from now.
local function pose(ahead: number)
	now = Workspace:GetServerTimeNow() % 86400 + ahead
	local lap = now % Config.period
	local scan, flicker = Config.scan, Config.flicker
	scanAt = if calm then -10 else (now % scan.every) / scan.every * (#Config.body + scan.wide) - scan.wide
	local turn = now // flicker.every
	local starts = Body.noise(turn, 4) * (flicker.every - flicker.long)
	local into = now % flicker.every - starts
	flickerShows = not calm and into >= 0 and into < flicker.long
	flickerAt = math.floor(Body.noise(turn, 5) * (#Config.body - flicker.segments))
	echoShows = Body.echoShows(Config, lap)

	Body.spine(Config, path, now, if calm then 0.4 else 1, frames)
	if not calm then
		Ripple.step(Config, frames, clock)
	end
	middle = frames[10].cf.Position
	close = false
	for j = 1, #frames, 3 do
		if (frames[j].cf.Position - eye).Magnitude < Config.fair.within + 8 then
			close = true
			break
		end
	end

	table.move(after, 1, #after, 1, before)
	count = 0
	Body.pose(Config, frames, now, if calm then 0 else 1, emit)
	Body.trail(Config, path, now, emit)
	Body.followers(Config, path, now, if calm then 0.4 else 1, emit)
	Body.echo(Config, now, emit)

	local at = frames[Config.light.frame + 1].cf
	count += 1
	parts[count], after[count] = holder, at
	light.Brightness = if at.Position.Y < Config.light.below then Config.light.low else Config.light.bright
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
	local to = middle - eye
	local far = to.Magnitude
	local behind = far > 90 and to:Dot(camera.CFrame.LookVector) < 0
	local rate = if behind or far > Config.mid then 15 else Config.rate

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
		script:SetAttribute("Parts", #items)
		spent, posing, ran, since = 0, 0, 0, os.clock()
	end
end)
