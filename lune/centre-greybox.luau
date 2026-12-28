--!strict
-- GREYBOX play test of the centre of the big curved city (layout 2B): the plaza, the six curved buildings round it,
-- the one curved avenue with its buildings on both sides, and a row of test walls for wall runs over joints.
-- Not the city and not the match map: it has its own place. Usage: lune run centre-greybox
-- Writes build/centre-greybox.rbxm and build/world-...-centre-greybox.rbxl (through `lune run place`).
--
-- Systems that assume straight walls, and what this place does about each (read in the code, 2026-12):
--   * tools/city/kit.luau: most units place along world x and z. Not used here: tools/city-mass turns whole pieces.
--   * map-check with tools/city/geometry.luau (`Geometry.front`): world-axis boxes. Not run on this place.
--   * src/server/MapRules.server.luau: the box behind a portal gate and the four map edge walls are world-axis. It
--     only runs for a model named "City", so it is off here; the place has its own invisible edge walls.
--   * src/server/Match and Config/Maps: world-axis zones and spawns for the city. Match is left out of this place.
--   * Lifts (branch world/elevators, Shaft.luau): the car is tested and cut along world x and z. No lifts here.
--   * Breakable glass and destruction: cut per part in the part's own space; no part here is tagged "MapStructure",
--     so nothing breaks. Every curve piece will need its own structure.
--   * Portal placing and travel, and wall running, work from the hit face's own direction: used unchanged.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Curved = require("../tools/city-mass/curved")
local Curves = require("../tools/city-mass/curves")
local Draw = require("../tools/city-mass/draw")

local V, CF, C = roblox.Vector3, roblox.CFrame, roblox.Color3
local SWEEP = Curved["2b"]
local AVENUE = SWEEP.rounds[1].c -- the centre of the avenue's circle
local GROUND = 28 -- the upper level of the city; everything stands on it

local model = roblox.Instance.new("Model") :: any
model.Name = "Centre_greybox"

local function folder(name: string): any
	local f = roblox.Instance.new("Folder") :: any
	f.Name = name
	f.Parent = model
	return f
end

local group: any
local d = Draw.new(nil)
d.flush = true
-- Every part goes into the folder of the piece being drawn.
local seed = 0

local function draw(name: string): any
	group = folder(name)
	local piece = Draw.new(group)
	piece.flush = true
	d = piece
	return piece
end

-- Buildings to cross and closed masses -----------------------------------------------------------------------------
local function arc(given: any, half: number, name: string, closed: boolean?)
	local a = table.clone(given)
	local s = if half == 1 then 1 else -1
	a.c = { s * (if given.c then given.c[1] else 0), s * (if given.c then given.c[2] else 0) }
	a.a0 = given.a0 + (if half == 1 then 0 else 180)
	a.doors = { 1 } -- one way in on the closed front: the rest of it is one long wall to run on
	if closed then
		a.floors = nil
	end
	local up = if half == 1 then given.up else given.twin
	seed += 1
	draw(name)
	if a.floors then
		Curves.hall(d, a, if up then up.tone else "slate")
	end
	if up then
		Curves.mass(d, a, if a.floors then a.top + 3 else GROUND, up, seed)
	end
end

-- The plaza ring: three buildings and the same three turned by 180 degrees.
local ring = 0
for half = 1, 2 do
	for _, a in SWEEP.arcs do
		if not a.c then
			ring += 1
			local given = a
			-- Fix on the sketch's data: the avenue ran into the inner end of this building (its mouth on the plaza
			-- was closed). Shorter segments and no end wedge leave 25 studs or more.
			if math.abs(a.a0 + 68) < 0.1 then
				given = table.clone(a)
				given.step, given.head1 = 6.75, nil
			end
			arc(given, half, `PlazaRing{ring}`)
		end
	end
end

-- The avenue's two sides, to fight in; one row further in and out as closed masses, so that views end somewhere.
local bands = { [178] = "inner", [321] = "outer", [78] = "back", [450] = "back" }
local count = 0
for _, a in SWEEP.arcs do
	local band = a.c == AVENUE and bands[a.r0]
	if band then
		count += 1
		arc(a, 1, `{if band == "back" then "Closed" else "Avenue"}{count}`, band == "back")
	end
