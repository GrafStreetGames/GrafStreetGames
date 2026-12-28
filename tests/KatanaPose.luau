--!strict
-- lune run tests/KatanaPose
local blade = require("../src/shared/Config/Weapons/Katana")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local contact = require("../src/shared/Config/Specials").Katana.delay
local draw = require("../src/client/Combat/Flair/Katana").draw
local period = 60 / blade.rpm
local CF = roblox.CFrame
local V = roblox.Vector3.new
local sample =
	luau.load(fs.readFile("src/client/Combat/Flair/Sample.luau"), { environment = { CFrame = CF } })()
local pose = luau.load(fs.readFile("src/client/Combat/KatanaPose.luau"), {
	environment = {
		CFrame = CF,
		script = { Parent = { Flair = { Sample = sample } } },
		require = function(module)
			return module
		end,
	},
	injectGlobals = true,
})()
local guard = pose.pose(math.huge, 0, 0)
local tip = V(0, 0.2, -3.75)
local pommel = V(0, 0, 0.825)
local function turn(a, b)
	local _, angle = a:ToObjectSpace(b):ToAxisAngle()
	return math.deg(angle)
end
local function near(a, b)
	assert((a.Position - b.Position).Magnitude < 1e-5 and turn(a, b) < 0.05, "grip jump")
end
local function clearance(p)
	assert(math.max((p * tip).Z, (p * pommel).Z) < -0.65, "blade intersects camera")
end
local peakAngle, peakStep, peakDraw, peakContact = 0, 0, 0, 0
local function check(shot, interval)
	local function swing(age)
		if age < 0 then
			return pose.pose(interval + age, shot - 1, 0)
		end
		return pose.pose(age, shot, 0, interval)
	end
	near(swing(0), pose.pose(interval, shot - 1, 0))
	-- A queued cut inherits the previous swing's velocity through the transition.
	local h = 0.00025
	local a, b, c = swing(-h), swing(0), swing(h)
	assert(((c.Position - b.Position) - (b.Position - a.Position)).Magnitude / h < 0.5, "wrist velocity jump")
	local edge = V(0, 0, -2)
	assert(((c * edge - b * edge) - (b * edge - a * edge)).Magnitude / h < 2, "edge velocity jump")
	near(swing(pose.duration), guard)
	near(swing(pose.duration - 0.0001), guard)
	local hit = swing(contact) * V(0, 0, -2)
	peakContact = math.max(peakContact, math.sqrt(hit.X * hit.X + hit.Y * hit.Y))
	local sign = if shot % 2 == 1 then -1 else 1
	for _, offset in { -0.01, 0.01 } do
		assert((swing(contact + offset) * tip).X * sign * offset > 0, "alternate cutting direction")
	end
	for _, hz in { 30, 60, 120, 144 } do
		local prev = swing(-1 / hz)
		for i = 0, math.ceil(pose.duration * hz) do
			local p = swing(i / hz)
			clearance(p)
			if hz == 60 then
				peakAngle = math.max(peakAngle, turn(prev, p))
				peakStep = math.max(peakStep, (prev.Position - p.Position).Magnitude)
			end
			prev = p
		end
	end
end
for _, interval in { period - 1 / 30, period, period + 1 / 60, period + 0.075, math.huge } do
	for shot = 1, 2 do
		check(shot, interval)
	end
end
for tick = 0, 720 do
	local phase = tick / 720
	local current = guard * sample(draw, phase)
	clearance(current)
	clearance(pose.pose(math.huge, 0, phase))
	local duration = blade.equipTime / 0.78
	local previous = guard * sample(draw, math.max(0, phase - 1 / (60 * duration)))
	peakDraw = math.max(peakDraw, turn(previous, current))
end
near(guard * sample(draw, 1), guard)
print(
	string.format(
		"Katana | max step at 60 Hz %.3f studs %.2f deg | draw %.2f deg | central contact %.5f studs",
		peakStep,
		peakAngle,
		peakDraw,
		peakContact
	)
)
assert(peakStep < 0.29 and peakAngle < 21, "cut moved too far in one frame")
assert(peakDraw < 16 and peakContact < 0.01, "draw or contact drift")
