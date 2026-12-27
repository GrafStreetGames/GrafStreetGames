-- Tests living signs and rails outside Roblox: the stage of tests/signs (built by the real generator modules), the
-- real server module and the real client board on a stand-in for the few services they use. It does not test
-- rendering, replication or physics. Usage: lune run test-signs
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Check = require("../tools/destruction/check")
local Config = require("../src/shared/Config/Signs")
local DestructionRules = require("../src/shared/Config/Destruction")
local LiveSigns = require("../tools/city/parts/LiveSigns")
local Names = require("../src/shared/Signs/Names")
local Patterns = require("../src/shared/Signs/Patterns")
local Stage = require("../tests/signs/Stage")
local StubKit = require("../tests/signs/StubKit")
local Support = require("../src/shared/Destruction/Support")

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

local serverTime = 1_800_000_000.25

local function tagged(root: any, tag: string): { any }
	local found = {}
	for _, item in root:GetDescendants() do
		if item:HasTag(tag) then
			table.insert(found, item)
		end
	end
	return found
end

-- Loads a module of the game with its own state, as one machine would. `root` is that machine's world.
local function machine(root: any): (path: string) -> any
	local loaded: { [string]: any } = {}
	local load

	-- Stands for an instance path such as ReplicatedStorage.Shared.Config.Signs.
	local function path(at: string): any
		return setmetatable({}, {
			__index = function(_, key)
				if key == "WaitForChild" then
					return function(_, name)
						return path(`{at}/{name}`)
					end
				end
				return path(`{at}/{key}`)
			end,
			__call = function()
				return at
			end,
		})
	end
	local services = {
		ReplicatedStorage = path("src"),
		CollectionService = {
			GetTagged = function(_, tag)
				return tagged(root, tag)
			end,
			HasTag = function(_, item, tag)
				return item:HasTag(tag)
			end,
		},
		Workspace = {
			GetServerTimeNow = function()
				return serverTime
			end,
		},
	}
	function load(file: string): any
		if loaded[file] == nil then
			local environment: any = {
				game = {
					GetService = function(_, name)
						return assert(services[name], `no stand-in for {name}`)
					end,
				},
				require = function(target: any)
					if type(target) == "string" then
						local folder = file:match("^(.*)/[^/]+$") :: string
						if target:sub(1, 3) == "../" then
							return load(`{folder:match("^(.*)/[^/]+$")}/{target:sub(4)}`)
						end
						return load(`{folder}/{target:sub(3)}`)
					end
					return load((target():gsub("^src/Shared", "src/shared")))
				end,
			}
			for _, name in { "Instance", "Vector3", "Color3", "Enum", "CFrame" } do
				environment[name] = roblox[name]
			end
			environment.task = task
			loaded[file] =
				luau.load(fs.readFile(`{file}.luau`), { debugName = file, environment = environment })()
		end
		return loaded[file]
	end
	return load
end

-- Nothing floats ---------------------------------------------------------------------------------------------

local stage, k = Stage()

local function touches(a: any, b: any): boolean
	local function axes(p)
		return { p.CFrame.RightVector, p.CFrame.UpVector, p.CFrame.LookVector }, {
			p.Size.X / 2,
			p.Size.Y / 2,
			p.Size.Z / 2,
		}
	end
	local A, ha = axes(a)
	local B, hb = axes(b)
	local between = b.CFrame.Position - a.CFrame.Position
	local function apart(line)
		if line.Magnitude < 1e-4 then
			return false
		end
		local reach = 0.06 * line.Magnitude
		for i = 1, 3 do
			reach += ha[i] * math.abs(A[i]:Dot(line)) + hb[i] * math.abs(B[i]:Dot(line))
		end
		return math.abs(between:Dot(line)) > reach + 1e-4
	end
	for i = 1, 3 do
		if apart(A[i]) or apart(B[i]) then
			return false
		end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			if apart(A[i]:Cross(B[j])) then
				return false
			end
		end
	end
	return true
end

-- Every solid thing must lead to the floor through parts that touch. Sheets of light are not things.
local parts = {}
for _, item in stage:GetDescendants() do
	if
		item:IsA("BasePart")
		and item.Name ~= "spill"
		and item.Name ~= "RailBlock"
		and item.ClassName == "Part"
	then
		table.insert(parts, item)
	end
end
local held, queue = {}, {}
for _, p in parts do
	if p.CFrame.Position.Y - p.Size.Y / 2 <= -1.9 then
		held[p] = true
		table.insert(queue, p)
	end
