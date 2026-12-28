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

-- Who the rubble kills, on the cut tower itself: a grid of bodies standing on the street under the fall.
local Tower = require("../tools/destruction/tower")
local TowerKill = require("../src/shared/Destruction/TowerKill")
local TowerPlayback = require("../src/shared/Destruction/TowerPlayback")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local V, CF = roblox.Vector3, roblox.CFrame

local city = roblox.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1]
local tower, built = Tower.build(city)
local falling: { any } = {}
local resting: { any } = {}
for _, bandModel in tower:GetChildren() do
	local middle = bandModel:GetAttribute("Middle")
	if not middle then
		continue
	end
	local index = tonumber(string.sub(bandModel.Name, 2)) :: number
	local start = if string.sub(bandModel.Name, 1, 1) == "W"
		then Config.west[index].strike
		else Config.eastStart + math.sqrt(2 * Config.east[index].drop / Config.eastGravity)
	for _, shard in bandModel:GetChildren() do
		local at = shard:GetAttribute("At")
		local text = Recording.shards[shard.Name]
		if not at then
			continue
		end
		local base, offset = CF.new(middle), CF.new(at - middle)
		local boxes = {}
		for _, part in shard:GetDescendants() do
			local size = if part:IsA("BasePart") then part.Size else nil
			if
				size
				and part:GetAttribute("Bit") ~= true
				and part.Transparency < 0.9
				and part.Material ~= roblox.Enum.Material.Neon
				and part.Name ~= "fin"
				and size.X * size.Y * size.Z >= Config.solidVolume
			then
				table.insert(boxes, { at = offset:Inverse() * base:ToObjectSpace(part.CFrame), size = size })
			end
		end
		check(text ~= nil or #boxes == 0, `{shard.Name} has no recorded way down`)
		if #boxes > 0 and text then
			local track = TowerPlayback.decode(text, start, roblox)
			table.insert(falling, { boxes = boxes, reach = TowerKill.reach(boxes), track = track })
			for _, box in boxes do
				table.insert(resting, { cframe = track.poses[#track.poses] * box.at, size = box.size })
			end
		end
	end
end

-- Under a resting box, told apart from the code under test: a ray straight up through each box.
local function roofed(point: any): boolean
	for _, box in resting do
		local from = box.cframe:PointToObjectSpace(point)
		local along = box.cframe:PointToObjectSpace(point + V.new(0, Config.pinned, 0)) - from
		local t0, t1 = 0, 1
		for _, axis in { "X", "Y", "Z" } do
			local p, d, half = from[axis], along[axis], box.size[axis] / 2
			if math.abs(d) < 1e-9 then
				if math.abs(p) > half then
					t0 = 2
				end
			else
				local a, b = (-half - p) / d, (half - p) / d
				t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
			end
		end
		if t0 < t1 and t1 - t0 > 1.5 / Config.pinned then
			return true
		end
	end
	return false
end

-- The clock stepped as the server steps it, so each shard is swept along its recorded way, not from end to end.
local posed: { [any]: { [number]: any } } = {}
local function poseAt(track: any, step: number, time: number): any
	posed[track] = posed[track] or {}
	local pose = posed[track][time]
	if not pose then
		pose = TowerPlayback.at(track, step, time)
		posed[track][time] = pose
	end
	return pose
end
local function killedAt(point: any): boolean
	local from = 0
	while from < Config.recordEnd do
		local to = from + 1 / 30
		if TowerKill.hit(falling, poseAt, Recording.step, from, to, point, V.yAxis, Config) then
			return true
		end
		from = to
	end
	return false
end

local under, open = 0, 0
for x = -50, 110, 8 do
	for z = Config.middleZ - 36, Config.middleZ + 36, 8 do
		local point = V.new(x, Config.ground + 3, z)
		if roofed(point) then
			under += 1
			check(killedAt(point), `a body at {x}, {z} under the heap lives`)
		else
			open += 1
		end
	end
end
check(under > 40, `only {under} grid points lie under the heap`)
-- Where a piece is half way down and nothing comes to rest overhead, only the sweep can kill.
local passed = 0
for _, shard in falling do
	local track = shard.track
	local half = track.start + Recording.step * math.floor(#track.poses / 2)
	local point = (TowerPlayback.at(track, Recording.step, half) * shard.boxes[1].at).Position
	if passed < 20 and not roofed(point) then
		passed += 1
		check(killedAt(point), `a body in a piece's way at {point.X}, {point.Y}, {point.Z} lives`)
	end
end
check(passed >= 10, `only {passed} points on the way down with nothing resting overhead`)

for _, far in { V.new(-200, 31, -168), V.new(20, 31, -20), V.new(20, 31, -330) } do
	check(not killedAt(far), `a body far off at {far.X}, {far.Z} dies`)
end

-- Nothing of the tower or its lift hangs once it is down: every seen part of the heap touches its way to the ground
-- or to a part of the city that stayed. The lift itself is taken out of sight at the drop.
local TowerSupport = require("../src/shared/Destruction/TowerSupport")
local heap, standing = {}, {}
local left = 0 -- how many of `heap` are parts of the city that stayed where the tower was
for _, part in city:GetDescendants() do
	if part:IsA("BasePart") and not part:IsDescendantOf(tower) then
		local model = part:FindFirstAncestorWhichIsA("Model")
		if model and model:GetAttribute("Lift") then
			continue
		end
		-- what was built round the tower's walls must hold on its own now, like the heap
		local at, f = part.CFrame.Position, Config.footprint
		local beside = at.Y > Config.stumpTop + 4
			and at.X > f.x0 - 12
			and at.X < f.x1 + 12
			and at.Z > f.z0 - 12
			and at.Z < f.z1 + 12
			and (part:IsDescendantOf(city.Towers) or part:IsDescendantOf(city.Lifts))
		if beside and part.Transparency < 0.9 then
			table.insert(heap, TowerSupport.box(part.CFrame, part.Size))
			left += 1
		elseif not beside and part.CanCollide then
			table.insert(standing, TowerSupport.box(part.CFrame, part.Size))
		end
	end
end
for _, bandModel in tower:GetChildren() do
	local middle = bandModel:GetAttribute("Middle")
	if not middle then
		continue
	end
	for _, shard in bandModel:GetChildren() do
		local at = shard:GetAttribute("At")
		local text = Recording.shards[shard.Name]
		if not at or not text then
			continue
		end
		local poses = TowerPlayback.decode(text, 0, roblox).poses
		local from = poses[#poses] * CF.new(at - middle):Inverse() * CF.new(middle):Inverse()
		for _, part in shard:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Bit") ~= true and part.Transparency < 0.9 then
				table.insert(heap, TowerSupport.box(from * part.CFrame, part.Size))
			end
		end
	end
end
local loose = TowerSupport.loose(heap, standing, 1.5)
for i, at in loose do
	if i <= 5 then
		local box = heap[at]
		print(`hanging: a part at {box.lo[1]}, {box.lo[2]}, {box.lo[3]}`)
	end
end
check(#loose == 0, `{#loose} of {#heap} parts of the heap hang in the air`)

-- A turned building is cut along its own walls: the same city turned gives the same chunks.
do
	local turn = CF.new(400, 0, -150) * CF.Angles(0, math.rad(30), 0)
	local turned = roblox.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1]
	for _, part in turned:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = turn * part.CFrame
		end
	end
	local _, counts = Tower.build(turned, turn)
	check(
		math.abs(counts.shards - built.shards) <= built.shards * 0.03,
		`turned tower cuts into {counts.shards} shards, straight into {built.shards}`
	)
end

-- Nothing of the lift's shaft, gallery or street sign is left up where the tower was.
for _, part in city.Lifts:GetDescendants() do
	local model = part:FindFirstAncestorWhichIsA("Model")
	if
		part:IsA("BasePart")
		and not (model and model:GetAttribute("Lift"))
		and not part:IsDescendantOf(tower)
	then
		local at, f = part.CFrame.Position, Config.footprint
		if at.X > f.x0 - 4 and at.X < f.x1 + 4 and at.Z > f.z0 and at.Z < f.z1 then
			check(at.Y < Config.stumpTop + 4, `{part.Name} of the lift stays up at {at.X}, {at.Y}, {at.Z}`)
		end
	end
end

if failed > 0 then
	process.exit(1)
end
print(`tower: all passed ({shards} shards, {under} bodies under the heap killed, {open} in the open)`)
