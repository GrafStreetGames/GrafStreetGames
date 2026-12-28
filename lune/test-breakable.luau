-- Breakable buildings, the rules that need no engine: what stays fixed to the frame, who is blamed, the rocket's
-- doorway and what a hole costs in parts. The server scripts that use them are tested by playing.
-- Usage: lune run test-breakable
local process = require("@lune/process")

local Attach = require("../src/shared/Destruction/Attach")
local Breach = require("../src/shared/Destruction/Breach")
local ChunkPlan = require("../src/shared/Destruction/ChunkPlan")
local Config = require("../src/shared/Config/Destruction")
local Debris = require("../src/shared/Destruction/Debris")
local Hole = require("../src/shared/Destruction/Hole")
local Jagged = require("../src/shared/Destruction/Jagged")
local Remnants = require("../src/shared/Destruction/Remnants")
local RubbleDamage = require("../src/shared/Destruction/RubbleDamage")
local Rules = require("../src/shared/Config/Strength")
local Support = require("../src/shared/Destruction/Support")
local VoxelCut = require("../src/shared/Destruction/VoxelCut")
local Wear = require("../src/shared/Destruction/Wear")

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

local function box(x: number, y: number, z: number, sx: number, sy: number, sz: number): VoxelCut.Box
	return { x = x, y = y, z = z, sx = sx, sy = sy, sz = sz }
end

local function minus(boxes: { VoxelCut.Box }, hole: VoxelCut.Box): { VoxelCut.Box }
	local out = {}
	for _, one in boxes do
		for _, rest in ChunkPlan.subtract(one, hole) do
			table.insert(out, rest)
		end
	end
	return out
end

local function piece(id: string, boxes: { VoxelCut.Box }, restsOn: { string }, anchor: boolean?): Attach.Piece
	local low: number = math.huge
	for _, one in boxes do
		low = math.min(low, one.y)
	end
	return { id = id, boxes = boxes, restsOn = restsOn, anchor = anchor == true, baseY = low }
end

local function volumeOf(pieces: { Attach.Piece }, id: string): number
	local total = 0
	for _, fragment in Attach.loose(pieces) do
		local owner = pieces[fragment.piece]
		if owner.id == id then
			for _, i in fragment.boxes do
				total += VoxelCut.volume({ owner.boxes[i] })
			end
		end
	end
	return total
end