end
for _, b in SWEEP.straights do
	local band = b.c == AVENUE and bands[b.r0 - 1]
	if not band then
		continue
	end
	count += 1
	seed += 1
	draw(`{if band == "back" then "Closed" else "Avenue"}{count}`)
	local rect = { -b.w / 2, -b.l / 2, b.w / 2, b.l / 2 }
	d.frame = Curves.frame(b.c, b.a) * CF.new(0, 0, b.r0 + b.l / 2)
	local foot = GROUND
	if band ~= "back" and b.floors then
		local ax, az = b.w * 0.24, b.l * 0.2
		d.hall({
			rect = rect,
			floors = { 28, 42, 56 },
			top = 70,
			atrium = { -ax, -az, ax, az },
			bridges = { 56 },
			tone = b.up.tone,
			lobby = true,
			-- A pad on the front to the avenue; on the far side that front is the entrance hall's glass.
			pad = if band == "inner" then 2 else nil,
		})
		foot = 73
	else
		d.box("block", rect[1], GROUND, rect[2], rect[3], 70, rect[4], Draw.TONES[b.up.tone].wall)
		foot = 70
	end
	d.mass({ rect = rect, y0 = foot, y1 = b.up.top, style = b.up.style, tone = b.up.tone }, seed)
	d.frame = CF.new(0, 0, 0)
end

draw("RoundTower")
for _, q in SWEEP.rounds do
	Curves.round(d, q.c, q.r, GROUND, q.top, q.tone)
end

draw("Walkways")
for _, k in SWEEP.decks do
	if k.y0 > 60 then
		Curves.deck(d, k, { 92, 96, 104 })
	end
end
for _, k in SWEEP.bridges do
	d.frame = Curves.frame(k.c, k.a)
	d.deck(-5, k.r0, 5, k.r1, k.y or 42, { 150, 146, 138 }, 2)
	d.frame = CF.new(0, 0, 0)
end

-- The streets' paint, so that the curve reads from the ground.
draw("Streets")
local function street(c: { number }?, r0: number, r1: number, a0: number, a1: number)
	local n = math.ceil((a1 - a0) / 5)
	local step = (a1 - a0) / n
	for i = 1, n do
		d.frame = Curves.frame(c, a0 + (i - 0.5) * step)
		local w = Curves.chord(r1, step) / 2
		d.box("street", -w, GROUND - 0.2, r0, w, GROUND + 0.01, r1, { 84, 86, 92 }, { solid = false })
		for _, at in { r0 + 3, r1 - 3.8 } do
			d.box("paint", -w, GROUND, at, w, GROUND + 0.05, at + 0.8, { 196, 160, 84 }, { solid = false })
		end
	end
	d.frame = CF.new(0, 0, 0)
end
street(AVENUE, 282, 319, -108, 70)
street(nil, 197, 220, -180, 180)

-- The plaza: paving, a middle stand and four piers. All cover is architecture. The under streets are not drawn.
draw("Plaza")
for _, turn in { 0, 45, 90, 135 } do
	d.frame = CF.Angles(0, math.rad(turn), 0)
	local w = Curves.chord(111, 45) / 2
	d.box(
		"paving",
		-w,
		GROUND - 0.3,
		-111,
		w,
		GROUND + 0.02 + turn / 10000,
		111,
		{ 178, 172, 160 },
		{ solid = false }
	)
end
d.frame = CF.new(0, 0, 0)
d.box("stand", -16, GROUND, -16, 16, GROUND + 6, 16, { 92, 96, 104 })
d.ramp(-30, -8, -16, 8, GROUND, GROUND + 6, "+x")
d.ramp(16, -8, 30, 8, GROUND, GROUND + 6, "-x")
d.box("core", -5, GROUND + 6, -5, 5, GROUND + 30, 5, { 54, 60, 72 })
for _, turn in { 45, 135, 225, 315 } do
	d.frame = CF.Angles(0, math.rad(turn), 0)
	d.box("pier", -10, GROUND, 58, 10, GROUND + 18, 64, { 178, 174, 164 })
end
d.frame = CF.new(0, 0, 0)
d.point(0, GROUND, 0, 40)

