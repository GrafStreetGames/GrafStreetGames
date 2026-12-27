-- Tests the pure destruction logic outside Roblox. Usage: lune run test-destruction
local process = require("@lune/process")

local ChunkPlan = require("../src/shared/Destruction/ChunkPlan")
local ChunkRules = require("../src/shared/Destruction/ChunkRules")
local Config = require("../src/shared/Config/Destruction")
local Hole = require("../src/shared/Destruction/Hole")
local Shatter = require("../src/shared/Destruction/Shatter")
local Support = require("../src/shared/Destruction/Support")
local VoxelCut = require("../src/shared/Destruction/VoxelCut")

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

local function overlapping(boxes: { VoxelCut.Box }): boolean
	for i, a in boxes do
		for j = i + 1, #boxes do
			local b = boxes[j]
			if
				a.x < b.x + b.sx
				and b.x < a.x + a.sx
				and a.y < b.y + b.sy
				and b.y < a.y + a.sy
				and a.z < b.z + b.sz
				and b.z < a.z + a.sz
			then
				return true
			end
		end
	end
	return false
end

local function joined(a: { VoxelCut.Box }, b: { VoxelCut.Box }): { VoxelCut.Box }
	local all = table.clone(a)
	table.move(b, 1, #b, #all + 1, all)
	return all
end

-- Cutting: volume is conserved, nothing overlaps, over many sizes, positions and units.
local random = 1
local function roll(low: number, high: number): number
	random = (random * 48271) % 2147483647
	return low + random % (high - low + 1)
end
local worst = 0
for case = 1, 600 do
	local box = {
		x = roll(-9, 9),
		y = roll(-9, 9),
		z = roll(-9, 9),
		sx = roll(1, 24),
		sy = roll(1, 14),
		sz = roll(1, 24),
	}
	local classify, bounds = Hole.make(
		box.x + roll(-3, box.sx + 3),
		box.y + roll(-3, box.sy + 3),
		box.z + roll(-3, box.sz + 3),
		roll(1, 8),
		case,
		Config.roughness,
		case % 2
	)
	local kept, rim, removed = VoxelCut.cut(box, bounds, classify, 1 + case % 3 % 2)
	local all = joined(kept, rim)
	worst = math.max(worst, #all)
	check(VoxelCut.volume(all) + removed == box.sx * box.sy * box.sz, `volume conserved, case {case}`)
	check(not overlapping(all), `no overlap, case {case}`)
	for _, b in all do
		local inside = b.x >= box.x
			and b.y >= box.y
			and b.z >= box.z
			and b.x + b.sx <= box.x + box.sx
			and b.y + b.sy <= box.y + box.sy
			and b.z + b.sz <= box.z + box.sz
		check(inside and b.sx > 0 and b.sy > 0 and b.sz > 0, `inside its box, case {case}`)
	end
end

-- A radius-5 hole through a 10 x 12 wall, 2 thick.
do
	local wall = { x = 2, y = 0, z = 0, sx = 10, sy = 12, sz = 2 }
	local classify, bounds = Hole.make(7, 6, 1, 4, 3, Config.roughness, 1)
	local kept, rim, removed = VoxelCut.cut(wall, bounds, classify, 1)
	local share = 1 - removed / 240
	print(
		`wall hole: {#kept} kept + {#rim} rim parts, {removed} studs removed, {math.floor(share * 100)}% left`
	)
	check(removed > 40, "the hole goes through")
	check(share > Config.volumeLimit.wall, "a holed wall stays above its limit")
	local same, none, nothing = VoxelCut.cut(wall, bounds, function()
		return 0
	end, 1)
	check(#same == 1 and same[1] == wall and #none == 0 and nothing == 0, "a miss leaves the box whole")
end

-- Loose voxels: an island in the middle of a ring falls; what reaches the ground or a neighbour stays.
do
	local boxes = {
		{ x = 0, y = 0, z = 0, sx = 10, sy = 2, sz = 2 }, -- stands on the ground
		{ x = 4, y = 5, z = 0, sx = 2, sy = 2, sz = 2 }, -- floating
		{ x = 0, y = 10, z = 0, sx = 10, sy = 2, sz = 2 }, -- hangs from the slab above
		{ x = 0, y = 2, z = 0, sx = 1, sy = 2, sz = 2 }, -- held by the sill
	}
	local slab = { { x = 0, y = 12, z = 0, sx = 10, sy = 2, sz = 10 } }
	local all = { true, true, true, true }
	local loose = VoxelCut.loose(boxes, all, 0, slab)
	check(#loose == 1 and #loose[1] == 1 and loose[1][1] == 2, "only the island falls")
	check(#VoxelCut.loose(boxes, {}, 0, slab) == 0, "boxes the cut did not make are left alone")
	check(not VoxelCut.touching({ x = 0, y = 0, z = 0, sx = 1, sy = 1, sz = 1 }, {
		x = 1,
		y = 1,
		z = 0,
		sx = 1,
		sy = 1,
		sz = 1,
	}), "an edge is not a connection")
end

-- A building: 2 storeys, 6 piers each, slabs per floor, a girder, walls and a facade.
local function building(): { Support.Piece }
	local pieces: { Support.Piece } = {}
	local function add(id: string, role: string, storey: number, restsOn: { string })
		table.insert(pieces, {
			id = id,
			role = role,
			storey = storey,
			intact = 100,
			remaining = 100,
			restsOn = restsOn,
			unbreakable = role == "foundation",
		})
	end
	add("base", "foundation", 0, {})
	for s = 1, 2 do
		for i = 1, 6 do
			add(`s{s}.pier{i}`, "pier", s, { if s == 1 then "base" else `s1.slab{math.ceil(i / 2)}` })
		end
		for section = 1, 3 do
			add(`s{s}.slab{section}`, "slab", s, { `s{s}.pier{section * 2 - 1}`, `s{s}.pier{section * 2}` })
		end
	end
	add("girder", "girder", 2, { "s2.pier5", "s2.pier6" })
	add("roofwall", "wall", 2, { "girder" })
	add("wall", "wall", 1, { "s1.slab1" })
	add("sign", "facade", 1, { "wall" })
	return pieces
end

local function damage(pieces: { Support.Piece }, id: string, remaining: number)
	for _, p in pieces do
		if p.id == id then
			p.remaining = remaining
		end
	end
end

do
	local intact = Support.evaluate(building(), Config)
	check(#intact == 0, "an intact building stands")

	local p = building()
	damage(p, "wall", 60)
	check(#Support.evaluate(p, Config) == 0, "a wall hole leaves the building standing")
	damage(p, "wall", 10)
	check(table.concat(Support.evaluate(p, Config), " ") == "sign wall", "a gutted wall takes its facade")

	p = building()
	damage(p, "s2.pier5", 0)
	local ids, storey = Support.evaluate(p, Config)
	check(table.concat(ids, " ") == "girder roofwall s2.pier5", "a lost pier drops only its section")
	check(storey == nil, "one pier is not a storey collapse")

	p = building()
	for i = 1, 4 do
		damage(p, `s2.pier{i}`, 0)
	end
	ids, storey = Support.evaluate(p, Config)
	check(storey == 2, "the upper storey collapses")
	local upper = true
	for _, id in ids do
		upper = upper and (id:match("^s2") ~= nil or id == "girder" or id == "roofwall")
	end
	check(upper and #ids == 11, "everything in the upper storey, nothing below")

	p = building()
	for i = 1, 4 do
		damage(p, `s1.pier{i}`, 0)
	end
	ids, storey = Support.evaluate(p, Config)
	check(storey == 1 and #ids == #p - 1, "the ground storey takes all but the foundation")

	for _, piece in p do
		piece.dead = piece.id ~= "base"
	end
	check(#Support.evaluate(p, Config) == 0, "fallen pieces are not reported again")
end

-- Loops and missing ids must neither hang nor crash.
do
	local function piece(id: string, restsOn: { string }): Support.Piece
		return { id = id, role = "slab", storey = 1, intact = 10, remaining = 10, restsOn = restsOn }
	end
	local ring = Support.evaluate({ piece("a", { "b" }), piece("b", { "a" }) }, Config)
	check(#ring == 2, "a floating ring falls")
	local ghost = Support.evaluate({ piece("a", { "nothing" }), piece("b", { "a", "nothing" }) }, Config)
	check(#ghost == 0, "missing ids are ignored")
	check(#Support.evaluate({ piece("a", { "a" }) }, Config) == 1, "resting on itself is not support")
	check(#Support.evaluate({}, Config) == 0, "an empty structure")
end

local settings = Config.chunk

local function fits(b: VoxelCut.Box, max: { number }): boolean
	return b.sx <= max[1] and b.sy <= max[2] and b.sz <= max[3]
end

-- Splitting and trimming: nothing is added or lost.
for case = 1, 300 do
	local box = {
		x = roll(-9, 9),
		y = roll(0, 9),
		z = roll(-9, 9),
		sx = roll(1, 60),
		sy = roll(1, 30),
		sz = roll(1, 40),
	}
	local axis = 1 + case % 3
	local low = ({ box.x, box.y, box.z })[axis]
	local size = ({ box.sx, box.sy, box.sz })[axis]
	local near, far = ChunkPlan.split(box, axis, low + size / 2, case, 1)
	local all = joined(joined(near.kept, near.rim), joined(far.kept, far.rim))
	check(VoxelCut.volume(all) == VoxelCut.volume({ box }), `split keeps the volume, case {case}`)
	check(not overlapping(all), `split does not overlap, case {case}`)

	local kept, broken = ChunkPlan.tile(box, settings.maxSize, case, 1)
	local parts = joined(kept, broken)
	check(VoxelCut.volume(parts) == VoxelCut.volume({ box }), `tile keeps the volume, case {case}`)
	check(not overlapping(parts), `tile does not overlap, case {case}`)
	for _, b in parts do
		check(fits(b, settings.maxSize) and b.sx > 0 and b.sy > 0 and b.sz > 0, `tile fits, case {case}`)
	end

	local other = {
		x = roll(-9, 30),
		y = roll(0, 20),
		z = roll(-9, 20),
		sx = roll(1, 20),
		sy = roll(1, 20),
		sz = roll(1, 20),
	}
	local rest = ChunkPlan.subtract(box, other)
	local shared = math.max(math.min(box.x + box.sx, other.x + other.sx) - math.max(box.x, other.x), 0)
		* math.max(math.min(box.y + box.sy, other.y + other.sy) - math.max(box.y, other.y), 0)
		* math.max(math.min(box.z + box.sz, other.z + other.sz) - math.max(box.z, other.z), 0)
	check(
		VoxelCut.volume(rest) == VoxelCut.volume({ box }) - shared,
		`trim removes only the overlap, case {case}`
	)
	check(not overlapping(joined(rest, {})), `trim does not overlap, case {case}`)
end

-- A whole tall building falls: 8 storeys, 50 x 38, walls, floors, piers and windows.
do
	local boxes: { VoxelCut.Box }, storeys: { number } = {}, {}
	local function add(storey: number, x: number, y: number, z: number, sx: number, sy: number, sz: number)
		local kept, broken =
			ChunkPlan.tile({ x = x, y = y, z = z, sx = sx, sy = sy, sz = sz }, settings.maxSize, 5, 1)
		for _, b in joined(kept, broken) do
			table.insert(boxes, b)
			table.insert(storeys, storey)
		end
	end
	local wall = 0
	for s = 0, 7 do
		local y = s * 14
		add(s, 0, y, 0, 50, 2, 38)
		add(s, 0, y + 2, 0, 50, 4, 2)
		add(s, 0, y + 6, 0, 20, 6, 2)
		add(s, 30, y + 6, 0, 20, 6, 2)
		add(s, 0, y + 12, 0, 50, 2, 2)
		add(s, 0, y + 2, 36, 50, 12, 2)
		add(s, 0, y + 2, 2, 2, 12, 34)
		add(s, 48, y + 2, 2, 2, 12, 34)
		wall += 50 * 2 * 38 + 50 * 4 * 2 + 20 * 6 * 2 * 2 + 50 * 2 * 2 + 50 * 12 * 2 + 2 * 12 * 34 * 2
	end
	check(VoxelCut.volume(boxes) == wall, "no volume lost between the walls and the pieces to weld")
	local groups = ChunkPlan.group(boxes, storeys, settings.maxSize, settings.perFall)
	local used: { boolean }, total, biggest = {}, 0, 0
	for _, group in groups do
		local members = {}
		for _, index in group do
			check(not used[index], "every box is in one chunk only")
			used[index] = true
			total += 1
			table.insert(members, boxes[index])
		end
		local extent = ChunkPlan.bounds(members)
		biggest = math.max(biggest, extent.sx, extent.sz)
		check(
			fits(extent, { settings.maxSize[1] * 2, settings.maxSize[2] * 2, settings.maxSize[3] * 2 }),
			"chunk size limit"
		)
		check(#ChunkPlan.components(members) == 1, "a chunk is connected")
	end
	print(`tall building: {#boxes} boxes in {#groups} chunks, longest side {biggest}`)
	check(total == #boxes, "no box left out")
	check(#groups <= settings.maxMoving * 2, "a tall building falls in at most two waves of the moving cap")
	local again = ChunkPlan.group(boxes, storeys, settings.maxSize, settings.perFall)
	check(
		#again == #groups and table.concat(again[1], ",") == table.concat(groups[1], ","),
		"same input, same plan"
	)

	-- No extra parts left to spend: the piece stays whole.
	local big = { x = 0, y = 0, z = 0, sx = 50, sy = 2, sz = 38 }
	local kept = ChunkPlan.tileWithin(big, settings.maxSize, 1, 1, function()
		return false
	end)
	check(kept == nil, "an unaffordable split leaves the box whole")

	-- Re-breaking a chunk: a hole through it, then what is left is separated correctly.
	local slab = { x = 0, y = 0, z = 0, sx = 16, sy = 4, sz = 2 }
	local classify, bounds = Hole.make(8, 2, 1, 4, 2, 0, 0)
	local rest, _, removed = VoxelCut.cut(slab, bounds, classify, 1)
	check(
		removed > 0 and VoxelCut.volume(rest) + removed == VoxelCut.volume({ slab }),
		"a chunk cuts like a wall"
	)
	check(#ChunkPlan.components(rest) == 2, "cut in two: two groups")
end

-- Connections: a ring is one group, an edge is not a connection.
do
	local function box(x: number, y: number, z: number): VoxelCut.Box
		return { x = x, y = y, z = z, sx = 1, sy = 1, sz = 1 }
	end
	check(#ChunkPlan.components({ box(0, 0, 0), box(1, 1, 0) }) == 2, "edge only")
	check(#ChunkPlan.components({ box(0, 0, 0), box(1, 0, 0), box(1, 1, 0), box(0, 1, 0) }) == 1, "ring")
	check(#ChunkPlan.components({ box(7, 0, 0), box(8, 0, 0) }) == 1, "across a grid cell")
	check(ChunkPlan.isCrumb(box(0, 0, 0), settings.crumbSize), "one stud is a crumb")
	check(
		not ChunkPlan.isCrumb({ x = 0, y = 0, z = 0, sx = 1, sy = 7, sz = 1 }, settings.crumbSize),
		"a bar stays"
	)
	check(
		not ChunkPlan.isCrumb({ x = 0, y = 0, z = 0, sx = 2, sy = 2, sz = 2 }, settings.crumbSize),
		"a block stays"
	)
end

-- Resting, speed limits, the release queue and finding a way out.
do
	local function sample(changes: { [string]: any }): ChunkRules.Sample
		local s: any = {
			speed = 0,
			spin = 0,
			contact = true,
			anyContact = true,
			dropped = 10,
			room = false,
			stillFor = 1,
			age = 3,
			kicks = 0,
		}
		for key, value in changes do
			s[key] = value
		end
		return s
	end
	check(ChunkRules.restState(sample({}), settings) == "rest", "landed and still")
	check(ChunkRules.restState(sample({ speed = 3 }), settings) == "moving", "still moving")
	check(ChunkRules.restState(sample({ dropped = 0, room = true }), settings) == "kick", "balanced high up")
	check(ChunkRules.restState(sample({ dropped = 0 }), settings) == "rest", "already on the ground")
	for _, kicks in { 0, 4, 100 } do
		for _, age in { 1, 9, settings.hardSeconds - 1 } do
			local verdict = ChunkRules.restState(
				sample({ contact = false, anyContact = false, kicks = kicks, age = age }),
				settings
			)
			check(verdict == "moving", "nothing below: never stopped in the air")
		end
	end
	check(ChunkRules.restState(sample({ speed = 1, age = 9 }), settings) == "rest", "forced rest")
	check(
		ChunkRules.restState(sample({ speed = 1, contact = false, age = 9 }), settings) == "moving",
		"never forced to rest on something that moves"
	)

	check(
		ChunkRules.restState(
			sample({ speed = 3.3, contact = false, anyContact = false, age = 371 }),
			settings
		) == "place",
		"nothing moves for ever"
	)

	local stuck = sample({ speed = 2, contact = false, age = 9 })
	check(ChunkRules.restState(stuck, settings) == "moving", "not stopped on a moving one at first")
	stuck.age = settings.giveUpSeconds
	check(ChunkRules.restState(stuck, settings) == "rest", "but it does not tremble for ever")
	stuck.anyContact = false
	check(ChunkRules.restState(stuck, settings) == "moving", "and never rests in the air")

	local x, y, z, turn, limited = ChunkRules.clampVelocity(30, 40, 40, 10, settings)
	check(
		limited and math.abs(math.sqrt(x * x + z * z) - 5) < 1e-6 and y == 4 and turn == 0.25,
		"speeds limited"
	)
	check(select(5, ChunkRules.clampVelocity(1, -20, 1, 1, settings)) == false, "slow is left alone")

	check(ChunkRules.budget(0, settings) == settings.perFall, "budget when idle")
	check(
		ChunkRules.budget(63, settings) == 12 and ChunkRules.budget(200, settings) == 12,
		"budget when busy"
	)

	-- No delay before a fall: whatever is cut out first goes in the same step.
	check((Config :: any).warningSeconds == nil, "no warning time")
	check(ChunkRules.releaseAt(5, 5, 0, settings.storeyDelay) == 5, "the lowest storey is let go at once")
	check(
		#ChunkRules.due({ ChunkRules.releaseAt(5, 5, 0, settings.storeyDelay) }, 5, 0, settings.maxMoving)
			== 1,
		"and is due in that step"
	)
	check(
		ChunkRules.releaseAt(9, 5, 1, settings.storeyDelay) == 9,
		"a storey that was slow to cut never waits"
	)
	local batches = ChunkPlan.batches({ 3, 1, 2, 1, 7, 0 }, { true, true, false, true, true, false })
	check(
		#batches == 3 and table.concat(batches[1], ",") == "2,3,4,6",
		"lowest storey first, with its details"
	)
	check(batches[2][1] == 1 and batches[3][1] == 5, "then upwards, nothing left out")
	check(#ChunkPlan.batches({ 2, 5 }, { false, false }) == 1, "details alone are one batch")

	-- The queue drains however many wait.
	local waiting: { number } = {}
	for i = 1, 200 do
		waiting[i] = (i % 8) * 0.12
	end
	local rounds = 0
	while #waiting > 0 and rounds < 10 do
		rounds += 1
		local ready = ChunkRules.due(waiting, 5, 0, settings.maxMoving)
		check(#ready <= settings.maxMoving, "never more than the cap")
		table.sort(ready)
		for i = #ready, 1, -1 do
			table.remove(waiting, ready[i])
		end
	end
	check(#waiting == 0 and rounds == math.ceil(200 / settings.maxMoving), "waiting chunks are all released")
	check(#ChunkRules.due({ 0, 0 }, 1, 64, 64) == 0, "none while full")

	local ex, ey, ez = ChunkRules.escape(12, function(_, dy)
		return dy >= 4
	end)
	check(ex == 0 and ey == 4 and ez == 0, "nearest way out is up")
	check(ChunkRules.escape(12, function()
		return false
	end) == nil, "never a blocked spot")
end

-- Breaking on landing: nothing lost, connected pieces, a mix of sizes as configured, never sand.
do
	local rules = Config.shatter
	local function corner(): { VoxelCut.Box } -- two walls meeting on a piece of floor, cut into uneven boxes
		return {
			{ x = 0, y = 0, z = 0, sx = 16, sy = 2, sz = 14 },
			{ x = 0, y = 2, z = 0, sx = 16, sy = 10, sz = 2 },
			{ x = 0, y = 2, z = 2, sx = 2, sy = 10, sz = 7 },
			{ x = 0, y = 2, z = 9, sx = 2, sy = 4, sz = 5 },
			{ x = 0, y = 6, z = 9, sx = 2, sy = 6, sz = 5 },
		}
	end
	local shapes = {
		corner,
		function()
			return { { x = 0, y = 0, z = 0, sx = 16, sy = 12, sz = 2 } }
		end,
		function()
			return {
				{ x = 0.5, y = 0, z = -3, sx = 15, sy = 2, sz = 16 },
				{ x = 4, y = 2, z = 0, sx = 3, sy = 9.5, sz = 3 },
			}
		end,
	}
	local mix: { [string]: { [string]: number } } = {}
	local slowest, cases, made, parts = 0, 0, 0, 0
	local smallest = math.huge
	for case = 1, 240 do
		local fine = case % 2 == 0
		local boxes = shapes[case % 3 + 1]()
		local paint = {}
		for i in boxes do
			paint[i] = case % 5 ~= 0
		end
		local volume = VoxelCut.volume(boxes)
		local count = ChunkRules.pieces(volume, 70, 0, 20, fine, 0, 1, rules)
		local began = os.clock()
		local contact = { roll(0, 16), 0, roll(0, 14) }
		local plan = Shatter.plan(boxes, contact, count, fine, paint, rules, case, case % 4 == 0)
		slowest = math.max(slowest, os.clock() - began)
		cases += 1
		made += #plan.pieces
		parts += plan.parts
		local all, total = {}, 0
		local name = if fine then "fine" else "coarse"
		mix[name] = mix[name] or { large = 0, medium = 0, small = 0, all = 0 }
		for _, piece in plan.pieces do
			local own = {}
			for _, bit in piece.bits do
				table.insert(own, bit.box)
				table.insert(all, bit.box)
				check(
					paint[bit.from] or not bit.broken,
					`only what has a broken colour is painted, case {case}`
				)
				check(
					not (plan.whole[bit.from] and bit.box ~= boxes[bit.from]),
					`whole boxes are kept, case {case}`
				)
			end
			check(math.abs(VoxelCut.volume(own) - piece.volume) < 1e-6, `piece volume, case {case}`)
			check(#ChunkPlan.components(own) == 1, `a piece is connected, case {case}`)
			check(not ChunkPlan.isCrumb(ChunkPlan.bounds(own), settings.crumbSize), `no crumbs, case {case}`)
			smallest = math.min(smallest, piece.volume)
			total += piece.volume
			mix[name][piece.kind] += piece.volume
			mix[name].all += piece.volume
		end
		check(math.abs(total - volume) < 1e-6, `breaking keeps the volume, case {case}`)
		check(not overlapping(all), `pieces do not overlap, case {case}`)
		check(#all == plan.parts, `parts counted, case {case}`)
		check(#plan.pieces >= 2 and #plan.pieces <= count + 4, `about as many pieces as asked, case {case}`)
	end
	check(smallest >= rules.minVolume, "nothing below the smallest size")
	for name, shares in { fine = rules.fineShares, coarse = rules.coarseShares } do
		for _, kind in { "large", "medium", "small" } do
			local share = mix[name][kind] / mix[name].all
			print(`shatter {name}: {kind} {math.round(share * 100)}% of the volume`)
			check(math.abs(share - (shares :: any)[kind]) < 0.1, `{name}: share of {kind} pieces`)
		end
	end
	print(
		`shatter: {made / cases} pieces and {parts / cases} parts on average, `
			.. `slowest plan {math.round(slowest * 1e5) / 100} ms, smallest piece {smallest}`
	)
	-- A thin shell is easy to get boxed in: what is left over must not all end up in one piece.
	local room = {
		{ x = 0, y = 0, z = 0, sx = 16, sy = 2, sz = 16 },
		{ x = 0, y = 2, z = 0, sx = 16, sy = 10, sz = 1 },
		{ x = 0, y = 2, z = 15, sx = 16, sy = 10, sz = 1 },
		{ x = 0, y = 2, z = 1, sx = 1, sy = 10, sz = 14 },
		{ x = 15, y = 2, z = 1, sx = 1, sy = 10, sz = 14 },
	}
	local worstPiece = 0
	for seed = 1, 60 do
		local paint = { true, true, true, true, true }
		local plan = Shatter.plan(room, { 8, 0, 8 }, 14, seed % 2 == 0, paint, rules, seed)
		for _, piece in plan.pieces do
			worstPiece = math.max(worstPiece, piece.volume / VoxelCut.volume(room))
		end
	end
	print(`shatter shell: the biggest piece holds {math.round(worstPiece * 100)}% at most`)
	check(worstPiece < 0.35, "no piece keeps most of a shell")

	local function same(seed: number): string
		local plan = Shatter.plan(
			corner(),
			{ 8, 0, 0 },
			12,
			true,
			{ true, true, true, true, true },
			rules,
			seed
		)
		local text = {}
		for _, piece in plan.pieces do
			table.insert(text, `{piece.kind}{piece.volume}:{#piece.bits}`)
		end
		return table.concat(text, " ")
	end
	check(same(4) == same(4) and same(4) ~= same(5), "same seed, same break; other seed, another")

	-- How many pieces
	local function pieces(
		volume: number,
		speed: number,
		times: number,
		fallen: number,
		fine: boolean,
		moving: number
	): number
		return ChunkRules.pieces(volume, speed, times, fallen, fine, moving, 1, rules)
	end
	check(pieces(1000, 10, 0, 1, true, 0) == 0, "a soft landing leaves it whole")
	check(pieces(20, 70, 0, 50, true, 0) == 0, "small rubble stays whole")
	check(pieces(3000, 70, 0, 12, true, 0) == rules.finePieces, "a hard landing breaks finely")
	check(pieces(600, 35, 0, 12, true, 0) < rules.finePieces, "a softer one into fewer")
	check(pieces(1000, 70, 0, 12, false, 0) < pieces(1000, 70, 0, 12, true, 0), "coarse: fewer pieces")
	check(pieces(1000, 70, 0, 12, true, rules.maxMoving) == -1, "too much in motion: it waits")
	check(pieces(600, 70, 0, 12, true, rules.maxMoving - 4) == 4, "little room: fewer pieces")
	check(pieces(3000, 70, 0, 12, false, rules.maxMoving - 3) == -1, "no room to break it up: it waits")
	check(
		pieces(3000, 70, 0, 12, false, 0) >= math.ceil(3000 / rules.largestPiece),
		"a great chunk leaves no great slab"
	)
	local need = ChunkRules.needed(3000, rules)
	check(
		pieces(3000, 70, 0, 12, true, rules.maxMoving - need) == need,
		"forced after waiting: only as many pieces as it must"
	)
	check(pieces(300, 70, 1, 5, true, 0) == 0, "no second break without another long fall")
	check(pieces(300, 70, 1, 20, true, 0) >= 2, "a second break after one")
	check(pieces(300, 70, rules.maxTimes, 90, true, 0) == 0, "never a third")
	check(
		ChunkRules.pieces(3000, 70, 0, 12, true, 0, 9, rules)
			<= math.max(rules.fairPieces, ChunkRules.needed(3000, rules)),
		"many at once share the room"
	)
	local moving = 0
	for _ = 1, 200 do -- a whole block landing at once
		moving += math.max(pieces(1000, 70, 0, 12, true, moving), 0)
	end
	check(moving <= rules.maxMoving, "the budget holds")
end

-- Parts running out: fewer pieces, and a reserve that still breaks a late collapse.
do
	local rules, max = Config.shatter, Config.maxExtraParts
	local function allowed(extra: number): (number, boolean)
		return ChunkRules.allowance(36, extra, max, rules)
	end
	check(allowed(0) == 36 and select(2, allowed(0)) == false, "plenty of parts: as many as asked")
	local last = 36
	for extra = 0, max, 100 do
		local count = allowed(extra)
		check(count <= last and count >= rules.reservePieces, `never more as it fills, at {extra}`)
		last = count
	end
	check(allowed(max - rules.partReserve) == rules.reservePieces, "only the reserve left: a few pieces")
	check(select(2, allowed(max - 1)) == true, "and it says so")
	check(ChunkRules.allowance(2, max - 1, max, rules) == 2, "never more than asked")
	check(rules.reservePieces >= 2 and rules.partReserve < max, "the reserve can break")
end

-- A way out on foot
do
	local Escape = require("../src/shared/Destruction/Escape")
	local function open(_: number, _: number, y: number, _: number, _: number): number?
		return y
	end
	check(Escape.wayOut(0, 10, 600, open), "open ground")
	local function room(height: number)
		return function(_: number, _: number, y: number, x: number, z: number): number?
			if math.abs(x) <= 2 and math.abs(z) <= 2 then
				return y
			end
			return if x == 3 and z == 0 and height <= 6 then y else nil
		end
	end
	check(not Escape.wayOut(0, 10, 600, room(20)), "walled in")
	check(not Escape.wayOut(0, 10, 600, room(3)), "a gap into a dead end is still shut")
	check(
		Escape.wayOut(0, 10, 600, function(_, _, y, x, z)
			return if z == 0 and x >= 0 then y + 1 else nil
		end),
		"one narrow way up is enough"
	)
	check(Escape.wayOut(0, 1000, 50, open), "a search that grows too big counts as free")
end

-- Wear: each gun's points per magazine, and bullets close together counting towards one bite.
do
	local Damage = require("../src/shared/Config/StructureDamage")
	local Wear = require("../src/shared/Destruction/Wear")
	local magazine = { Relay = 30, Zip = 36, Breaker = 60, Vesper = 5, Cadence = 24, Beacon = 12 }
	local expected = { Relay = 300, Zip = 216, Breaker = 360, Vesper = 300, Cadence = 288, Beacon = 144 }
	for gun, rounds in magazine do
		local weapon = require(`../src/shared/Config/Weapons/{gun}`)
		local shots = weapon.magazine * weapon.pellets
		check(weapon.name == gun and Damage.points[gun] ~= nil, `{gun} has points`)
		check(shots == rounds, `{gun}: {shots} bullets a magazine`)
		check(Damage.points[gun] * shots == expected[gun], `{gun}: points a magazine`)
	end
	local wear = Wear.new()
	local function add(x: number, at: number): boolean
		return Wear.add(wear, x, 0, 0, 10, 30, at, 2.5, 30)
	end
	check(not add(0, 0) and not add(1, 0), "not full yet")
	check(not add(20, 0), "a far spot is its own")
	check(add(2, 0), "the third close bullet bites")
	check(not add(0, 0), "and the spot starts again")
	check(not add(20, 40) and not add(20, 41), "old wear is forgotten")
	check(add(20, 42), "three fresh ones bite")
end

do
	-- A floor between two piers one above the other keeps that stretch; anything else falls.
	local floor = { x = 0, y = 9, z = 0, sx = 13, sy = 2, sz = 21 }
	local below = { x = 11.5, y = 1, z = 0, sx = 3, sy = 8, sz = 3 }
	local above = { x = 11.5, y = 11, z = 0, sx = 3, sy = 10, sz = 3 }
	local held, index = ChunkPlan.clamped(floor, { below, above })
	check(held ~= nil and index == 2, "clamped between two piers")
	if held then
		check(held.x == 11.5 and held.sx == 1.5 and held.z == 0 and held.sz == 3, "only the shared footprint")
		check(held.y == 9 and held.sy == 2, "the floor's own height")
		for _, rest in ChunkPlan.subtract(floor, held) do
			check(ChunkPlan.clamped(rest, { below, above }) == nil, "the rest is free")
		end
	end
	check(ChunkPlan.clamped(floor, { below }) == nil, "resting on a pier is not clamped")
	check(ChunkPlan.clamped(floor, { above }) == nil, "nor is carrying one")
end

print(`largest cut: {worst} parts`)
print(`{checks - failures} of {checks} checks passed`)
if failures > 0 then
	process.exit(1)
end
