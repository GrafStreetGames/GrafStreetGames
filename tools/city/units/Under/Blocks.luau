--!strict
-- The feet of the buildings and towers: the walls of the old street. About every 40 studs a wall has one lit cluster
-- (a frosted shop front, a stall, a shutter under a small sign, or pipes with a vent); between them it stays calm.
-- Where a wall run or a stair passes, and on the towers, the wall stays flat.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

local SMALL = { "cup", "fish", "drop", "bolt", "moon" }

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
			on("sill", at - 2.3, at + 2.3, 13.1, 13.6, 0, 0.6, Shared.TRIM)
		end
		-- A front with real depth, 1.8 studs: a lit room with shelves and goods, a lamp, a counter, sometimes the
		-- keeper, a blind half down and a poster.
		local function front(at: number, half: number, glass: Shared.Rgb, seed: number, stall: boolean)
			local top = if stall then 8 else 9.2
			glow("room", at - half, at + half, 2.6, top, 0, 0.15, glass)
			for _, s in { -1, 1 } do
				on("jamb", at + s * half - 0.35, at + s * half + 0.35, -0.1, top, 0, 1.8, Shared.TRIM)
			end
			on("head", at - half - 0.5, at + half + 0.5, top, top + 0.9, 0, 2, Shared.FOOT)
			on(
				"counter",
				at - half + 0.35,
				at + half - 0.35,
				-0.1,
				2.6,
				0,
				1.7,
				if stall then Shared.RUST else Shared.FOOT,
				metal(if stall then "CorrodedMetal" else "Metal")
			)
			on("shelf", at - half + 0.35, at + half - 0.35, 5.9, 6.12, 0.15, 0.7, Shared.TRIM)
			for g = 0, 2 do
				local x = at - half + 1 + (half - 1.4) * g + hash(seed + g, 0) * 1.2
				local high = 0.7 + hash(g, seed) * 0.9
				on("goods", x, x + 0.9, 6.12, 6.12 + high, 0.15, 0.65, Shared.CLOTH[(g + seed) % 4 + 1])
			end
			glow("hanging lamp", at + half - 2.35, at + half - 1.5, 7.4, top, 0.75, 1.6, Shared.PALE)
			if seed % 3 ~= 2 then
				-- The keeper, behind the counter.
				local x = at - 0.4 + hash(seed, 7)
				on("keeper", x - 0.75, x + 0.75, 2.6, 4.7, 0.75, 1.45, { 96, 118, 100 })
				on("keeper head", x - 0.45, x + 0.45, 4.7, 5.6, 0.8, 1.35, { 172, 128, 100 })
			end
			on(
				"half blind",
				at - half + 0.35,
				at - 0.6,
				top - 2.1,
				top,
				1.35,
				1.5,
				Shared.CLOTH[(seed + 1) % 4 + 1]
			)
			local cloth = Shared.CLOTH[seed % 4 + 1]
			if stall then
				on("awning", at - half - 0.4, at + half + 0.4, 8.9, 9.35, 0, 2.6, cloth, metal("Fabric"))
				on("flap", at - half - 0.3, at + half + 0.3, 8.2, 8.9, 2.4, 2.6, cloth, metal("Fabric"))
			end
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
			if half < 3 then
				continue
			end
			clusters += 1
			local glass = Shared.BACKLIT[(clusters % 3) + 1]
			local kind = if run.tower then clusters % 2 * 2 else clusters % 4
			-- Depth where one walks past: round the middle and in the courts of A and C.
			local x, z = math.abs(run.x), math.abs(run.z)
			local near = Layout.radius(run.x, run.z) < 215
				or Layout.court(run.x, run.z) < 75
				or (x > 215 and x < 270 and z < 180)
				or (x < 30 and z < 300)
			if (run.tower and kind == 0) or (kind < 2 and not near) then
				-- A frosted shop front, lit from behind, flat enough for a tower or for a back street.
				glow("shop front", at - half, at + half, 1.6, 7.2, 0, 0.15, glass)
				glow("blind", at - half, at + half, 7.2, 9.4, 0, 0.15, Shared.dim(glass))
				on("head", at - half - 0.5, at + half + 0.5, 9.4, 10.2, 0, 0.55, Shared.TRIM)
				on("base", at - half - 0.5, at + half + 0.5, 1.1, 1.6, 0.1, 0.75, Shared.TRIM)
				on("mullion", at - 0.2, at + 0.2, 1.6, 9.4, 0.15, 0.45, Shared.TRIM)
				on("transom", at - half, at + half, 7.2, 7.6, 0.15, 0.35, Shared.TRIM)
			elseif kind < 2 and near then
				front(at, half, if kind == 0 then glass else Shared.BACKLIT[2], clusters, kind == 1)
			elseif kind == 2 then
				-- A shutter pulled half down over a lit doorway, under a small neon picture on brackets.
				local rgb = SHUTTERS[clusters % #SHUTTERS + 1]
				glow("shop front", at - half, at + half, 1.3, 6.2, 0, 0.15, glass)
				on("shutter", at - half, at + half, 6.2, 9.6, 0, 0.4, rgb, metal("Metal"))
				for r = 0, 1 do
					on("rib", at - half, at + half, 7 + r * 1.3, 7.35 + r * 1.3, 0.4, 0.55, Shared.TRIM)
				end
				for _, x in { at - 0.9 } do
					on("mullion", x - 0.25, x + 0.25, 1.3, 6.2, 0.15, 0.55, Shared.TRIM)
				end
				on(
					"shutter box",
					at - half - 0.3,
					at + half + 0.3,
					9.6,
					10.4,
					0,
					0.9,
					Shared.STEEL,
					metal("Metal")
				)
				if clusters % 8 == 2 or run.tower then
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