end
check(#queue > 0, "the floor holds the stage")
while #queue > 0 do
	local from = table.remove(queue)
	for _, p in parts do
		if not held[p] and touches(from, p) then
			held[p] = true
			table.insert(queue, p)
		end
	end
end
local floating = {}
for _, p in parts do
	if not held[p] then
		floating[`{p.Parent.Name}/{p.Name}`] = tostring(p.CFrame.Position)
	end
end
for name, at in floating do
	check(false, `floats: {name} at {at}`)
end
check(next(floating) == nil, "nothing floats")

-- Rails: every hand rail leads to every other one through rail parts alone, round corners and down the stair.
local rails = {}
for _, p in parts do
	if p.Parent.Name == "Rails" then
		table.insert(rails, p)
	end
end
local groups, seen = 0, {}
for _, start in rails do
	if not seen[start] then
		groups += 1
		seen[start] = true
		local open = { start }
		while #open > 0 do
			local from = table.remove(open)
			for _, p in rails do
				if not seen[p] and touches(from, p) then
					seen[p] = true
					table.insert(open, p)
				end
			end
		end
	end
end
-- One line round the deck with its two returns, and the stair's flight with its two rails.
check(groups <= 2, `rails hang together in {groups} groups`)

-- One broken part, one dead sign --------------------------------------------------------------------------------

local function gives(item: any): boolean
	if item.ClassName == "Part" then
		return item.Material == roblox.Enum.Material.Neon
	end
	return item.Enabled
end
local function lit(circuit: any): (number, number)
	local on, all = 0, 0
	for _, item in stage:GetDescendants() do
		if item:HasTag(Names.glowTag) and item:GetAttribute(Names.id) == circuit:GetAttribute(Names.id) then
			all += 1
			on += if gives(item) then 1 else 0
		end
	end
	return on, all
end

local load = machine(stage)
local power = load("src/server/Signs/SignPower")
local board = load("src/client/Signs/Board")
local circuits = tagged(stage, Names.circuitTag)
check(#circuits == 8, `{#circuits} circuits`)
local ids = {}
for _, c in circuits do
	check(not ids[c:GetAttribute(Names.id)], "ids are unique")
	ids[c:GetAttribute(Names.id)] = true
	board.addCircuit(c, serverTime, 0)
	local hittable = 0
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") then
			check(not p.CanCollide, "sign parts never block players")
			hittable += if p.CanQuery then 1 else 0
		end
	end
	check(hittable > 3, "bullets can hit the sign")
end
for _, item in tagged(stage, Names.glowTag) do
	board.addGlow(item)
end

local eye = roblox.Vector3.new(0, 10, 20)
local function frames(seconds: number, from: number): number
	local clock = from
	while clock < from + seconds do
		board.step(serverTime, clock, eye, false)
		clock += 1 / 30
		serverTime += 1 / 30
	end
	return clock
end
local clock = frames(2, 0)

for index, victim in circuits do
	local part = victim:FindFirstChild("frame")
	check(power.PartBroken(part, part.CFrame.Position, nil), "the hit kills the sign")
	check(not power.PartBroken(part, part.CFrame.Position, nil), "a dead sign is not killed twice")
	local hit = board.refresh(victim, serverTime, clock, false, true)
	check(hit ~= nil, "the death is played")
	clock = frames(Config.death.seconds + 0.3, clock)
	local on = lit(victim)
	check(on == 0, `{victim.Name}: {on} pieces still glow`)
	for other, c in circuits do
		check(
			(c:GetAttribute(Names.deadSince) ~= nil) == (other <= index),
			`{c.Name}: only the broken signs are dead`
		)
		if other > index then
			local alive = lit(c)
			check(alive > 0, `{c.Name} still glows`)
		end
	end
end
check(not power.PartBroken(stage:FindFirstChild("SpawnLocation"), eye, nil), "other parts belong to no sign")

power.Reset()
for _, c in circuits do
	board.refresh(c, serverTime, clock, false, true)
	local on, all = lit(c)
	check(on == all, `{c.Name}: {on} of {all} pieces glow after the reset`)
end

-- Destruction --------------------------------------------------------------------------------------------------
do
	local house = stage:FindFirstChild("signhouse")
	local problems = Check.run({ house })
	check(#problems == 0, `a building with a sign meets the contract: {problems[1]}`)

	local circuit, piece
	for _, c in tagged(house, Names.circuitTag) do
		circuit, piece = c, c.Parent
	end
	check(circuit ~= nil and piece:GetAttribute("Role") == "facade", "the sign is a facade piece")
	local id = circuit:GetAttribute(Names.id)

	-- A bullet: the simulation's queue takes sign parts as they are.
	local hits = load("src/simulation/Combat/StructureHits")
	local struck = circuit:FindFirstChild("board")
	hits.queue({}, "Any", struck, struck.CFrame.Position, eye, eye)
	check(#hits.drain() == 1, "a bullet on a sign is noted")

	-- The wall behind it goes: what Support says, then what destruction does with the parts of a failed piece.
	local function pieces(): { any }
		local out = {}
		for _, model in house:GetChildren() do
			local rests = string.split(model:GetAttribute("RestsOn") or "", ",")
			local gone = model.Name == "w2_2"
			table.insert(out, {
				id = model:GetAttribute("PieceId"),
				role = model:GetAttribute("Role"),
				storey = model:GetAttribute("Storey"),
				intact = if model == piece then 0 else 1,
				remaining = if gone or model == piece then 0 else 1,
				restsOn = if rests[1] == "" then {} else rests,
			})
		end
		return out
	end
	local failed = Support.evaluate(pieces(), DestructionRules)
	check(table.find(failed, piece.Name) ~= nil, "the sign falls with its wall")

	local backup = house:Clone()
	local body = load("src/server/DestructionBody")
	body.onPartBroken(function(part, position, player)
		power.PartBroken(part, position, player)
	end)
	local rubble = roblox.Instance.new("Model")
	rubble.Parent = stage
	for _, part in circuit:GetDescendants() do
		if part:IsA("BasePart") then
			part.Position = part.CFrame.Position -- Lune parts have none; DestructionBody reads it
			part:AddTag("RubblePart")
			body.leaving(part, nil)
			part.Parent = rubble
		end
	end
	check(circuit:GetAttribute(Names.deadSince) ~= nil, "a fallen sign has no power")
	board.refresh(circuit, serverTime, clock, false, true)
	clock = frames(Config.death.seconds + 0.3, clock)
	local function alight(): (number, number)
		return lit(circuit)
	end
	local on = alight()
	check(on == 0, `{on} fallen pieces still glow`)
	power.Reset()
	check(circuit:GetAttribute(Names.deadSince) ~= nil, "a new round leaves the rubble dark")

	-- The round restores the building from its copy: the old one and the rubble go, a whole sign arrives.
	board.removeCircuit(circuit)
	for _, item in tagged(stage, Names.glowTag) do
		if item:GetAttribute(Names.id) == id then
			board.removeGlow(item)
		end
	end
	house:Destroy()
	rubble:Destroy()
	backup.Parent = stage
	power.Reset()
	for _, c in tagged(backup, Names.circuitTag) do
		circuit = c
		board.addCircuit(c, serverTime, clock)
	end
	for _, item in tagged(backup, Names.glowTag) do
		board.addGlow(item)
	end
	local back, all = alight()
	check(all > 0 and back == all, `restored sign: {back} of {all} pieces glow`)
end

-- Far signs cost nothing but the look for them.
eye = roblox.Vector3.new(0, 10, 2000)
frames(1, clock)
local strokes, writes = board.step(serverTime, clock + 1, eye, false)
check(strokes == 0 and writes == 0, "far signs stand still")

-- No pattern flashes more than three times a second, and the death show does not either.
for _, pattern in { "sequence", "chase", "buzz" } do
	for seed = 0, 19 do
		for stroke = 1, 6 do
			local rises, last = {}, 1
			for frame = 0, 1800 do
				local t = frame / 60
				local level = Patterns.level(pattern, stroke, 6, 1000 + t, seed / 20)
				if level > last then
					table.insert(rises, t)
				end
				last = level
			end
			for i = 4, #rises do
				check(rises[i] - rises[i - 3] >= 1, `{pattern} flashes too often`)
			end
		end
	end
end
for relights = 0, 2 do
	local rises, last = 1, 0
	for frame = 0, 120 do
		local level = Patterns.dying(frame / 60, relights)
		if level == nil then
			break
		end
		if level > last + 0.05 then
			rises += 1
		end
		last = level
	end
	check(rises <= Config.death.flashesPerSecond, `death with {relights} relights flashes {rises} times`)
end

-- Costs ----------------------------------------------------------------------------------------------------------
for _, kind in { "shop", "blade", "screen", "arrow", "tube", "panel" } do
	local kit = StubKit("Cost", roblox.Instance.new("Model"))
	local circuit = LiveSigns.place(kit, kind, { face = "+x", x = 0, y = 20, z = 0 })
	local gui = 0
	for _, item in circuit:GetDescendants() do
		gui += if item:IsA("SurfaceGui") then 1 else 0
	end
	print(`  {kind}: {kit.count.parts} parts, {gui} sheet, 0 lights unless asked`)
end
do
	local kit = StubKit("Cost", roblox.Instance.new("Model"))
	require("../tools/city/parts/Rails").line(kit, { { 0, 0, 0 }, { 100, 0, 0 } })
	print(`  rail: {kit.count.parts / 10} parts per 10 studs`)
end

print(`{checks} checks, {failures} failed`)
if failures > 0 then
	process.exit(1)
end