-- Test walls for wall runs over joints: pieces 20 wide, turned 0 to 15 degrees. West of the plaza, outside the ring.
-- The face towards +x is the outside of the curve, the face towards -x the inside.
local RIG = { 0, 5, 7.5, 10, 15 }
local rig = draw("WallRunRig")
local RIG_X, PIECES = -290, 6
for k, step in RIG do
	local x = RIG_X - (k - 1) * 60
	local tone = Draw.TONES[({ "pale", "sand", "teal", "rust", "slate" })[k]]
	for i = 1, PIECES do
		if step == 0 then
			rig.frame = CF.new(x, 0, (i - 0.5 - PIECES / 2) * 20) * CF.Angles(0, math.rad(90), 0)
			rig.box(`wall {step}`, -10, GROUND, -2, 10, GROUND + 30, 0, tone.wall)
		else
			local r = 20 / (2 * math.tan(math.rad(step) / 2))
			rig.frame = Curves.frame({ x - r, 0 }, (i - 0.5 - PIECES / 2) * step)
			rig.box(`wall {step}`, -10, GROUND, r - 2, 10, GROUND + 30, r, tone.wall)
		end
	end
	-- One marker block per 5 degrees at the near end, to count which wall this is.
	rig.frame = CF.new(x, 0, 0)
	for n = 1, k do
		rig.box("marker", -1, GROUND, 66 + n * 4, 1, GROUND + 2, 68 + n * 4, tone.trim)
	end
end
rig.frame = CF.new(0, 0, 0)

-- Tags, materials, ground, edge and spawns -------------------------------------------------------------------------
local low, high = V.new(math.huge, 0, math.huge), V.new(-math.huge, 0, -math.huge)
local parts, pads = 0, 0
for _, p in model:GetDescendants() do
	if not p:IsA("BasePart") then
		continue
	end
	parts += 1
	if p.Name == "portal pad" then
		p:AddTag("PortalWall")
		pads += 1
	end
	-- Greybox: nothing glows.
	if p.Material == roblox.Enum.Material.Neon then
		p.Material = roblox.Enum.Material.SmoothPlastic
	end
	local half = p.Size.Magnitude / 2
	local at = p.CFrame.Position
	low = V.new(math.min(low.X, at.X - half), 0, math.min(low.Z, at.Z - half))
	high = V.new(math.max(high.X, at.X + half), 0, math.max(high.Z, at.Z + half))
end
low, high = low - V.new(30, 0, 30), high + V.new(30, 0, 30)

draw("Ground")
local nx, nz = math.ceil((high.X - low.X) / 2000), math.ceil((high.Z - low.Z) / 2000)
for i = 0, nx - 1 do
	for j = 0, nz - 1 do
		local w, l = (high.X - low.X) / nx, (high.Z - low.Z) / nz
		d.box(
			"ground",
			low.X + i * w,
			GROUND - 3,
			low.Z + j * l,
			low.X + (i + 1) * w,
			GROUND - 0.02,
			low.Z + (j + 1) * l,
			{ 120, 118, 114 }
		)
	end
end
for _, w in
	{
		{ low.X - 4, low.Z, low.X, high.Z },
		{ high.X, low.Z, high.X + 4, high.Z },
		{ low.X, low.Z - 4, high.X, low.Z },
		{ low.X, high.Z, high.X, high.Z + 4 },
	}
do
	d.box("edge", w[1], GROUND, w[2], w[3], 700, w[4], { 0, 0, 0 }, { clear = 1 })
end

local spawns = folder("Spawns")
for i, at in { { 0, 90 }, { 0, -90 }, { 90, 0 }, { -90, 0 }, { 35, 45 }, { -35, -45 } } do
	local s = roblox.Instance.new("SpawnLocation") :: any
	s.Name = `Spawn{i}`
	s.Anchored, s.CanCollide, s.CanQuery = true, false, false
	s.Neutral, s.Duration, s.Transparency = true, 0, 1
	s.Size = V.new(6, 0.2, 6)
	s.CFrame = CF.new(at[1], GROUND + 0.1, at[2])
	s.Parent = spawns
end

local total = 0
local lines = {}
for _, f in model:GetChildren() do
	local n = 0
	for _, p in f:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
		end
	end
	total += n
	table.insert(lines, `{f.Name} {n}`)
end
print(table.concat(lines, "; "))
print(`{total} parts, {pads} portal pads, ground {low} to {high}`)

if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/centre-greybox.rbxm", roblox.serializeModel({ model }))
assert(process.exec("lune", { "run", "place", "centre-greybox.project.json" }, { stdio = "forward" }).ok)
