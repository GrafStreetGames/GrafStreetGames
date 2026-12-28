--!strict
-- The feet of the buildings and towers: the walls of the old street. About every 40 studs a wall has one lit cluster
-- (a frosted shop front, a stall, a shutter under a small sign, or pipes with a vent); between them it stays calm.
-- Where a wall run or a stair passes, and on the towers, the wall stays flat.
local Frontage = require("../../parts/Frontage")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Rooms = require("../Shops/Rooms")
local Shared = require("./shared")
local Smooth = require("../../smooth")
local Trades = require("../Upper/ShopSign").trades

local SMALL = { "cup", "fish", "drop", "bolt", "moon" }
local CEILING, DOOR_HIGH = 10, 8.6 -- of the shop rooms, which all stand at street height
-- Back walls of the display fronts, seen through shelves: dim, so that they read as a room and not as a painted rectangle.
local ROOMS = { { 112, 76, 46 }, { 46, 88, 90 }, { 104, 64, 50 }, { 90, 82, 66 } }

return function(k: Kit.Kit)
	local UNDER, blocks = Layout.UNDER, Layout.blocks
	local box = k.box
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash

	local FAMILY = {
		{ rgb = Shared.BRICK, material = "Concrete" },
		{ rgb = Shared.SLATE, material = "Concrete" },
		{ rgb = Shared.RUST, material = "Concrete" },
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
	-- Round the courts of A and C the shops stand side by side as a market; elsewhere calm wall between them.
	local function market(run: Shared.Bay): boolean
		return Layout.court(run.x, run.z) < 90 and not run.tower and not run.flush
	end
	local function shops(run: Shared.Bay): number
		return if market(run) then math.floor(run.wide / 15 + 0.3) else math.floor(run.wide / 40 + 0.6)
	end
	local clusters = 0
	for index, run in long do
		plans[index] = {}
		local count = shops(run)
		if count < 1 or run.flush then
			continue
		end
		local slot = run.wide / count
		for c = 1, count do
			local at = run.at - run.wide / 2 + (c - 0.5) * slot
			local half = math.min(slot / 2 - 1.2, 6)
			if half < 3 then
				continue
			end
			clusters += 1
			local kind = clusters % 4
			local cluster: Cluster = { at = at, half = half, number = clusters, kind = kind, room = nil }
			plans[index][c] = cluster
			-- A tower's base has its lobby and no shops, and some bays hold a door and meters instead of a shop.
			if run.tower or (not market(run) and kind == 3 and half >= 5) then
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
	-- Walls of overlapping buildings share a plane: no room opens where another's bay has its door and meters.
	local services: { Rooms.Rect } = {}
	for index, run in long do
		local front = { face = run.face, at = run.plane }
		for _, cluster in plans[index] do
			if not run.tower and not market(run) and cluster.kind == 3 and cluster.half >= 5 then
				local at, half = cluster.at, cluster.half
				table.insert(services, Rooms.rect(front, at - half, at + half, -0.5, 0))
			end
		end
	end
	for _, list in plans do
		for _, cluster in list do
			local room = cluster.room
			if not room then
				continue
			end
			for _, s in services do
				local r = room.rect
				if r[1] < s[3] and r[3] > s[1] and r[2] < s[4] and r[4] > s[2] then
					for _, site in sites do
						local found = table.find(site.rooms, room)
						if found then
							table.remove(site.rooms, found)
						end
					end
					table.remove(taken, table.find(taken, room) :: number)
					cluster.room = nil
					break
				end
			end
		end
	end
	-- No back door comes out through what stands on a wall: a shut shop, a door with its meters, a downpipe.
	local dressed = table.clone(avoid)
	for index, run in long do
		local front = { face = run.face, at = run.plane }
		local count = shops(run)
		if run.flush or run.tower or count < 1 then
			continue
		end
		local a0, slot = run.at - run.wide / 2, run.wide / count
		for c = 1, count do
			local cluster = plans[index][c]
			if cluster and not cluster.room then
				local at, half = cluster.at, cluster.half + 0.7
				table.insert(dressed, Rooms.rect(front, at - half, at + half, -1, 0))
			end
			if c < count and not market(run) then
				table.insert(dressed, Rooms.rect(front, a0 + c * slot - 0.6, a0 + c * slot + 0.6, -1, 0))
			end
		end
	end
	for block = 1, #solids do
		if sites[block] then
			Rooms.connect(sites[block], taken, dressed)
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
		end
		-- A shop: a dim lit back wall behind shelves and goods, a lamp strip, a counter and bars, framed by
		-- jambs and a head that stand out `depth` studs. The building is solid, so the depth is built forward. `look`:
		-- 0 open shop, 1 market stall with an awning, 2 half-closed shutter.
		local function front(at: number, half: number, seed: number, look: number, depth: number)
			local top = if look == 1 then 8 else 9.2
			local back = ROOMS[seed % #ROOMS + 1]
			local d = depth
			glow("room", at - half, at + half, 2.6, top, 0, 0.16, back)
			glow("lamp strip", at - half + 0.7, at + half - 0.7, top - 0.5, top - 0.2, 0.16, 0.3, Shared.PALE)
			for _, s in { -1, 1 } do
				on("jamb", at + s * half - 0.4, at + s * half + 0.4, -0.14, top, 0, d, Shared.TRIM)
			end
			on("head", at - half - 0.6, at + half + 0.6, top, top + 0.9, 0, d + 0.2, Shared.FOOT)
			on(
				"counter",
				at - half + 0.4,
				at + half - 0.4,
				-0.07,
				2.6,
				0,
				d * 0.93,
				if look == 1 then Shared.RUST else Shared.FOOT,
				metal("Metal")
			)
			-- One shelf of goods, above the counter.
			on("shelf", at - half + 0.4, at + half - 0.4, 5.2, 5.4, 0.16, d * 0.4, Shared.TRIM)
			for g = 0, 1 do
				local x = at - half + 0.9 + g * (half - 0.4) + hash(seed + g, 1) * 1.4
				local high, wide = 0.7 + hash(g, seed) * 1.1, 1.2 + hash(1, g + seed) * 1.8
				if g == 0 or d > 1 then
					on(
						"goods",
						x,
						x + wide,
						5.4,
						5.4 + high,
						0.16,
						d * 0.36,
						Shared.CLOTH[(g + seed) % 4 + 1]
					)
				end
			end
			if look == 2 then
				local rgb = SHUTTERS[seed % #SHUTTERS + 1]
				on(
					"shutter",
					at - half + 0.4,
					at + half - 0.4,
					6,
					top,
					d * 0.62,
					d * 0.78,
					rgb,
					metal("Metal")
				)
				for r = 0, 1 do
					on(
						"rib",
						at - half + 0.4,
						at + half - 0.4,
						6.5 + r * 1.3,
						6.8 + r * 1.3,
						d * 0.78,
						d * 0.9,
						Shared.TRIM
					)
				end
			else
				-- Bars.
				local x = at + (hash(seed, 3) - 0.5) * half
				on("bar", x - 0.15, x + 0.15, 2.6, top, d * 0.6, d * 0.8, Shared.TRIM)
			end
			if look == 1 then
				local cloth = Shared.CLOTH[seed % 4 + 1]
				on("awning", at - half - 0.6, at + half + 0.6, 8.9, 9.3, 0, 3.2, cloth, metal("Fabric"))
			end
		end

		-- Between the shops: a door in a recess, meter boxes, a vent, posters and a bundle of cables.
		local function services(at: number, seed: number)
			on("door", at - 4.4, at - 1.6, -0.1, 7.4, -0.03, 0.2, { 26, 24, 30 }, metal("Metal"))
			for _, x in { at - 4.8, at - 1.6 } do
				on("door frame", x, x + 0.4, -0.1, 7.4, 0, 0.8, Shared.FOOT)
			end
			on("lintel", at - 5, at - 1, 7.4, 8, 0, 1.1, Shared.FOOT)
			glow("door lamp", at - 3.6, at - 2.4, 8, 8.4, 0.2, 0.8, Shared.ORANGE)
			on("cabinet", at - 0.6, at + 1.4, 2.6, 6.2, 0, 0.9, Shared.PATCH[seed % 4 + 1], metal("Metal"))
			glow("meter", at - 0.2, at + 0.6, 5, 5.5, 0.9, 1, Shared.CYAN)
			on("conduit", at + 0.2, at + 0.5, 6.2, 14, 0, 0.4, Shared.TRIM, metal("Metal"), "Pipes")
			on("poster", at + 3.3, at + 5, 2.8, 6.6, 0, 0.08, Shared.CLOTH[(seed + 1) % 4 + 1])
			on("vent", at - 0.4, at + 2.6, 8, 10.2, 0, 0.3, Shared.STEEL, metal("DiamondPlate"))
			on("louvre", at - 0.3, at + 2.5, 8.9, 9.2, 0.3, 0.55, Shared.TRIM)
		end

		if Smooth.front(run) then
			-- The smooth trial: one flush wall in place of the plinth, ledge, fronts and posts.
			local count = shops(run)
			-- The wall is built in its own frame; this turns a place along the street into u.
			local n = Layout.WAY[run.face]
			local way = if n[1] ~= 0 then -n[1] else n[2]
			local function stretch(from: number, to: number): { number }
				local p, q = (from - run.at) * way, (to - run.at) * way
				return { math.min(p, q), math.max(p, q) }
			end
			local list: { Frontage.Shop } = {}
			for c = 1, count do
				local cluster = plans[index][c]
				if not cluster then
					continue
				end
				local room = cluster.room
				local doorway: { number }? = nil
				if room then
					local kind = Trades[cluster.number % #Trades + 1]
					Rooms.build(k, room, {
						group = "UnderBlocks",
						floor = 0,
						ceiling = CEILING,
						door = DOOR_HIGH,
						kind = kind.kind,
						trim = Shared.TRIM,
					}, cluster.number)
					local d0, d1 = Rooms.doorway(room, cluster.number)
					doorway = stretch(d0, d1)
				end
				table.insert(list, {
					at = (cluster.at - run.at) * way,
					half = cluster.half,
					number = cluster.number,
					door = not market(run) and cluster.kind == 3 and cluster.half >= 5,
					doorway = doorway,
				})
			end
			local passages: { { number } } = {}
			local along = if n[1] ~= 0 then 2 else 1
			local across = 3 - along
			for _, h in holes do
				if
					(math.abs(h[across] - run.plane) < 0.1 or math.abs(h[across + 2] - run.plane) < 0.1)
					and h[along + 2] > a0
					and h[along] < a1
				then
					table.insert(passages, stretch(h[along], h[along + 2]))
				end
			end
			local family = math.floor((solids[run.block] - 1) / 2) % #FAMILY + 1
			local x = if n[1] ~= 0 then run.plane else run.at
			local z = if n[1] ~= 0 then run.at else run.plane
			Frontage(k, Smooth.frame(k, x, z, n[1], n[2]), {
				half = run.wide / 2,
				dado = Shared.DADO[family],
				body = FAMILY[family].rgb,
				shops = list,
				passages = passages,
				seed = run.plane,
				group = "UnderBlocks",
			})
			continue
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
			-- And at every back door that comes out here.
			local along = if Layout.WAY[run.face][1] ~= 0 then 2 else 1
			local across = 3 - along
			for _, h in holes do
				if
					(math.abs(h[across] - run.plane) < 0.1 or math.abs(h[across + 2] - run.plane) < 0.1)
					and h[along + 2] > a0
					and h[along] < a1
				then
					table.insert(doors, { h[along], h[along + 2] })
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
				from = math.max(from, door[2])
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
			local beam = Shared.shaft(k, foot, point(a0 + 1), point(a1 - 1), 8, 8, { 100, 114, 146 }, 0.82)
			-- Faded out at both ends, so that it is air and not a sheet.
			beam.Transparency = k.r.NumberSequence.new({
				k.r.NumberSequenceKeypoint.new(0, 1),
				k.r.NumberSequenceKeypoint.new(0.3, 0.9),
				k.r.NumberSequenceKeypoint.new(0.7, 0.9),
				k.r.NumberSequenceKeypoint.new(1, 1),
			})
			beam.Segments = 8
		end

		local count = shops(run)
		-- Built panels above the shop floor: upright joints.
		if not run.flush and not run.tower and Layout.radius(run.x, run.z) < 300 then
			for x = a0 + 8, a1 - 6, 24 do
				on("panel joint", x, x + 0.25, 11.7, UNDER - 0.4, 0, 0.14, Shared.TRIM)
			end
		end
		if count < 1 then
			if run.wide >= 9 and hash(run.x, run.z) > 0.75 then
				window(run.at, index % 3 ~= 0)
			end
			continue
		end
		local slot = run.wide / count
		for c = 1, count do
			local at = a0 + (c - 0.5) * slot
			local half = math.min(slot / 2 - 1.2, 6)
			local h = hash(at + run.plane, index)
			if slot >= 30 and h > 0.75 then
				window(at + (if h > 0.5 then 1 else -1) * (slot / 2 - 3.5), h > 0.3)
			end
			if run.flush then
				-- Only above the height where players run along.
				if h > 0.7 then
					window(at, h > 0.7)
				end
				continue
			end
			local cluster = plans[index][c]
			if not cluster then
				continue
			end
			local number, kind, room = cluster.number, cluster.kind, cluster.room
			-- Depth where one walks past: round the middle and in the courts of A and C. Towers stay flat.
			local x, z = math.abs(run.x), math.abs(run.z)
			local near = Layout.radius(run.x, run.z) < 215
				or Layout.court(run.x, run.z) < 90
				or (x > 215 and x < 270 and z < 180)
				or (x < 30 and z < 300)
			local depth = if run.tower then 0.55 elseif near then 2.1 else 1.2
			local stall = market(run)
			if run.tower then
				front(at, half, number, 0, depth)
			elseif not stall and kind == 3 and half >= 5 then
				services(at, number)
			else
				if room then
					local kind = Trades[number % #Trades + 1]
					Rooms.build(k, room, {
						group = "UnderBlocks",
						floor = 0,
						ceiling = CEILING,
						door = DOOR_HIGH,
						kind = kind.kind,
						trim = Shared.TRIM,
					}, number)
					-- The trade's picture over the door.
					local mid = (room.a0 + room.a1) / 2
					local plate = on("shop sign", mid - 3, mid + 3, 8.75, 10.55, 0.1, 0.6, { 26, 26, 36 })
					local n = Layout.WAY[run.face]
					local gui = k.effect(plate, "SurfaceGui", {
						Face = k.r.Enum.NormalId[if n[1] > 0
							then "Right"
							elseif n[1] < 0 then "Left"
							elseif n[2] > 0 then "Back"
							else "Front"],
						CanvasSize = k.r.Vector2.new(240, 72),
						LightInfluence = 0,
						MaxDistance = 320,
					})
					for _, p in kind.icon do
						local rgb = if p[5] then { p[5], p[6], p[7] } else kind.text
						k.effect(gui, "Frame", {
							Position = k.r.UDim2.fromScale(0.05 + p[1] * 0.04, 0.9 - p[4] * 0.133),
							Size = k.r.UDim2.fromScale((p[3] - p[1]) * 0.04, (p[4] - p[2]) * 0.133),
							BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
							BorderSizePixel = 0,
						})
					end
					local words = k.text(gui, kind.names[number % #kind.names + 1], kind.text)
					words.FontFace = k.r.Font.fromEnum(k.r.Enum.Font.Arcade)
					words.Position = k.r.UDim2.fromScale(0.34, 0.16)
					words.Size = k.r.UDim2.fromScale(0.62, 0.68)
				else
					-- Closed for the night.
					local rgb = SHUTTERS[number % #SHUTTERS + 1]
					Rooms.shutter(
						k,
						"UnderBlocks",
						{ face = run.face, at = run.plane },
						at - half,
						at + half,
						0,
						8,
						rgb,
						number
					)
				end
				if not stall and number % 8 == 2 then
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
			end
			-- A steaming mouth at the foot of some shops that are shut.
			if not run.tower and not room and number % 9 == 4 and steams < 6 then
				steams += 1
				local mouth =
					on("steam mouth", at + half - 1, at + half, 1.3, 1.6, depth, depth + 0.6, Shared.TRIM)
				Shared.steam(k, mouth, 2)
			end
		end
		-- Downpipes between the clusters.
		if not run.flush and not run.tower and not market(run) then
			for c = 1, count - 1 do
				local x = a0 + c * slot
				on("post", x - 0.45, x + 0.45, -0.1, UNDER - 0.13, 0, 0.8, Shared.STEEL, metal("Metal"))
			end
		end
	end
end
