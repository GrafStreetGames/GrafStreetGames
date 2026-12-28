-- Checks the contracts of a baked city map: portal surfaces, wall runs, spawns and falls.
-- Usage: lune run map-check [model file]. Run it on every new bake. See docs/MAP.md.
local Geometry = require("../tools/city/geometry")
local Relief = require("../tools/city/relief")
local checkPads = require("../tools/city/check/Pads")
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")
local serde = require("@lune/serde")

local V = r.Vector3
local path = process.args[1] or "assets/maps/City.rbxm"
local model = r.deserializeModel(fs.readFile(path))[1]
local killHeight = tonumber(fs.readFile("src/shared/Config/Maps/City.luau"):match("KillHeight = (%-?%d+)"))
assert(killHeight, "no KillHeight in the map config")

-- What a whole map holds. The plan has the north half only, and gates and wall runs are on two levels.
local plan = serde.decode("json", fs.readFile("tools/city/plan.json"))
local EXPECTED = {
	{ name = "gate panels", count = #plan.gates * 2 * 2 },
	{ name = "shuttle panels", count = 4 },
	{ name = "wall runs", count = #plan.wallRuns * 2 * 2 },
	-- One place per player of a team of 15, in both bases.
	{ name = "enabled spawns", count = 30 },
}

local solids = Geometry.collect(model, function(p)
	return p.CanCollide
end)
local failures, portals, runs, spawns = {}, {}, {}, {}
local function fail(part, why: string)
	local at = part.CFrame.Position
	table.insert(failures, `{part.Name} at {math.round(at.X)}, {math.round(at.Y)}, {math.round(at.Z)}: {why}`)
end
local function describe(s): string
	return `{s.part.Parent.Name}/{s.part.Name}`
end

for _, item in model:GetDescendants() do
	if not item:IsA("BasePart") then
		continue
	end
	if item:HasTag("PortalSurface") then
		table.insert(portals, item)
	elseif item:HasTag("WallRun") then
		table.insert(runs, item)
	elseif item:IsA("SpawnLocation") then
		table.insert(spawns, item)
	end
end

-- Something solid right behind the whole face.
local function thickness(part, front): number
	local size = part.Size
	if part:GetAttribute("Pad") ~= nil then
		return math.abs(front:Dot(part.CFrame.LookVector)) * size.Z
	end
	return math.abs(front.X) * size.X + math.abs(front.Y) * size.Y + math.abs(front.Z) * size.Z
end

local function backed(part, step: number): number
	local front = part:GetAttribute("Front")
	local size = part.Size
	local pad = part:GetAttribute("Pad") ~= nil
	local up = if pad then part.CFrame.UpVector else V.new(0, 1, 0)
	local across = up:Cross(front)
	local wide = if pad
		then part:GetAttribute("Width")
		else math.abs(across.X) * size.X + math.abs(across.Z) * size.Z
	local thin = thickness(part, front)
	local holes = 0
	for u = -wide / 2 + 0.5, wide / 2 - 0.5, step do
		for v = -size.Y / 2 + 0.5, size.Y / 2 - 0.5, step do
			local at = part.CFrame.Position + across * u + up * v - front * (thin / 2 + 0.25)
			if not Geometry.hits(solids, Geometry.box(at, V.new(0.2, 0.2, 0.2)), part) then
				holes += 1
			end
		end
	end
	return holes
end

for _, p in portals do
	local front, width, height = p:GetAttribute("Front"), p:GetAttribute("Width"), p:GetAttribute("Height")
	local depth, pair, moving = p:GetAttribute("ClearDepth"), p:GetAttribute("Pair"), p:GetAttribute("Moving")
	if not front or not width or not height or not depth or not pair or moving == nil then
		fail(p, "missing Front, Width, Height, ClearDepth, Pair or Moving")
		continue
	end
	local size = p.Size
	local thin = thickness(p, front)
	if math.abs(front.Magnitude - 1) > 0.01 or thin > 0.5 then
		fail(p, "Front does not point out of the flat side")
	end
	local sides = { size.X, size.Y, size.Z }
	table.sort(sides)
	if
		math.abs(sides[3] - math.max(width, height)) > 0.1
		or math.abs(sides[2] - math.min(width, height)) > 0.1
	then
		fail(p, "Width and Height do not match the part")
	end
	local blocker = Geometry.hits(solids, Geometry.front(p, 0.05, 6), p)
	if blocker then
		fail(p, `{describe(blocker)} is within 6 studs in front`)
	end
	if depth < 6 then
		fail(p, `ClearDepth is only {depth}`)
	end
	if not moving then
		local holes = backed(p, 2)
		if holes > 0 then
			fail(p, `{holes} points with nothing solid behind`)
		end
	end
	for _, other in portals do
		local samePad = p:GetAttribute("Pad") ~= nil
			and other:GetAttribute("Pad") == p:GetAttribute("Pad")
			and other.Parent == p.Parent
		if other ~= p and not samePad and Geometry.overlaps(Geometry.solid(p), Geometry.solid(other)) then
			fail(p, "overlaps another portal surface")
		end
	end
end

checkPads(model, fail)

local shortest, longest = math.huge, 0
for _, w in runs do
	local front = w:GetAttribute("Front")
	if not front or front.Y ~= 0 or math.abs(front.Magnitude - 1) > 0.01 then
		fail(w, "Front is missing or not level")
		continue
	end
	if w.CanCollide or w.CanQuery then
		fail(w, "the marker is solid, so it would take portals and shots instead of the wall behind it")
	end
	local long = math.max(w.Size.X, w.Size.Z)
	shortest, longest = math.min(shortest, long), math.max(longest, long)
	local blockers, seen = {}, {}
	local probe = Geometry.front(w, 0.3, 4, 0.1)
	for _, s in solids do
		if s.part ~= w and Geometry.overlaps(probe, s) and not seen[describe(s)] then
			seen[describe(s)] = true
			table.insert(blockers, describe(s))
		end
	end
	if #blockers > 0 then
		fail(w, `blocked within 4 studs by {table.concat(blockers, ", ")}`)
	end
	local holes = backed(w, 2)
	if holes > 0 then
		fail(w, `{holes} points with nothing solid behind`)
	end
end

for _, s in spawns do
	local above = Geometry.box(s.CFrame.Position + V.new(0, 3.5, 0), V.new(s.Size.X, 6, s.Size.Z))
	local blocker = Geometry.hits(solids, above, s)
	if blocker then
		fail(s, `{describe(blocker)} is in the way above`)
	end
	if not Geometry.hits(solids, Geometry.box(s.CFrame.Position - V.new(0, 0.5, 0), V.new(1, 0.6, 1)), s) then
		fail(s, "no floor below")
	end
end

-- Portals go only on what is tagged PortalWall: the gate panels and nothing else, and never inside a base.
for _, p in model:GetDescendants() do
	if not p:IsA("BasePart") or not p:HasTag("PortalWall") then
		continue
	end
	local at = p.CFrame.Position
	if not p:HasTag("PortalSurface") or p:GetAttribute("Moving") ~= false then
		fail(p, "PortalWall on something that is not a gate panel")
	end
	if not p.CanCollide or not p.CanQuery or not p.Anchored then
		fail(p, "a portal wall has to be solid, queryable and anchored")
	end
	if math.abs(at.X) <= 70 and math.abs(at.Z) >= 372 and math.abs(at.Z) <= 480 then
		fail(p, "a portal wall inside a base")
	end
end

-- Wall runs ride clear of relief they can read: every bit of it on a runnable wall has to be tagged.
local relief = Relief.scan(model)
for _, found in relief.static do
	if not found.part:HasTag(Relief.tag) then
		fail(found.part, `wall relief {math.round(found.out * 100) / 100} deep without the {Relief.tag} tag`)
	end
end
for _, part in Relief.unmarked(relief) do
	fail(part, `deeper than relief without the {Relief.deepTag} tag`)
end
for _, found in Relief.uncovered(model, relief) do
	local at = found.box.min
	table.insert(failures, `{found.part.Name} near {at[1]}, {at[2]}, {at[3]}: moving relief without its box`)
end
for _, found in relief.open do
	local at = found.box.min
	table.insert(
		failures,
		`{found.part.Name} near {math.round(at[1])}, {math.round(at[2])}, {math.round(at[3])}: {math.round(
			found.out * 10
		) / 10} deep and not solid where a run passes (most {Relief.max}: pull it in or make it solid)`
	)
end
for _, found in relief.marked do
	local at = found.box.min
	table.insert(
		failures,
		`{found.part.Name} near {math.round(at[1])}, {math.round(at[2])}, {math.round(at[3])}: {math.round(
			found.out * 10
		) / 10} deep on a marked wall run (most {Relief.marked})`
	)
end
print(
	`wall relief: {#relief.static} parts, {#relief.movers} moving; {#relief.deep} non-solid parts deeper than {Relief.max} (hidden at the camera)`
)

local found = { ["gate panels"] = 0, ["shuttle panels"] = 0, ["wall runs"] = #runs, ["enabled spawns"] = 0 }
for _, p in portals do
	if p:GetAttribute("Moving") == true then
		found["shuttle panels"] += 1
	else
		-- A bent pad counts once.
		if (p:GetAttribute("Piece") or 1) == 1 then
			found["gate panels"] += 1
		end
		-- The tag the portal code reads once only marked walls take portals.
		if not p:HasTag("PortalWall") then
			fail(p, "a gate panel without the PortalWall tag")
		end
	end
end
for _, s in spawns do
	if s.Enabled then
		found["enabled spawns"] += 1
	end
end
for _, expected in EXPECTED do
	if found[expected.name] ~= expected.count then
		table.insert(failures, `the map has {found[expected.name]} {expected.name}, not {expected.count}`)
	end
end

local lowest = math.huge
for _, s in solids do
	lowest = math.min(lowest, s.at.Y + s.reach.Y)
	if s.at.Y + s.reach.Y < killHeight then
		fail(s.part, "a solid top lies below the kill height, so a player could stand there")
	end
end

print(
	`{path}: {#portals} portal surfaces, {#runs} wall runs ({shortest} to {longest} long), {#spawns} spawns, lowest solid top {lowest}, kill height {killHeight}`
)
if #failures > 0 then
	for _, line in failures do
		print("FAIL " .. line)
	end
	print(`{#failures} failures`)
	process.exit(1)
end
print("Map checks passed.")
