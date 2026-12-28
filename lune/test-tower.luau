-- The falling tower's pose maths and its recorded shatter. Usage: lune run test-tower
local Config = require("../src/shared/Config/TowerCollapse")
local Recording = require("../src/shared/Destruction/TowerRecording")
local TowerFall = require("../src/shared/Destruction/TowerFall")
local process = require("@lune/process")

local failed = 0
local function check(ok: boolean, what: string)
	if not ok then
		failed += 1
		print(`FAILED {what}`)
	end
end

for _, side in { "W", "E" } do
	local plan = if side == "W" then Config.west else Config.east
	for index, band in plan do
		local blade = if side == "W" then Config.blades.west else Config.blades.east
		local b = {
			side = side,
			index = index,
			x = (blade.x0 + blade.x1) / 2,
			y = (band.low + math.min(band.high, 377)) / 2,
			halfX = 16,
			halfY = (math.min(band.high, 377) - band.low) / 2,
		}
		local start = TowerFall.pose(Config, b, 0)
		check(
			math.abs(start.x - b.x) < 1e-6 and math.abs(start.y - b.y) < 1e-6,
			`{side}{index} starts where built`
		)
		local strike = TowerFall.strikeTime(Config, b)
		local last = TowerFall.pose(Config, b, strike)
		local after = TowerFall.pose(Config, b, strike + 5)
		check(last.x == after.x and last.y == after.y, `{side}{index} stays after its strike`)
		check(last.x >= -100, `{side}{index} strikes no farther than x -100`)
		-- no jumps
		local before = start
		for t = 0.05, strike, 0.05 do
			local now = TowerFall.pose(Config, b, t)
			check(
				math.abs(now.x - before.x) < 20 and math.abs(now.y - before.y) < 20,
				`{side}{index} jumps at {t}`
			)
			before = now
		end
	end
end

local shards = 0
for name, text in Recording.shards do
	shards += 1
	local count = 0
	for _ in string.gmatch(text, "-?%d+") do
		count += 1
	end
	check(count % 6 == 0 and count > 0, `{name} has whole samples`)
end
check(shards > 100, "the recording has the shards")

if failed > 0 then
	process.exit(1)
end
print(`tower: all passed ({shards} shards)`)
