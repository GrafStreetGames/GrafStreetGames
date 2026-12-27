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
		{ rgb = Shared.BRICK, material = "Brick" },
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
			box(
				"UnderBlocks",
				b.name,
				q[1],
				-9,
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
		-- A small recessed window: a dim pane, a deep frame and a cross.
		local function window(at: number, warm: boolean)
			glow(
				"window",
				at - 1.6,
				at + 1.6,
				14,
				17.4,
				0,
				0.15,
				if warm then { 160, 108, 56 } else { 62, 128, 140 }
			)
			on("sill", at - 2.2, at + 2.2, 13.3, 14, 0, 0.55, Shared.TRIM)
			on("mullion", at - 0.15, at + 0.15, 14, 17.4, 0.15, 0.35, Shared.TRIM)
		end

		local foot: any = nil
		if run.tower then
			-- Pale cladding over the dark base, in three bands that leave the wall-run stripes their own place.
			for _, band in { { -0.1, 3.9 }, { 4.5, 10.9 }, { 11.5, UNDER - 0.2 } } do
				foot = on("cladding", a0, a1, band[1], band[2], 0, 0.1, Shared.BASE)
			end
			if not run.flush then
				for at = a0 + 12, a1 - 6, 24 do
					on("joint", at, at + 0.5, -0.1, UNDER - 0.3, 0.1, 0.45, Shared.TRIM, metal("Metal"))
				end
			end
		elseif run.flush then
			foot = on("coping", a0 + 0.07, a1 - 0.07, 22.2, 23.04, 0, 0.86, Shared.TRIM)
		else
			foot = on("plinth", a0 + 0.11, a1 - 0.11, 0, 1.3, 0, 0.55, Shared.TRIM)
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

		local count = math.floor(run.wide / 40 + 0.55)
		if count < 1 then
			if run.wide >= 9 and hash(run.x, run.z) > 0.65 then
				window(run.at, index % 3 ~= 0)
			end
			continue
		end
		local slot = run.wide / count
		for c = 1, count do
			local at = a0 + (c - 0.5) * slot
			local half = math.min(slot / 2 - 1.2, 6.5)
			local h = hash(at + run.plane, index)
			if slot >= 30 then
				window(at + (if h > 0.5 then 1 else -1) * (slot / 2 - 3.5), h > 0.3)
			end
			if run.flush then
				-- Only above the height where players run along.
				window(at, h > 0.4)
				continue
			end
			if half < 3 then
				continue
			end
			clusters += 1
			local glass = Shared.BACKLIT[(clusters % 3) + 1]
			local kind = if run.tower then clusters % 2 * 2 else clusters % 4
			if kind == 0 then
				-- A frosted shop front, lit from behind, with shelves in shadow.
				glow("shop front", at - half, at + half, 1.6, 9.4, 0, 0.15, glass)
				on("head", at - half - 0.5, at + half + 0.5, 9.4, 10.2, 0, 0.55, Shared.TRIM)
				on("base", at - half - 0.5, at + half + 0.5, 1.1, 1.6, 0.1, 0.55, Shared.TRIM)
				for m = -2, 2 do
					local x = at + m * (half - 0.2) / 2
					on("mullion", x - 0.2, x + 0.2, 1.6, 9.4, 0.15, 0.45, Shared.TRIM)
				end
				on("transom", at - half, at + half, 7.2, 7.6, 0.15, 0.35, Shared.TRIM)
			elseif kind == 1 then
				-- A stall built into the wall: lit back, counter, awning, goods.
				glow("stall room", at - half + 0.6, at + half - 0.6, 3.4, 7.2, 0, 0.15, Shared.BACKLIT[2])
				on("shelf", at - half + 0.6, at + half - 0.6, 5.2, 5.5, 0.15, 0.7, Shared.TRIM)
				for _, s in { -1, 1 } do
					local x = at + s * (half - 0.3)
					on("stall post", x - 0.3, x + 0.3, 1.3, 7.4, 0, 1.2, Shared.STEEL, metal("Metal"))
				end
				on(
					"counter",
					at - half + 0.1,
					at + half - 0.1,
					-0.1,
					3.3,
					0,
					1.4,
					Shared.RUST,
					metal("CorrodedMetal")
				)
				local cloth = Shared.CLOTH[clusters % 4 + 1]
				on("awning", at - half - 0.4, at + half + 0.4, 7.6, 8.1, 0, 2.4, cloth, metal("Fabric"))
				on("flap", at - half - 0.3, at + half + 0.3, 6.9, 7.6, 2.2, 2.4, cloth, metal("Fabric"))
				for g = -1, 1 do
					local x = at + g * (half - 1.4)
					local high = 3.8 + hash(index, g + c) * 1.1
					on("goods", x - 0.5, x + 0.5, 3.3, high, 0.6, 1.2, Shared.CLOTH[(g + c) % 3 + 1])
				end
			elseif kind == 2 then
				-- A ribbed shutter under a small neon picture on brackets.
				local rgb = SHUTTERS[clusters % #SHUTTERS + 1]
				on("shutter", at - half, at + half, 1.3, 8.6, 0, 0.2, rgb, metal("Metal"))
				for r = 0, 2 do
					on("rib", at - half, at + half, 2.4 + r * 2.2, 2.9 + r * 2.2, 0.2, 0.4, Shared.TRIM)
				end
				on(
					"shutter box",
					at - half - 0.3,
					at + half + 0.3,
					8.6,
					9.5,
					0,
					0.6,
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
				on(
					"wheel",
					at - half + 1.3,
					at - half + 1.7,
					3.9,
					5.7,
					1.35,
					1.65,
					Shared.RED,
					metal("Metal"),
					"Pipes"
				)
				on("cabinet", at + 0.4, at + 3.4, 2.4, 7.4, 0, 1.1, Shared.PATCH[1], metal("Metal"))
				glow("meter", at + 1, at + 2, 6, 6.6, 1.1, 1.25, Shared.CYAN)
				for r = 0, 1 do
					on("louvre", at + 0.4, at + half, 8.2 + r * 0.9, 8.6 + r * 0.7, 0, 0.6, Shared.TRIM)
				end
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
