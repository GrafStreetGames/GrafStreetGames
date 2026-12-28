--!strict
-- lune run tests/KatanaPose
local blade = require("../src/shared/Config/Weapons/Katana")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local tuning = require("../src/shared/Config/Specials").Katana
local contact = tuning.delay
local draw = require("../src/client/Combat/Flair/Katana").draw
local period = 60 / blade.rpm
local CF = roblox.CFrame
local V = roblox.Vector3.new
local sample =
	luau.load(fs.readFile("src/client/Combat/Flair/Sample.luau"), { environment = { CFrame = CF } })()
local pose = luau.load(fs.readFile("src/client/Combat/KatanaPose.luau"), {
	environment = {
		CFrame = CF,
		Vector3 = roblox.Vector3,
		script = { Parent = { Flair = { Sample = sample } } },
		require = function(module)
			return module
		end,
	},
	injectGlobals = true,
})()
local ready = pose.pose(math.huge, 0, 0)
local guard = pose.pose(math.huge, 0, 0, nil, 1)
local tip = V(0, 0.2, -3.75)
local pommel = V(0, 0, 0.825)
local edge = V(0, 0, -2)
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
local function check(combo, interval)
	local prior = if combo == 1 then 3 else combo - 1
	local function swing(age)
		if age < 0 then
			return pose.pose(interval + age, prior, 0)
		end
		return pose.pose(age, combo, 0, interval)
	end
	near(swing(0), pose.pose(interval, prior, 0))
	local h = 0.00025
	local a, b, c = swing(-h), swing(0), swing(h)
	assert(((c.Position - b.Position) - (b.Position - a.Position)).Magnitude / h < 0.5, "wrist velocity jump")
	assert(((c * edge - b * edge) - (b * edge - a * edge)).Magnitude / h < 2, "edge velocity jump")
	near(swing(pose.duration), ready)
	near(swing(pose.duration - 0.0001), ready)
	local hit = swing(contact) * edge
	peakContact = math.max(peakContact, math.sqrt(hit.X * hit.X + hit.Y * hit.Y))
	local delta = swing(contact + 0.01) * edge - swing(contact - 0.01) * edge
	if combo == 1 then
		assert(delta.X < 0 and delta.Y < -0.2, "descending cut")
	elseif combo == 2 then
		assert(delta.X > 0 and delta.Y > 0.2, "rising cut")
	else
		assert(delta.X < -0.4 and math.abs(delta.Y) < 0.08, "level cut")
	end
	near(swing(contact), pose.pose(contact, combo, 0, interval, 1, math.huge, 0))
	for _, hz in { 30, 60, 120, 144 } do
		local prev = swing(-1 / hz)
		for i = 0, math.ceil(pose.duration * hz) do
			local t = i / hz
			local p = swing(t)
			clearance(p)
			clearance(pose.pose(t, combo, 0, interval, 0, nil, t - contact))
			if hz == 60 then
				peakAngle = math.max(peakAngle, turn(prev, p))
				peakStep = math.max(peakStep, (prev.Position - p.Position).Magnitude)
			end
			prev = p
		end
	end
end
for _, interval in
	{ period - 1 / 30, period, period + 1 / 60, period + 0.075, pose.duration, 0.84, math.huge }
do
	for combo = 1, 3 do
		check(combo, interval)
	end
end
for tick = 0, 720 do
	local phase = tick / 720
	local current = ready * sample(draw, phase)
	clearance(current)
	clearance(pose.pose(math.huge, 0, phase))
	clearance(pose.pose(math.huge, 0, 0, nil, phase))
	clearance(pose.pose(math.huge, 0, 0, nil, 1, phase))
	local duration = blade.equipTime / 0.78
	local previous = ready * sample(draw, math.max(0, phase - 1 / (60 * duration)))
	peakDraw = math.max(peakDraw, turn(previous, current))
end
near(ready * sample(draw, 1), ready)
near(guard, pose.pose(0, 1, 0, nil, 1))
near(guard, pose.pose(math.huge, 0, 0, nil, 1, 0))
near(guard, pose.pose(math.huge, 0, 0, nil, 1, 0.25))
assert(turn(guard, ready) > 30)
assert((pose.pose(math.huge, 0, 0, nil, 1, 0.039).Position - guard.Position).Magnitude > 0.1, "parry recoil")
assert(
	turn(pose.pose(contact + 0.032, 1, 0, nil, 0, nil, 0.032), pose.pose(contact + 0.032, 1, 0)) > 2,
	"hit reaction"
)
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
