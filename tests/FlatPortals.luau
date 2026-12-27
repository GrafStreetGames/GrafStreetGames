--!nocheck
-- Portals that face down: who reaches them and how they come out. lune run tests/FlatPortals.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Vector2 = roblox.Vector3, roblox.CFrame, roblox.Vector2
local Flat = luau.load(fs.readFile("src/simulation/Portals/Flat.luau"), {
	injectGlobals = true,
	environment = { Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame },
})()

local SIZE, REACH = Vector2.new(6.5, 9), 2.4
local PANEL_Y = 57.1
local function portalAt(x)
	return CFrame.lookAlong(Vector3.new(x, PANEL_Y, 0), -Vector3.yAxis, -Vector3.zAxis)
end
local function near(a, b, message, tolerance)
	assert(math.abs(a - b) < (tolerance or 0.01), `{message}: expected {b}, got {a}`)
end

-- Straight up at a moving portal: one trip at every frame rate and speed, at the centre and the edge, not outside.
for _, dt in { 1 / 30, 1 / 60, 1 / 120 } do
	for _, speed in { 5, 20, 50, 100, 200 } do
		for _, carried in { 0, 26, 40 } do
			for _, case in { { 0, true }, { 3.4, true }, { 6, false } } do
				local across, expected = case[1], case[2]
				local y, trips = PANEL_Y - 12, 0
				-- The body moves with the portal sideways, so it keeps its place across it.
				local x, portalX = across, 0
				for _ = 1, 1000 do
					x, portalX = x + carried * dt, portalX + carried * dt
					local reached = Flat.contact(
						portalAt(portalX),
						SIZE,
						Vector3.new(x, y, 0),
						Vector3.new(carried, speed, 0),
						Vector3.new(carried, 0, 0),
						dt,
						REACH
					)
					if reached then
						trips += 1
						assert(PANEL_Y - y >= REACH - 0.01, `head in the hull at {speed} and {dt}`)
						break
					end
					y += speed * dt
					if y > PANEL_Y + 5 then
						break
					end
				end
				assert(
					trips == (if expected then 1 else 0),
					`{trips} trips at {speed}, {carried}, {across}, {dt}`
				)
			end
		end
	end
end

local function contact(position, velocity, carried)
	return Flat.contact(portalAt(0), SIZE, position, velocity, carried or Vector3.zero, 1 / 60, REACH)
end
assert(not contact(Vector3.new(0, PANEL_Y + 3, 0), Vector3.zero), "a rider on the deck tripped")
assert(not contact(Vector3.new(0, PANEL_Y - 2, 0), Vector3.new(0, -8, 0)), "a body falling away tripped")
assert(contact(Vector3.new(0, PANEL_Y - 2, 0), Vector3.zero, Vector3.new(26, 0, 0)), "resting under it")

-- Out: straight, as fast as in and never below the least, inside the oval and clear of the panel.
local down = portalAt(10)
near(Flat.exitVelocity(down, Vector3.new(0, 2, 0), 8).Y, -8, "least speed")
near(Flat.exitVelocity(down, Vector3.new(30, 40, 0), 8).Y, -50, "speed kept")
local gate = CFrame.lookAlong(Vector3.new(0, 5, 0), Vector3.xAxis)
near(Flat.exitVelocity(gate, Vector3.new(0, 40, 0), 8).X, 40, "out of a gate, level")
for _, at in { Vector3.zero, Vector3.new(3.4, 0, 0), Vector3.new(0, -4.5, 0), Vector3.new(-9, 9, 0) } do
	local out = Flat.exitBelow(down, SIZE, at, 2.5)
	near(out.Y, PANEL_Y - 2.5, "below the plane")
	local x, z = out.X - 10, out.Z
	assert((x / 2.25) ^ 2 + (z / 3.5) ^ 2 <= 1.001, `outside the oval: {out}`)
	assert(
		not Flat.contact(down, SIZE, out, Vector3.new(0, -8, 0), Vector3.zero, 1 / 60, REACH),
		"trips again"
	)
end

-- The look: level out of a gate, along the nose and 60 degrees down under a shuttle, for every heading.
for _, degrees in { 0, 90, 180, 270 } do
	local turn = CFrame.Angles(0, math.rad(degrees), 0)
	local under = turn * portalAt(0)
	local face = Flat.face(under, -60)
	near(face.Y, -math.sin(math.rad(60)), "pitch")
	near(Vector3.new(face.X, 0, face.Z).Unit:Dot(turn * -Vector3.zAxis), 1, "along the nose")
	local out = turn * gate
	near(Flat.face(out, -60):Dot(out.LookVector), 1, "out of the gate")
end

-- Two places, the nearer first.
near(Flat.slots(3.5, -1)[1].X, -3.5, "nearer place")
near(Flat.slots(3.5, -1)[2].X, 3.5, "other place")
print("Flat portal checks passed")
