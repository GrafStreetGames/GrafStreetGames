--!strict
-- The feet of the buildings and towers: the walls of the old street. About every 40 studs a wall has one lit cluster
-- (a frosted shop front, a stall, a shutter under a small sign, or pipes with a vent); between them it stays calm.
-- Where a wall run or a stair passes, and on the towers, the wall stays flat.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Rooms = require("../Shops/Rooms")
local Shared = require("./shared")

local SMALL = { "cup", "fish", "drop", "bolt", "moon" }
local CEILING, DOOR_HIGH = 10, 8.6 -- of the shop rooms, which all stand at street height

return function(k: Kit.Kit)
	local UNDER, blocks = Layout.UNDER, Layout.blocks
	local box = k.box
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash

	local FAMILY = {
		{ rgb = Shared.BRICK, material = "Concrete" },
		{ rgb = Shared.SLATE, material = "Concrete" },
		{ rgb = Shared.RUST, material = "CorrodedMetal" },
		{ rgb = Shared.CONCRETE, material = "Concrete" },
	}
	-- Shutters are not all one grey.
	local SHUTTERS = { Shared.SHUTTER, { 58, 110, 112 }, { 134, 82, 52 }, { 150, 122, 66 } }
	-- The walls with their lit clusters. Every room is decided before any body is made: the boxes of neighbours
	-- overlap, and each body has to leave all the rooms open.
	local _, long = Shared.walls()
	type Cluster = { at: number, half: number, number: number, kind: number, room: Rooms.Room? }
	local plans: { { Cluster } } = {}
	local taken: { Rooms.Room } = {}
	local avoid: { Rooms.Rect } = {}
	for _, w in Layout.wells do
		table.insert(avoid, w)
	end
	for _, t in Layout.towers do
		table.insert(avoid, t.box)
	end
	local solids: { number } = {} -- which block is which body, as Shared.walls counts them
	for i, b in blocks do
		if b.bottom < UNDER then
			table.insert(solids, i)
		end
	end
	local function free(x: number, z: number): boolean
		return not Layout.hit(Layout.solidLow, x, z, 0.5)
			and not Layout.hit(Layout.wells, x, z, 2)
			and Layout.radius(x, z) > Layout.R_STREET
			and math.abs(x) < 432
			and math.abs(z) < 470
			and not (math.abs(x) < 72 and math.abs(z) > 366)
	end
	local sites: { [number]: Rooms.Site } = {}
	local clusters = 0
	for index, run in long do
		plans[index] = {}
		local count = math.floor(run.wide / 38 + 0.6)
		if count < 1 or run.flush then
			continue
		end
		local slot = run.wide / count
		for c = 1, count do
			local at = run.at - run.wide / 2 + (c - 0.5) * slot
			local half = math.min(slot / 2 - 1.2, 6.5)
			if half < 3 then
				continue
			end
			clusters += 1
			local kind = if run.tower then clusters % 2 * 2 else clusters % 4
			local cluster: Cluster = { at = at, half = half, number = clusters, kind = kind, room = nil }
			plans[index][c] = cluster
			-- Kind 3 is pipes; a tower's base has its lobby and no shops.
			if run.tower or kind == 3 then
				continue
			end
			local site = sites[run.block]
			if not site then
				site = { box = blocks[solids[run.block]].box, rooms = {}, free = free }
				sites[run.block] = site
			end
			local wide = math.min(slot / 2 - 1.2, 7)
			cluster.room =
				Rooms.fit(site, { face = run.face, at = run.plane }, at - wide, at + wide, taken, avoid)
		end
	end
	for block = 1, #solids do
		if sites[block] then
			Rooms.connect(sites[block], taken, avoid)
		end
	end
	-- A room with only its own front would be a trap: it stays shut.
	for _, list in plans do
		for _, cluster in list do
			local room = cluster.room
			if room and not room.exit then
				table.remove(taken, table.find(taken, room) :: number)
				cluster.room = nil
			end
		end
	end
	local holes: { Rooms.Rect } = {}
	for _, room in taken do
		table.insert(holes, room.rect)
		for _, p in room.passages do
			table.insert(holes, p)
		end
	end

	for i, b in blocks do
		local q = b.box
		if b.bottom < UNDER then
			local family = FAMILY[math.floor((i - 1) / 2) % #FAMILY + 1]
			local pale = Shared.DADO[math.floor((i - 1) / 2) % #FAMILY + 1]
			local function solid(r: Rooms.Rect, y0: number, y1: number, rgb: Shared.Rgb, material: string)
				box("UnderBlocks", b.name, r[1], y0, r[2], r[3], y1, r[4], rgb, { material = material })
			end
			local mine: { Rooms.Rect } = {}
			for _, h in holes do
				if h[1] < q[3] and h[3] > q[1] and h[2] < q[4] and h[4] > q[2] then
					table.insert(mine, h)
				end
			end
			if #mine == 0 then
				solid(q, -9, Shared.DADO_TOP, pale, "Concrete")
				solid(q, Shared.DADO_TOP, UNDER, family.rgb, family.material)
			else
				solid(q, -9, -0.2, pale, "Concrete")
				for _, r in Rooms.carve(q, mine) do
					solid(r, -0.2, Shared.DADO_TOP, pale, "Concrete")
					solid(r, Shared.DADO_TOP, CEILING, family.rgb, family.material)
				end
				solid(q, CEILING, UNDER, family.rgb, family.material)
			end
		end
	end

	local _, long = Shared.walls()
	local function metal(material: string): Kit.Options
		return { material = material, solid = false, shadow = false }
	end

	local steams = 0
	for index, run in long do
		local a0, a1 = run.at - run.wide / 2, run.at + run.wide / 2
		local function on(name, from, to, y0, y1, d0, d1, rgb, options: Kit.Options?, where: string?): any
			local at = where or "UnderBlocks"
			return Shared.slab(k, at, name, run, from, to, y0, y1, d0, d1, rgb, options or DECOR)
		end
		local function glow(name, from, to, y0, y1, d0, d1, rgb)
			return on(name, from, to, y0, y1, d0, d1, rgb, GLOW, "Glow")
		end
		-- A small window in a dark frame: a lit room below a half-drawn blind.
		local function window(at: number, warm: boolean)
			local half = hash(at, run.plane)
			local low = 15.4 + math.floor(half * 3) * 0.6
			local lit = if warm then { 168, 122, 78 } else { 92, 138, 146 }
			local blind = if warm then { 92, 62, 46 } else { 48, 74, 86 }
			on("window frame", at - 2.1, at + 2.1, 13.5, 17.9, 0, 0.15, Shared.TRIM)
			glow("window", at - 1.6, at + 1.6, 14, low, 0, 0.32, lit)
			glow("blind", at - 1.6, at + 1.6, low, 17.4, 0, 0.32, blind)
			on("sill", at - 2.3, at + 2.3, 13.1, 13.6, 0, 0.6, Shared.TRIM)
		end
		local foot: any = nil
		if run.tower then
			-- Pale cladding over the dark base, in three bands that leave the wall-run stripes their own place.
			for _, band in { { -0.1, 3.9 }, { 4.5, 10.9 }, { 11.5, UNDER - 0.2 } } do
				local rgb = if band[1] < 8 then { 156, 170, 200 } else Shared.BASE
				foot = on("cladding", a0, a1, band[1], band[2], 0, 0.1, rgb)
			end
			if not run.flush then
				for at = a0 + 12, a1 - 6, 24 do
					on("joint", at, at + 0.5, -0.1, UNDER - 0.3, 0.1, 0.45, Shared.TRIM, metal("Metal"))
				end
			end
		elseif run.flush then
			foot = on("coping", a0 + 0.07, a1 - 0.07, 22.2, 23.04, 0, 0.86, Shared.TRIM)
		else
			-- The plinth, broken at every doorway.
			local doors: { { number } } = {}
			for _, cluster in plans[index] do
				if cluster.room then
					local d0, d1 = Rooms.doorway(cluster.room, cluster.number)
					table.insert(doors, { d0 - 0.54, d1 + 0.54 })
				end
			end
			table.sort(doors, function(a, b)
				return a[1] < b[1]
			end)
			local from = a0 + 0.11
			table.insert(doors, { a1 - 0.11, a1 - 0.11 })
			for _, door in doors do
				if door[1] - from > 0.2 then
					local made = on("plinth", from, door[1], 0, 1.3, 0, 0.55, Shared.FOOT)
					foot = foot or made
				end
				from = door[2]
			end
			if math.floor((run.block - 1) / 2) % #FAMILY == 0 and Layout.radius(run.x, run.z) < 300 then
				Shared.masonry(k, run, a0, a1, 18.6, UNDER - 2)
			end
			on("ledge", a0 + 0.1, a1 - 0.1, 10.8, 11.6, 0, 1.35, Shared.CONCRETE)
		end

		-- One soft band of blue haze along a long wall: figures stand out against it.
		if run.wide >= 18 then
			local n = Layout.WAY[run.face]
			local function point(at: number): any
				local d = 2.4
				return if n[1] ~= 0
					then k.V.new(run.plane + n[1] * d, 4, at)
					else k.V.new(at, 4, run.plane + n[2] * d)
			end
			local beam = Shared.shaft(k, foot, point(a0 + 1), point(a1 - 1), 8, 8, { 70, 112, 176 }, 0.8)
			-- Faded out at both ends, so that it is air and not a sheet.
			beam.Transparency = k.r.NumberSequence.new({
				k.r.NumberSequenceKeypoint.new(0, 1),
				k.r.NumberSequenceKeypoint.new(0.3, 0.9),
				k.r.NumberSequenceKeypoint.new(0.7, 0.9),
				k.r.NumberSequenceKeypoint.new(1, 1),
			})
			beam.Segments = 8
		end

		local count = math.floor(run.wide / 38 + 0.6)
		if count < 1 then
			if run.wide >= 9 and hash(run.x, run.z) > 0.75 then
				window(run.at, index % 3 ~= 0)
			end
			continue
		end
		local slot = run.wide / count
		for c = 1, count do
			local at = a0 + (c - 0.5) * slot
			local half = math.min(slot / 2 - 1.2, 6.5)
			local h = hash(at + run.plane, index)
			if slot >= 30 and h > 0.55 then
				window(at + (if h > 0.5 then 1 else -1) * (slot / 2 - 3.5), h > 0.3)
			end
			if run.flush then
				-- Only above the height where players run along.
				if h > 0.45 then
					window(at, h > 0.7)
				end
				continue
			end
			local cluster = plans[index][c]
			if not cluster then
				continue
			end
			local number, kind, room = cluster.number, cluster.kind, cluster.room
			local glass = Shared.BACKLIT[(number % 3) + 1]
			if kind < 3 then
				if room then
					Rooms.build(k, room, {
						group = "UnderBlocks",
						floor = 0,
						ceiling = CEILING,
						door = DOOR_HIGH,
						floorRgb = Shared.FOOT,
						floorMaterial = "Concrete",
						lamp = if number % 2 == 0 then { 188, 132, 84 } else { 84, 160, 170 },
						back = glass,
						trim = Shared.TRIM,
						goods = Shared.CLOTH,
						counter = Shared.RUST,
						sparse = true,
					}, number)
				else
					-- Closed for the night. On a tower it lies closer to the wall.
					local n = Layout.WAY[run.face]
					local sunk = if run.tower then 0.15 else 0
					Rooms.shutter(
						k,
						"UnderBlocks",
						{ face = run.face, at = run.plane - (n[1] + n[2]) * sunk },
						at - half,
						at + half,
						0,
						8,
						SHUTTERS[number % #SHUTTERS + 1]
					)
				end
				if room and kind == 1 then
					local cloth = Shared.CLOTH[number % 4 + 1]
					on("awning", at - half - 0.4, at + half + 0.4, 8.9, 9.35, 0, 2.6, cloth, metal("Fabric"))
					on("flap", at - half - 0.3, at + half + 0.3, 8.2, 8.9, 2.4, 2.6, cloth, metal("Fabric"))
				end
				if kind == 2 and (number % 8 == 2 or run.tower) then
					on("sign board", at - 3.4, at + 3.4, 12, 18.4, 0, 0.5, { 16, 15, 22 })
					local colour = if number % 3 == 0 then Shared.CYAN else Shared.AMBER
					Shared.pixels(Shared.ART[SMALL[number % #SMALL + 1]], 0.66, function(along, up, wide)
						glow(
							"sign",
							at + along - wide / 2,
							at + along + wide / 2,
							15.2 + up - 0.33,
							15.2 + up + 0.33,
							0.5,
							0.6,
							colour
						)
					end)
				end
			else
				-- Pipes, a valve wheel, a cabinet and a vent that breathes steam.
				for p = 0, 1 do
					local x = at - half + 1 + p * 1.8
					on(
						"riser",
						x,
						x + 1,
						-0.1,
						22.2,
						0.3,
						1.3,
						if p == 0 then Shared.PIPE else Shared.PIPE2,
						metal("Metal"),
						"Pipes"
					)
				end
				on(
					"wheel",
					at - half + 0.6,
					at - half + 2.4,
					4.6,
					5,
					1.3,
					1.6,
					Shared.RED,
					metal("Metal"),
					"Pipes"
				)
				on("cabinet", at + 0.4, at + 3.4, 2.4, 7.4, 0, 1.1, Shared.PATCH[1], metal("Metal"))
				glow("meter", at + 1, at + 2, 6, 6.6, 1.1, 1.25, Shared.CYAN)
				glow("night window", at + 3.8, at + half, 2.4, 7.4, 0, 0.15, glass)
				if steams < 10 then
					steams += 1
					local mouth = on("steam mouth", at + 1, at + 2, 1.3, 1.6, 0.8, 1.6, Shared.TRIM)
					Shared.steam(k, mouth, 2)
				end
			end
		end
		-- Downpipes between the clusters.
		if not run.flush and not run.tower then
			for c = 1, count - 1 do
				local x = a0 + c * slot
				on("post", x - 0.45, x + 0.45, -0.1, UNDER - 0.13, 0, 0.8, Shared.STEEL, metal("Metal"))
			end
		end
	end
end
