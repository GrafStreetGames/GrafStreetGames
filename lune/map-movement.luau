-- A calculation, not a playtest: how the movement numbers of src/shared/Config/MovementConfig fit the baked map.
-- Usage: lune run map-movement [model file].
local Geometry = require("../tools/city/geometry")
local Movement = require("../src/shared/Config/MovementConfig")
local fs = require("@lune/fs")
local process = require("@lune/process")
local r = require("@lune/roblox")

local V = r.Vector3
local model = r.deserializeModel(fs.readFile(process.args[1] or "assets/maps/City.rbxm"))[1]
local solids = Geometry.collect(model, function(p)
	return p.CanCollide
end)

-- Gravity is the Roblox default, which the config does not set.
local G = 196.2
local SPRINT, JUMP, MAX_SLOPE = Movement.SprintSpeed, Movement.JumpSpeed, Movement.MaxSlopeDeg
local KICK_OUT, KICK_UP = Movement.WallJumpImpulse, Movement.WallJumpUp

local function height(up: number): number
	return up * up / (2 * G)
end
local function airtime(up: number): number
	return 2 * up / G
end
local function tenth(value: number): number
	return math.round(value * 10) / 10
end
local enter = SPRINT + Movement.SlideImpulse
local slideTime = math.min(Movement.SlideDuration, (enter - Movement.SlideExitSpeed) / Movement.SlideFriction)
local slide = enter * slideTime - Movement.SlideFriction / 2 * slideTime * slideTime
local flight = Movement.FuelCapacity / Movement.FuelDrain
print(
	`jump: {tenth(height(JUMP))} high, {math.round(SPRINT * airtime(JUMP))} far at a sprint (level landing)`
)
print(`jetpack: {tenth(flight)} s of thrust, about {math.round(Movement.JetRiseSpeed * flight)} up`)
print(
	`wall jump: {tenth(height(KICK_UP))} high, {tenth(KICK_OUT * airtime(KICK_UP))} out before falling back to the start height`
)
print(
	`one wall run: at most {math.round(Movement.WallRunSpeed * Movement.WallRunDuration)} studs in {Movement.WallRunDuration} s`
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
print(`\nslopes (walkable up to {MAX_SLOPE} degrees):`)
for name, angle in steep do
	local downhill = Movement.SlideSlopeBoost * G * math.sin(math.rad(angle)) - Movement.SlideFriction
	print(
		`  {name}: {math.round(angle)} degrees{if angle > MAX_SLOPE then " TOO STEEP" else ""}, a slide down gains {math.round(
			downhill
		)} studs/s each second, up to {Movement.SlideMaxSpeed}`
	)
end

-- Each wall run: time along it, and the nearest wall opposite that a kick could reach.
print("\nwall runs (length, nearest solid opposite):")
local reach = KICK_OUT * airtime(KICK_UP)
local most = Movement.WallRunSpeed * Movement.WallRunDuration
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
		`  {w.Name} at {math.round(at.X)}, {math.round(at.Z)}: {long} long{if long > most
			then " (longer than one run)"
			else ""}, `
			.. (
				if near == math.huge
					then "nothing within 40"
					else `{near} to the nearest solid{if near <= reach
						then " (kick reaches)"
						else " (needs the jetpack or air control)"}`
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
