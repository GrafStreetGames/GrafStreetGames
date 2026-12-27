-- A calculation, not a playtest: how the proposed movement numbers of docs/MOVEMENT_SPEC.md fit the baked map.
-- Usage: lune run map-movement [model file]. The movement code does not exist yet.
local Geometry = require("../tools/city/geometry")
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")

local V = r.Vector3
local model = r.deserializeModel(fs.readFile(process.args[1] or "assets/maps/City.rbxm"))[1]
local solids = Geometry.collect(model, function(p)
	return p.CanCollide
end)

-- Spec values. Gravity is the Roblox default, which the spec does not set.
local G = 196.2
local WALK, SPRINT, JUMP, KICK_OUT, KICK_UP, MAX_SLOPE = 24, 36, 50, 38, 48, 48
local BURST_UP, BURST_MAX = 42, 65
local SLIDE_IMPULSE, SLIDE_FRICTION, SLIDE_EXIT, SLIDE_TIME, SLIDE_BOOST = 8, 24, 16, 0.9, 1.15
local SLIDE_CAP = 64

local function height(up: number): number
	return up * up / (2 * G)
end
local function airtime(up: number): number
	return 2 * up / G
end
local slideTime = math.min(SLIDE_TIME, (SPRINT + SLIDE_IMPULSE - SLIDE_EXIT) / SLIDE_FRICTION)
local slide = (SPRINT + SLIDE_IMPULSE) * slideTime - SLIDE_FRICTION / 2 * slideTime * slideTime
print(
	`jump: {math.round(height(JUMP) * 10) / 10} high, gap {math.round(WALK * airtime(JUMP))} walking, {math.round(
		SPRINT * airtime(JUMP)
	)} sprinting (level landing)`
)
print(
	`jump, then burst at the top: {math.round((height(JUMP) + height(BURST_UP)) * 10) / 10} high; burst at once: {math.round(
		height(math.min(BURST_MAX, JUMP + BURST_UP)) * 10
	) / 10}`
)
print(
	`wall kick from rest: {math.round(height(KICK_UP) * 10) / 10} high, {math.round(
		KICK_OUT * airtime(KICK_UP) * 10
	) / 10} out before falling back to the start height`
)
print(`flat slide from a sprint: {math.round(slide)} studs in {math.round(slideTime * 100) / 100} s`)

-- Steepness of every flight and ramp.
local steep: { [string]: number } = {}
for _, p in model:GetDescendants() do
	if p:IsA("BasePart") and (p.Name:match(" slope$") or p.Name == "tunnel ramp") then
		local size, cf = p.Size, p.CFrame
		local angle
		if p:IsA("WedgePart") then
			angle = math.deg(math.atan2(size.Y, size.Z))
		else
			angle = math.deg(math.asin(math.abs(cf.LookVector.Y)))
		end
		steep[p.Name] = angle
	end
end
print("\nslopes (walkable up to 48 degrees):")
for name, angle in steep do
	local downhill = SLIDE_BOOST * G * math.sin(math.rad(angle)) - SLIDE_FRICTION
	print(
		`  {name}: {math.round(angle)} degrees{if angle > MAX_SLOPE then " TOO STEEP" else ""}, a slide down gains {math.round(
			downhill
		)} studs/s each second, up to {SLIDE_CAP}`
	)
end

-- Each wall run: time along it, and the nearest wall opposite that a kick could reach.
print("\nwall runs (length, seconds at sprint, nearest solid opposite):")
local reach = KICK_OUT * airtime(KICK_UP)
for _, w in model:GetDescendants() do
	if not (w:IsA("BasePart") and w:HasTag("WallRun")) then
		continue
	end
	local front = w:GetAttribute("Front")
	local across = V.new(0, 1, 0):Cross(front)
	local long = math.max(w.Size.X, w.Size.Z)
	local near = math.huge
	for u = -long / 2 + 3, long / 2 - 3, 6 do
		for d = 1, 40 do
			local at = w.CFrame.Position + across * u + front * d
			if Geometry.hits(solids, Geometry.box(at, V.new(1, 4, 1)), w) then
				near = math.min(near, d)
				break
			end
		end
	end
	local at = w.CFrame.Position
	print(
		`  {w.Name} at {math.round(at.X)}, {math.round(at.Z)}: {long} long, {math.round(long / SPRINT * 10) / 10} s, `
			.. (
				if near == math.huge
					then "nothing within 40"
					else `{near} to the nearest solid{if near <= reach
						then " (kick reaches)"
						else " (needs a burst or air control)"}`
			)
	)
end

print("\nlevel drops (fall time and speed at the bottom):")
for _, drop in
	{
		{ "promenade to street", 28 },
		{ "ring to plaza", 60 },
		{ "promenade to plaza", 52 },
		{ "street to plaza", 24 },
	}
do
	local name, h = drop[1] :: string, drop[2] :: number
	print(
		`  {name}: {h} studs, {math.round(math.sqrt(2 * h / G) * 100) / 100} s, {math.round(
			math.sqrt(2 * G * h)
		)} studs/s`
	)
end
