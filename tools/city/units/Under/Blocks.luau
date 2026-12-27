--!strict
-- The feet of the buildings and towers: the walls of the old street. About every 40 studs a wall has one lit cluster
-- (a frosted shop front, a stall, a shutter under a small sign, or pipes with a vent); between them it stays calm.
-- Where a wall run or a stair passes, and on the towers, the wall stays flat.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

local SMALL = { "cup", "fish", "drop", "bolt", "moon" }
-- Back walls of the shops, seen through shelves: dim, so that they read as a room and not as a painted rectangle.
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
	for i, b in blocks do
		local q = b.box
		if b.bottom < UNDER then
			local family = FAMILY[math.floor((i - 1) / 2) % #FAMILY + 1]
			local pale = Shared.DADO[math.floor((i - 1) / 2) % #FAMILY + 1]
			box(
				"UnderBlocks",
				b.name,
				q[1],
				-9,
				q[2],
				q[3],
				Shared.DADO_TOP,
				q[4],
				pale,
				{ material = "Concrete" }
			)
			box(
				"UnderBlocks",
				b.name,
				q[1],
				Shared.DADO_TOP,
				q[2],
				q[3],
				UNDER,
				q[4],
				family.rgb,
				{ material = family.material }
			)
		end
	end

	local _, long = Shared.walls()
	local function metal(material: string): Kit.Options
		return { material = material, solid = false, shadow = false }
	end

	local clusters, steams = 0, 0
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
		-- A shop: a dim lit back wall behind shelves and goods, a lamp strip, a counter and bars or a keeper, framed by
		-- jambs and a head that stand out `depth` studs. The building is solid, so the depth is built forward. `look`:
		-- 0 open shop, 1 market stall with an awning, 2 half-closed shutter.
		local function front(at: number, half: number, seed: number, look: number, depth: number)
			local top = if look == 1 then 8 else 9.2
			local back = ROOMS[seed % #ROOMS + 1]
			local d = depth
			glow("room", at - half, at + half, 2.6, top, 0, 0.12, back)
			glow("lamp strip", at - half + 0.7, at + half - 0.7, top - 0.5, top - 0.2, 0.12, 0.3, Shared.PALE)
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
			on("shelf", at - half + 0.4, at + half - 0.4, 5.2, 5.4, 0.12, d * 0.4, Shared.TRIM)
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
						0.12,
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
			elseif d < 1 or seed % 3 == 2 then
				-- Bars.
				local x = at + (hash(seed, 3) - 0.5) * half
				on("bar", x - 0.15, x + 0.15, 2.6, top, d * 0.6, d * 0.8, Shared.TRIM)
			else
				local x = at - 0.6 + hash(seed, 7) * 1.2
				on("keeper", x - 0.75, x + 0.75, 2.9, 4.9, d * 0.45, d * 0.8, { 96, 118, 100 })
			end
			if look == 1 then
				local cloth = Shared.CLOTH[seed % 4 + 1]
				on("awning", at - half - 0.6, at + half + 0.6, 8.9, 9.3, 0, 3.2, cloth, metal("Fabric"))
			end
		end

		-- Between the shops: a door in a recess, meter boxes, a vent, posters and a bundle of cables.
		local function services(at: number, seed: number)
			on("door", at - 4.4, at - 1.6, -0.1, 7.4, 0, 0.2, { 26, 24, 30 }, metal("Metal"))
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
			foot = on("plinth", a0 + 0.11, a1 - 0.11, 0, 1.3, 0, 0.55, Shared.FOOT)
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

		-- Round the courts of A and C the shops stand side by side as a market; elsewhere calm wall between them.
		local market = Layout.court(run.x, run.z) < 90 and not run.tower and not run.flush
		local count = if market then math.floor(run.wide / 15 + 0.3) else math.floor(run.wide / 40 + 0.6)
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
			if half < 3 then
				continue
			end
			clusters += 1
			-- Depth where one walks past: round the middle and in the courts of A and C. Towers stay flat.
			local x, z = math.abs(run.x), math.abs(run.z)
			local near = Layout.radius(run.x, run.z) < 215
				or Layout.court(run.x, run.z) < 90
				or (x > 215 and x < 270 and z < 180)
				or (x < 30 and z < 300)
			local depth = if run.tower then 0.55 elseif near then 2.1 else 1.2
			local kind = clusters % 4
			if market then
				front(at, half, clusters, 1, 2.1)
			elseif run.tower then
				front(at, half, clusters, 0, depth)
			elseif kind == 3 and half >= 5 then
				services(at, clusters)
			else
				front(at, half, clusters, kind % 3, depth)
				if clusters % 8 == 2 then
					on("sign board", at - 3.4, at + 3.4, 12, 18.4, 0, 0.5, { 16, 15, 22 })
					local colour = if clusters % 3 == 0 then Shared.CYAN else Shared.AMBER
					Shared.pixels(Shared.ART[SMALL[clusters % #SMALL + 1]], 0.66, function(along, up, wide)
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
			-- A steaming mouth at the foot of some.
			if not run.tower and clusters % 9 == 4 and steams < 6 then
				steams += 1
				local mouth =
					on("steam mouth", at + half - 1, at + half, 1.3, 1.6, depth, depth + 0.6, Shared.TRIM)
				Shared.steam(k, mouth, 2)
			end
		end
		-- Downpipes between the clusters.
		if not run.flush and not run.tower and not market then
			for c = 1, count - 1 do
				local x = a0 + c * slot
				on("post", x - 0.45, x + 0.45, -0.1, UNDER - 0.13, 0, 0.8, Shared.STEEL, metal("Metal"))
			end
		end
	end
end