-- A ring cut out of a floor bay: the middle island falls, the rim on the frame stays.
do
	local frame = piece("f", { box(0, 0, -1, 12, 2, 1), box(0, 0, 12, 12, 2, 1) }, {}, true)
	local bay = { box(0, 0, 0, 12, 1.5, 12) }
	local ring = minus(
		minus(minus(minus(bay, box(2, 0, 2, 8, 2, 1)), box(2, 0, 9, 8, 2, 1)), box(2, 0, 3, 1, 2, 6)),
		box(9, 0, 3, 1, 2, 6)
	)
	local pieces = { frame, piece("b1", ring, { "f" }) }
	check(volumeOf(pieces, "b1") == 6 * 1.5 * 6, "the island inside the ring falls")
	-- Without the opt-in the old rule keeps it: it still reaches the bay's lowest face.
	local all = {}
	for i = 1, #ring do
		all[i] = true
	end
	check(#VoxelCut.loose(ring, all, 0, frame.boxes) == 0, "the old rule, unchanged, leaves it in the air")
end

-- A wall cut right across: the upper part does not stay, even beside a neighbour it does not name.
do
	local frame = piece("f", { box(0, -2, 0, 10, 2, 2) }, {}, true)
	local wall = minus({ box(0, 0, 0, 10, 12, 2) }, box(0, 4, 0, 10, 2, 2))
	local neighbour = piece("w2", { box(10, 0, 0, 8, 12, 2) }, { "f" })
	local pieces = { frame, piece("w1", wall, { "f" }), neighbour }
	check(volumeOf(pieces, "w1") == 10 * 6 * 2, "the part left over up top falls")
	check(volumeOf(pieces, "w2") == 8 * 12 * 2, "a piece that does not touch what it names falls whole")
	-- Under a floor edge of the frame it hangs on, as long as that is named too.
	local edge = piece("e", { box(0, 12, 0, 10, 1, 2) }, {}, true)
	check(
		volumeOf({ frame, edge, piece("w1", wall, { "f", "e" }) }, "w1") == 0,
		"hangs on a named floor edge"
	)
end

-- A pane next to a wall fragment: it holds the fragment only while it is part of the same piece and whole.
do
	local frame = piece("f", { box(0, -2, 0, 10, 2, 2) }, {}, true)
	local sill, lintel, glass = box(0, 0, 0, 10, 3, 2), box(2, 7, 0, 4, 2, 2), box(2, 3, 0.5, 4, 4, 0.5)
	check(
		volumeOf({ frame, piece("w1", { sill, glass, lintel }, { "f" }) }, "w1") == 0,
		"glass carries its lintel"
	)
	check(
		volumeOf({ frame, piece("w1", { sill, lintel }, { "f" }) }, "w1") == 16,
		"the pane goes, the lintel falls"
	)
	local other = piece("g", { box(2, 0, 0, 4, 7, 2) }, { "f" })
	check(
		volumeOf({ frame, other, piece("w1", { sill, lintel }, { "f" }) }, "w1") == 16,
		"a neighbour's pane holds nothing"
	)
end

-- A field beside a post: the post holds it only when the field names it.
do
	local frame = piece("f", { box(0, -2, 0, 14, 2, 2) }, {}, true)
	local post = piece("post", { box(10, -2, 0, 4, 16, 4) }, {}, true)
	local high = piece("w1", { box(4, 5, 0, 6, 3, 2) }, { "f" })
	check(volumeOf({ frame, post, high }, "w1") == 36, "touching an unnamed post holds nothing")
	high.restsOn = { "f", "post" }
	check(volumeOf({ frame, post, high }, "w1") == 0, "a named post holds")
	-- Support runs on from piece to piece, and ends when the middle one goes.
	local bay = piece("b1", { box(0, 0, 0, 8, 1, 8) }, { "f" })
	local desk = piece("desk", { box(2, 1, 2, 3, 3, 3) }, { "b1" })
	check(volumeOf({ frame, bay, desk }, "desk") == 0, "a desk stands on its bay")
	bay.boxes = minus(bay.boxes, box(2, 0, 2, 3, 1, 3))
	check(volumeOf({ frame, bay, desk }, "desk") == 27, "no floor left under it")
	check(
		#Attach.loose({ piece("lone", { box(0, 0, 0, 4, 4, 4) }, {}) }) == 0,
		"naming nothing, it stands on its foot"
	)
end

-- Blame: the server settles what one player's cut brought down before another player's cut is applied
-- (DestructionService, answerFor).
do
	local north, south = { who = "north", team = "n" }, { who = "south", team = "s" }
	check(
		RubbleDamage.sameCause(north, { who = "north", team = "n" }),
		"two hits of one player are one cause"
	)
	check(
		not RubbleDamage.sameCause(north, south) and not RubbleDamage.sameCause(north, nil),
		"others are not"
	)
	check(RubbleDamage.sameCause(nil, nil), "nobody and nobody")

	local function bay(id: string): Support.Piece
		return { id = id, role = "slab", storey = 1, intact = 100, remaining = 100, restsOn = {} }
	end
	local pieces = { bay("a"), bay("b") }
	local dirty, cause, fell = false, nil :: any, {} :: { [string]: any }
	local function settle()
		dirty = false
		for _, id in (Support.evaluate(pieces, Config)) do
			fell[id] = cause
			for _, one in pieces do
				if one.id == id then
					one.dead = true
				end
			end
		end
	end
	local function hit(who: any, id: string, remaining: number)
		if dirty and not RubbleDamage.sameCause(cause, who) then
			settle()
		end
		for _, one in pieces do
			if one.id == id and not one.dead then
				one.remaining, dirty, cause = remaining, true, who
			end
		end
	end
	hit(north, "a", 10) -- North destroys a bay
	hit(south, "b", 90) -- South chips another one before anything has settled
	hit(south, "a", 5)
	settle()
	check(fell.a == north and fell.b == nil, "the bay North destroyed falls as North's")
	check(not RubbleDamage.mayHurt(fell.a, "north mate", "n"), "North's teammates are spared")
	check(RubbleDamage.mayHurt(fell.a, "south player", "s"), "enemies are not")
end

-- One rocket is one bite, on a fresh spot and on a worn one. Two grenades still make one.
do
	local needed, forget = Rules.bites.normal.points, Rules.bites.normal.forget
	local wear = Wear.new()
	check(
		Wear.add(wear, 0, 0, 0, needed, needed, 0, 2.5, forget) and #wear.spots == 0,
		"a rocket on a fresh spot"
	)
	Wear.add(wear, 0, 0, 0, 150, needed, 0, 2.5, forget)
	check(
		Wear.add(wear, 0, 0, 0, needed, needed, 0, 2.5, forget) and #wear.spots == 0,
		"on a worn spot, still one"
	)
	check(
		not Wear.add(wear, 0, 0, 0, Rules.burst.normalPoints, needed, 0, 2.5, forget),
		"one grenade is not enough"
	)
	check(Wear.add(wear, 0, 0, 0, Rules.burst.normalPoints, needed, 0, 2.5, forget), "two grenades are")
end

-- A wall of blocks, hit the way DestructionBody cuts: the ragged hole, then the doorway trimmed out.
local function breach(
	wall: { VoxelCut.Box },
	x: number,
	y: number,
	z: number,
	radius: number,
	seed: number,
	unit: number,
	door: VoxelCut.Box?
): ({ VoxelCut.Box }, number)
	local out, extra = {}, 0
	for _, one in wall do
		local classify, bounds = Hole.make(x, y, z, radius, seed, Config.roughness, Config.rimWidth)
		local kept, rim = VoxelCut.cut(one, bounds, classify, unit)
		local made = table.clone(kept)
		table.move(rim, 1, #rim, #made + 1, made)
		if door then
			made = minus(made, door)
		end
		extra += #made - 1
		table.move(made, 1, #made, #out + 1, out)
	end
	return out, extra
end

local function clear(wall: { VoxelCut.Box }, door: VoxelCut.Box): boolean
	for _, one in wall do
		if ChunkPlan.overlaps(one, door) then
			return false
		end
	end
	return true
end

-- The doorway: at least 4 wide and 6 high down to the foot, wherever a low hit lands.
do
	local rules = Rules.rocket.door
	check(rules.width >= 4 and rules.height >= 6, "the owner's doorway")
	local extent = box(0, 0, 0, 16, 12, 2)
	local wall = { box(0, 0, 0, 8, 7.5, 2), box(8, 0, 0, 8, 7.5, 2), box(0, 7.5, 0, 16, 4.5, 2) }
	check(Breach.door(extent, 8, 9, 0, rules) == nil, "aimed high: only the hole")
	check(Breach.door(box(0, 0, 0, 16, 2, 16), 8, 1, 8, rules) == nil, "not a wall")
	check(Breach.door(box(0, 0, 0, 3, 12, 2), 1, 3, 0, rules) == nil, "too narrow to walk through")
	local turned = Breach.door(box(0, 0, 0, 2, 12, 16), 0, 3, 15.8, rules) :: VoxelCut.Box
	check(turned.sz == 4 and turned.z == 12 and turned.sx == 3, "a wall along z, hit by its end")
	local every = true
	for seed = 1, 200 do
		local x, y = (seed * 0.83) % 16, (seed * 0.37) % rules.aim
		local door = Breach.door(extent, x, y, 0, rules) :: VoxelCut.Box
		local cut = breach(wall, x, y, 0, Rules.rocket.normalRadius, seed, 2, door)
		every = every
			and door.x >= 0
			and door.x + door.sx <= 16
			and door.x == math.round(door.x * 2) / 2
			and door.y == 0
			and clear(cut, box(door.x, 0, 0, 4, 6, 2))
	end
	check(every, "200 low hits, each leaves a clear 4 x 6 opening, seams included")
end

-- What a hole costs: extra parts on a wall of 8 x 12 x 2 blocks, seeds 1 to 200.
do
	local function report(
		name: string,
		wall: { VoxelCut.Box },
		unit: number,
		radius: number,
		at: (number) -> (number, number),
		door: boolean
	): number
		local all, total = {}, 0
		for seed = 1, 200 do
			local x, y = at(seed)
			local hole = if door
				then Breach.door(box(0, 0, 0, 16, 12, 2), x, y, 0, Rules.rocket.door)
				else nil
			local _, extra = breach(wall, x, y, 0, radius, seed, unit, hole)
			table.insert(all, extra)
			total += extra
		end
		table.sort(all)
		print(
			`{name}: extra parts mean {string.format("%.1f", total / #all)}, p95 {all[190]}, max {all[200]}`
		)
		return total / #all
	end
	local one = { box(0, 0, 0, 8, 12, 2) }
	local seam = { box(0, 0, 0, 8, 12, 2), box(8, 0, 0, 8, 12, 2) }
	local bands = {}
	for _, x in { 0, 8 } do
		for _, y in { { 0, 1 }, { 1, 6.5 }, { 7.5, 4.5 } } do
			table.insert(bands, box(x, y[1], 0, 8, y[2], 2))
		end
	end
	local function middle(): (number, number)
		return 4, 6
	end
	local function onSeam(): (number, number)
		return 8, 6
	end
	local function onBands(): (number, number)
		return 8, 7.5
	end
	local function low(seed: number): (number, number)
		return (seed * 0.83) % 16, 3
	end
	for _, unit in { 1, 2 } do
		report(`cut {unit}, rifle, one block`, one, unit, Rules.bites.normal.radius, middle, false)
		report(`cut {unit}, rifle, seam`, seam, unit, Rules.bites.normal.radius, onSeam, false)
		report(`cut {unit}, rocket, one block`, one, unit, Rules.rocket.normalRadius, middle, false)
		report(`cut {unit}, rocket, seam`, seam, unit, Rules.rocket.normalRadius, onSeam, false)
		report(
			`cut {unit}, rocket, seam and colour bands`,
			bands,
			unit,
			Rules.rocket.normalRadius,
			onBands,
			false
		)
		report(`cut {unit}, rocket doorway, seam`, seam, unit, Rules.rocket.normalRadius, low, true)
	end
	local fine = report("unit 2 budget check", one, 2, 2, middle, false)
	check(fine <= 8, "steps of 2 keep a hole in one block at 8 extra parts")
end

-- Rubble thrown by a blast: how much, where it lands, how it flies and which of it goes.
do
	local rules = Config.debris
	local random = 0
	local function next01(): number
		random = (random * 1103515245 + 12345) % 2147483648
		return random / 2147483648
	end
	local low, high = math.huge, 0
	local clearDoor, solidBig = true, true
	for _ = 1, 500 do
		-- A doorway takes 48 to 90 cubic studs out of a wall 2 thick.
		local pieces = Debris.pieces(48 + next01() * 42, rules, next01)
		local lying = 0
		for _, piece in pieces do
			local halves = if piece.big then Debris.halves(piece.size) else { piece.size }
			lying += #halves
			local spot = Debris.spot(piece.size, 2, rules, next01)
			for _, size in halves do
				if Debris.solid(size, rules) then
					-- The halves move apart through the wall only, so `u` stays.
					for _, v in { spot.v - rules.breakSpread / 2, spot.v, spot.v + rules.breakSpread / 2 } do
						clearDoor = clearDoor and math.abs(spot.u) >= 2 + Debris.reach(size)
						clearDoor = clearDoor
							and not Debris.blocks({ u = spot.u, v = v }, Debris.reach(size), 2, 1.5)
					end
				else
					solidBig = solidBig and Debris.volume(size) < rules.solidVolume
				end
			end
			check(Debris.volume(piece.size) < 100, "no thrown piece is big enough to hurt")
		end
		low, high = math.min(low, lying), math.max(high, lying)
	end
	print(`rubble per doorway: {low} to {high} lying pieces`)
	check(low >= 9 and high <= 11, "9 to 11 pieces a doorway")
	check(clearDoor, "nothing solid lies in the doorway, after the break either")
	check(solidBig, "only small pieces are walked through")
	check(#Debris.pieces(2, rules, next01) == 0, "a scratch throws nothing")

	local flight = Debris.flight(3, 1, rules.rise, Config.gravity)
	check(
		math.abs(Debris.height(3, flight, Config.gravity, flight.seconds) - 1) < 1e-6,
		"lands where planned"
	)
	check(flight.speed >= rules.hardSpeed, "a piece out of a ground floor wall lands hard enough to break")

	-- Ten doorways in ten seconds, all in one place and then spread out: the limits hold.
	local list: { Debris.Lying } = {}
	local born = 0
	local function add(x: number, volume: number)
		born += 1
		table.insert(list, { volume = volume, born = born, x = x, y = 0, z = 0 })
		local out = Debris.evict(list, rules)
		table.sort(out, function(a: number, b: number)
			return a > b
		end)
		for _, i in out do
			table.remove(list, i)
		end
	end
	for i = 1, 70 do
		add(0, if i % 2 == 0 then 6 else 1)
	end
	check(#list == rules.maxPerPlace, "the limit for one place holds")
	local small = 0
	for _, one in list do
		small += if one.volume < rules.solidVolume then 1 else 0
	end
	check(small == 0, "small pieces go before big ones")
	check(list[1].born > 70 - rules.maxPerPlace * 2, "the oldest go first")
	for i = 1, 500 do
		add(i * 7, 6)
	end
	check(#list <= rules.maxLying, "the limit for the server holds")
	table.clear(list)
	check(#Debris.evict(list, rules) == 0, "nothing to take from nothing")
end

-- What a blast leaves too thin or too low to be a block goes with it.
do
	local function rect(u0: number, u1: number, y0: number, y1: number): Remnants.Rect
		return { u0 = u0, u1 = u1, y0 = y0, y1 = y1 }
	end
	local function area(list: { Remnants.Rect }): number
		local total = 0
		for _, r in list do
			total += (r.u1 - r.u0) * (r.y1 - r.y0)
		end
		return total
	end
	local least = Config.leastBlock
	local over = { rect(0, 20, 14, 17) } -- the floor edge
	local region = rect(2, 10, 0, 8)
	-- A doorway from 2.5 to 10 up to 6: a sliver at the post, a low sill, a lintel above.
	local walls = {
		rect(0, 1.5, 0, 6),
		rect(2.5, 6, 0, 1.5),
		rect(0, 20, 6, 14),
		rect(10, 20, 0, 6),
	}
	local gone = Remnants.find(walls, over, region, least)
	check(area(gone) == 1.5 * 6 + 3.5 * 1.5, "the sliver by the post and the low sill go")
	-- A blast that leaves a strip under the floor edge leaves it: the edge holds it.
	local lintel = { rect(0, 20, 12, 14), rect(0, 2, 0, 12), rect(16, 20, 0, 12) }
	check(
		area(Remnants.find(lintel, over, rect(4, 12, 4, 13), least)) == 0,
		"a strip under a floor edge stays"
	)
	-- A narrow strip far from the blast is the wall's own design.
	local far = { rect(0, 1, 0, 14), rect(5, 20, 0, 14) }
	check(#Remnants.find(far, over, rect(10, 14, 0, 6), least) == 0, "a sliver the blast did not reach stays")
	check(#Remnants.find({ rect(0, 20, 0, 14) }, over, region, least) == 0, "a whole wall loses nothing")
	-- A ragged tooth on a solid wall is squared off.
	local tooth = { rect(8, 20, 0, 14), rect(6, 8, 4, 6) }
	check(area(Remnants.find(tooth, over, region, least)) == 4, "a tooth goes")
end

-- What the server asks of the wall behind a sign, and of painted details beside a blast.
do
	local function rect(u0: number, u1: number, y0: number, y1: number): Remnants.Rect
		return { u0 = u0, u1 = u1, y0 = y0, y1 = y1 }
	end
	local sign = rect(0, 4, 4, 8)
	check(Remnants.share(sign, { rect(-10, 10, 0, 14) }) == 1, "a whole wall backs all of a sign")
	check(Remnants.share(sign, { rect(0, 2, 0, 14) }) == 0.5, "half a wall backs half of it")
	check(Remnants.share(sign, { rect(0, 2, 0, 14), rect(0, 2, 0, 14) }) == 0.5, "two layers count once")
	check(Remnants.share(sign, { rect(4, 9, 0, 14) }) == 0, "a wall beside it backs nothing")
end

-- One blast notes the same hole for every piece it cut: the slivers are looked for once.
do
	local door = { x = 0, y = 0, z = 0, sx = 4, sy = 6, sz = 3 }
	local holes = {
		{ centre = 1, reach = 3, door = door },
		{ centre = 1, reach = 3, door = door },
		{ centre = 1, reach = 3 },
		{ centre = 2, reach = 3, door = door },
	}
	check(#Remnants.distinct(holes) == 3, "repeated holes are dropped, different ones kept")
end

-- A rocket doorway is never undercut: what stands beside it stands on the floor.
do
	for _, high in { 1, 5 } do
		local classify, bounds = Hole.make(0, high, 0, 3, 7, 0.22, 0, 0)
		local uneven = 0
		for x = -5, 5 do
			for y = 0, 3 do
				-- The jitter goes by 2-stud cell, so compare within one.
				local low = y - y % 2
				uneven += if classify(x + 0.5, y + 0.5, 0) ~= classify(x + 0.5, low + 0.5, 0) then 1 else 0
			end
		end
		check(uneven == 0 and bounds.y0 <= 0, `a doorway hit {high} up is as wide at the floor as above it`)
	end
end

check(Config.cityStage == 1, "the city's breakable walls are switched on")

-- The jagged way of breaking a wall.
do
	local shape = Config.jagged.shape
	local wall = { u0 = -13.5, u1 = 17, y0 = 0, y1 = 12.5 }
	local function meets(r: any, o: any): boolean
		return r.u0 < o.u1 and r.u1 > o.u0 and r.y0 < o.y1 and r.y1 > o.y0
	end
	local function after(shots: { number }, seed: number)
		local boxes = { box(wall.u0, 0, 0, wall.u1 - wall.u0, wall.y1, 2) }
		local passages = {}
		for i, u in shots do
			local plan = Jagged.plan(wall, u, 3, seed + i, shape)
			table.insert(passages, (assert(plan.passage, "a low hit opens a passage")))
			for _, c in plan.cuts do
				boxes = minus(boxes, box(c.u0, c.y0, -1, c.u1 - c.u0, c.y1 - c.y0, 4))
			end
		end
		return boxes, passages
	end
	local clear, wide, uneven, most = true, true, 0, true
	for seed = 1, 200 do
		local u = (seed % 29) - 12
		local boxes, passages = after({ u }, seed * 7)
		local p = passages[1]
		wide = wide and p.u1 - p.u0 == shape.width and p.y1 - p.y0 == shape.height and p.y0 == wall.y0
		for _, b in boxes do
			clear = clear and not meets({ u0 = b.x, u1 = b.x + b.sx, y0 = b.y, y1 = b.y + b.sy }, p)
		end
		-- How high the wall still stands, every stud along the hole.
		local heights, seen = {}, 0
		for at = p.u0 - 4, p.u1 + 3 do
			-- From the floor up, to the first gap.
			local high = 0
			local solid = true
			while solid and high < wall.y1 do
				solid = false
				for _, b in boxes do
					if
						at + 0.25 > b.x
						and at + 0.25 < b.x + b.sx
						and high + 0.25 > b.y
						and high + 0.25 < b.y + b.sy
					then
						solid = true
						high += 0.5
						break
					end
				end
			end
			if not heights[high] then
				heights[high] = true
				seen += 1
			end
		end
		if seen >= 3 then
			uneven += 1
		end
		local left = VoxelCut.volume(after({ -10, -2, 6, 13 }, seed * 7))
		most = most and left < (wall.u1 - wall.u0) * wall.y1 * 2 * 0.6
	end
	check(wide, "jagged: the passage is 5 wide and 7 high, down to the floor")
	check(clear, "jagged: nothing stands in the passage")
	check(uneven >= 175, `jagged: what stays beside a hole has different heights ({uneven} of 200)`)
	check(most, "jagged: four rockets take most of the wall")
	local one, two = Jagged.plan(wall, 2, 3, 41, shape), Jagged.plan(wall, 2, 3, 41, shape)
	check(#one.cuts == #two.cuts and #one.shards == #two.shards, "jagged: the same seed gives the same hole")
	local crack = Jagged.plan(wall, 2, 1, 5, shape, true)
	check(#crack.cuts == 0 and #crack.shards >= 8, "jagged: a crack moves blocks and takes nothing")
	local high = Jagged.plan(wall, 2, 10, 5, shape)
	check(high.passage == nil and #high.cuts > 0, "jagged: a high hit opens no passage")
end

print(`{checks - failures}/{checks} checks passed`)
if failures > 0 then
	process.exit(1)
end
