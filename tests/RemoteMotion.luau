--!strict
-- Other players drawn between arriving positions. Run with lune run tests/RemoteMotion.luau.
local Config = require("../src/shared/Config/RemoteSmoothing")
local RemoteMotion = require("../src/shared/RemoteMotion")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local FRAME = 1 / 60
local SPEED = 40

-- A runner along X. States arrive unevenly (every 2 frames, sometimes 3 or 1); the server time comes with them.
local function run(gaps: { number }, frames: number)
	local clock, track = { time = nil }, RemoteMotion.track()
	local stamp, position = 0, Vector3.new(0, 0, 0)
	local index, wait = 0, 0
	local drawn: { { x: number, at: number } } = {}
	for frame = 1, frames do
		if wait == 0 then
			index += 1
			wait = gaps[(index - 1) % #gaps + 1]
			stamp = frame * FRAME
			position = Vector3.new(SPEED * stamp, 0, 0)
		end
		wait -= 1
		local now = RemoteMotion.advance(clock, stamp, FRAME, Config)
		RemoteMotion.push(track, stamp, position, 0, Config)
		table.insert(drawn, { x = (RemoteMotion.sample(track, now) :: any).X, at = now })
	end
	return drawn
end

local drawn = run({ 2, 2, 3, 2, 1, 2, 3 }, 400)
local still, largest = 0, 0
for i = 60, #drawn do
	local step = drawn[i].x - drawn[i - 1].x
	assert(step >= -1e-3, "a runner must never go back")
	assert(drawn[i].at >= drawn[i - 1].at, "playback time must never go back")
	largest = math.max(largest, step)
	if step < 0.05 then
		still += 1
	end
	-- The time reported to the server is the time drawn: the gap between the two is what hit tests see.
	assert(
		math.abs(drawn[i].x - SPEED * drawn[i].at) < 0.05,
		"drawn body is not where it was at the view time"
	)
end
print(`uneven arrivals: still {still} frames, largest step {largest} (a smooth one is {SPEED * FRAME})`)
assert(still == 0, "frames standing still")
assert(largest < SPEED * FRAME * 1.5, "jumps")

-- A stall: hold at the last known position, never guess beyond it.
local clock, track = { time = nil }, RemoteMotion.track()
RemoteMotion.push(track, 1, Vector3.new(0, 0, 0), 0, Config)
RemoteMotion.push(track, 1.033, Vector3.new(1, 0, 0), 0, Config)
RemoteMotion.advance(clock, 1.033, FRAME, Config)
for _ = 1, 30 do
	assert(RemoteMotion.advance(clock, 1.033, FRAME, Config) <= 1.033)
end
assert((RemoteMotion.sample(track, 2) :: any).X == 1)

-- Standing, then setting off: no slow glide across the whole time they stood.
track = RemoteMotion.track()
for i = 0, 120 do
	RemoteMotion.push(track, i * FRAME, Vector3.new(0, 0, 0), 0, Config)
end
RemoteMotion.push(track, 2.033, Vector3.new(2, 0, 0), 0, Config)
assert((RemoteMotion.sample(track, 1.9) :: any).X == 0)

-- A long silence with no frames of its own (a hitch) still starts from just before the new position.
track = RemoteMotion.track()
RemoteMotion.push(track, 0, Vector3.new(0, 0, 0), 0, Config)
RemoteMotion.push(track, 3, Vector3.new(2, 0, 0), 0, Config)
assert((RemoteMotion.sample(track, 2.9) :: any).X == 0)

-- Teleports snap: a long jump, and a portal trip however short.
for _, case in { { to = 100, key = 0 }, { to = 2, key = 1 } } do
	track = RemoteMotion.track()
	RemoteMotion.push(track, 1, Vector3.new(0, 0, 0), 0, Config)
	RemoteMotion.push(track, 1.033, Vector3.new(case.to, 0, 0), case.key, Config)
	assert((RemoteMotion.sample(track, 1.01) :: any).X == case.to, "teleports must snap")
end

-- A clock that is far off starts again at its target.
clock = { time = 1 }
assert(RemoteMotion.advance(clock, 10, FRAME, Config) == 10 - Config.Delay)
print("remote motion: ok")
