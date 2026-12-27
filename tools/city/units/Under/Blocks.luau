--!strict
-- The feet of the buildings: the walls of the old street. Each bay is one of a few things a street has, between posts,
-- over a plinth, under a ledge, with small lit windows above. Where a wall run or a stair passes, the wall stays flush.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local UNDER, blocks = Layout.UNDER, Layout.blocks
	local box, radius = k.box, Layout.radius
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash

	local FAMILY = {
		{ rgb = Shared.BRICK, material = "Brick" },
		{ rgb = Shared.SLATE, material = "Concrete" },
		{ rgb = Shared.RUST, material = "CorrodedMetal" },
		{ rgb = Shared.CONCRETE, material = "Concrete" },
	}
	-- Shutters are not all one grey.
	local SHUTTERS = { Shared.SHUTTER, { 58, 110, 112 }, { 134, 82, 52 }, { 150, 122, 66 }, Shared.SHUTTER }
	local function family(i: number)
		return FAMILY[math.floor((i - 1) / 2) % #FAMILY + 1]
	end
	for i, b in blocks do
		local q = b.box
		if b.bottom < UNDER then
			box(
				"UnderBlocks",
				b.name,
				q[1],
				-9,
				q[2],
				q[3],
				UNDER,
				q[4],
				family(i).rgb,
				{ material = family(i).material }
			)
		end
	end

	local bays, long = Shared.walls()
	local slab = Shared.slab
	local function metal(material: string): Kit.Options
		return { material = material, solid = false, shadow = false }
	end

	-- One ledge and one plinth for each open stretch.
	for _, run in long do
		local a0, a1 = run.at - run.wide / 2, run.at + run.wide / 2
		if run.flush then
			slab(
				k,
				"UnderBlocks",
				"coping",
				run,
				a0 + 0.07,
				a1 - 0.07,
				22.2,
				23.04,
				0,
				0.86,
				Shared.TRIM,
				DECOR
			)
		else
			slab(k, "UnderBlocks", "plinth", run, a0 + 0.11, a1 - 0.11, 0, 1.3, 0, 0.55, Shared.TRIM, DECOR)
			slab(
				k,
				"UnderBlocks",
				"ledge",
				run,
				a0 + 0.1,
				a1 - 0.1,
				10.8,
				11.6,
				0,
				1.35,
				Shared.CONCRETE,
				DECOR
			)
		end
	end

	for index, bay in bays do
		local half = bay.wide / 2
		local a0, a1, at = bay.at - half, bay.at + half, bay.at
		local d = radius(bay.x, bay.z)
		local near = d < 250
		local gone = d > 370
		local h = hash(bay.x, bay.z)
		local function on(name, from, to, y0, y1, d0, d1, rgb, options: Kit.Options?, where: string?)
			return slab(k, where or "UnderBlocks", name, bay, from, to, y0, y1, d0, d1, rgb, options or DECOR)
		end
		local function glow(name, from, to, y0, y1, d0, d1, rgb)
			return on(name, from, to, y0, y1, d0, d1, rgb, GLOW, "Glow")
		end

		-- High windows in runs: whole bays stay dark.
		if hash(bay.z, bay.x) > 0.55 then
			local count = if near then 2 + index % 2 else 2
			local colour = if bay.block % 5 == 0
				then Shared.CYAN
				elseif bay.block % 3 == 0 then Shared.ORANGE
				else Shared.AMBER
			local from = at - count * 1.5 + (h - 0.5) * 3
			for w = 0, count - 1 do
				glow("window", from + w * 3, from + w * 3 + 1.8, 13.6, 17, 0, 0.2, colour)
			end
			if near then
				on("sill", from - 0.5, from + count * 3 - 0.7, 12.9, 13.6, 0, 0.6, Shared.TRIM)
			end
		end
		if bay.flush then
			-- Only paint at the height where players run along.
			continue
		end
		if gone then
			continue
		end
		on("post", a0 + 0.03, a0 + 0.93, -0.1, UNDER - 0.13, 0, 0.8, Shared.STEEL, metal("Metal"))

		local kind = math.floor(h * 6)
		local room = math.min(half - 1.2, 6)
		if room < 2.5 then
			on("riser", at - 0.4, at + 0.4, 0, 22.2, 0, 0.7, Shared.PIPE, metal("Metal"), "Pipes")
			continue
		end
		if not near then
			-- Far from the fighting: one large thing in each bay.
			if kind < 3 then
				on(
					"shutter",
					at - room + 0.5,
					at + room - 0.5,
					1.3,
					8.2,
					0,
					0.25,
					Shared.SHUTTER,
					metal("Metal")
				)
				on("shutter box", at - room, at + room, 8.2, 9, 0, 0.9, Shared.STEEL, metal("Metal"))
			elseif kind < 5 then
				on(
					"plate",
					at - room,
					at + room - 2,
					1.6,
					8 + h * 2,
					0,
					0.25,
					Shared.PATCH[index % 4 + 1],
					metal("CorrodedMetal")
				)
			end
			continue
		end
		if kind == 0 then
			-- Shutter in a steel frame.
			on(
				"shutter",
				at - room + 0.5,
				at + room - 0.5,
				1.3,
				8.2,
				0,
				0.25,
				SHUTTERS[math.floor(hash(bay.z, at) * 5) + 1],
				metal("Metal")
			)
			on("jamb", at - room, at - room + 0.5, 1.3, 8.2, 0, 0.6, Shared.TRIM)
			on("jamb", at + room - 0.5, at + room, 1.3, 8.2, 0, 0.6, Shared.TRIM)
			on("shutter box", at - room, at + room, 8.2, 9, 0, 0.9, Shared.STEEL, metal("Metal"))
			on("slat", at - room + 0.5, at + room - 0.5, 3.4, 3.8, 0.25, 0.4, Shared.TRIM)
			on("slat", at - room + 0.5, at + room - 0.5, 5.8, 6.2, 0.25, 0.4, Shared.TRIM)
		elseif kind == 1 then
			-- A stall built into the wall: lit back, counter, awning, goods.
			glow(
				"stall room",
				at - room + 0.6,
				at + room - 0.6,
				3.4,
				7,
				0,
				0.2,
				if h > 0.25 then Shared.ORANGE else Shared.CYAN
			)
			on("shelf", at - room + 0.6, at + room - 0.6, 5, 5.3, 0.2, 0.7, Shared.TRIM)
			on("stall post", at - room, at - room + 0.6, 1.3, 7.4, 0, 1.2, Shared.STEEL, metal("Metal"))
			on("stall post", at + room - 0.6, at + room, 1.3, 7.4, 0, 1.2, Shared.STEEL, metal("Metal"))
			on(
				"counter",
				at - room + 0.1,
				at + room - 0.1,
				-0.1,
				3.3,
				0,
				1.4,
				Shared.RUST,
				metal("CorrodedMetal")
			)
			local cloth = Shared.CLOTH[bay.block % 4 + 1]
			on("awning", at - room - 0.4, at + room + 0.4, 7.6, 8.1, 0, 2.4, cloth, metal("Fabric"))
			on("flap", at - room - 0.3, at + room + 0.3, 6.9, 7.6, 2.2, 2.4, cloth, metal("Fabric"))
			for g = -1, 1, 2 do
				on(
					"goods",
					at + g * 2.2 - 0.9,
					at + g * 2.2 + 0.9,
					3.3,
					3.9 + hash(index, g) * 0.9,
					0.5,
					1.2,
					Shared.PATCH[(index + g) % 4 + 1]
				)
			end
		elseif kind == 2 then
			-- Old plates bolted over one another, with a louvred vent.
			on(
				"plate",
				at - room,
				at - room + 4,
				1.6,
				8 + h * 2,
				0,
				0.25,
				Shared.PATCH[index % 4 + 1],
				metal("CorrodedMetal")
			)
			on(
				"plate",
				at - room + 3,
				at + room - 1,
				3,
				10,
				0,
				0.45,
				Shared.PATCH[(index + 1) % 4 + 1],
				metal("DiamondPlate")
			)
			on(
				"plate",
				at + room - 3,
				at + room,
				1.3,
				6,
				0,
				0.65,
				Shared.PATCH[(index + 2) % 4 + 1],
				metal("Metal")
			)
			for r = 0, 2 do
				on("louvre", at - 1.6, at + 1.6, 4.2 + r * 1.1, 4.7 + r * 1.1, 0.45, 0.8, Shared.TRIM)
			end
		elseif kind == 3 then
			-- Brick piers with a small barred window between them.
			on("brick pier", at - room, at - room + 1.8, 1.3, 10.8, 0, 0.9, Shared.BRICK, metal("Brick"))
			on("brick pier", at + room - 1.8, at + room, 1.3, 10.8, 0, 0.9, Shared.BRICK, metal("Brick"))
			glow("low window", at - 1.8, at + 1.8, 4.2, 7.2, 0, 0.2, Shared.AMBER)
			for s = -1, 1 do
				on("bar", at + s * 0.9 - 0.12, at + s * 0.9 + 0.12, 4.2, 7.2, 0.2, 0.4, Shared.TRIM)
			end
			on("lintel", at - 2.4, at + 2.4, 7.2, 8, 0, 0.6, Shared.CONCRETE)
			on("sill", at - 2.4, at + 2.4, 3.5, 4.2, 0, 0.75, Shared.CONCRETE)
		elseif kind == 4 then
			-- A door with a lit transom and a meter cabinet beside it.
			on("door", at - 2, at + 1.6, -0.1, 7.4, 0, 0.6, { 18, 17, 22 }, metal("Metal"))
			on("door frame", at - 2.7, at - 2, 1.3, 8.2, 0, 0.9, Shared.STEEL, metal("Metal"))
			on("door frame", at + 1.6, at + 2.3, 1.3, 8.2, 0, 0.9, Shared.STEEL, metal("Metal"))
			glow("transom", at - 2, at + 1.6, 7.8, 9, 0, 0.3, if h > 0.75 then Shared.RED else Shared.AMBER)
			on(
				"cabinet",
				at + 3,
				math.min(at + 4.8, a1 - 0.2),
				3,
				6.4,
				0,
				1.1,
				Shared.PATCH[1],
				metal("Metal")
			)
			glow("meter", at + 3.3, at + 3.8, 5.4, 5.8, 1.1, 1.3, Shared.CYAN)
		else
			-- A calm bay: one big recess panel and a downpipe.
			on("panel", at - room, at + room - 1.4, 2, 9.8, 0, 0.2, family(bay.block).rgb, metal("Brick"))
			on("riser", at + room - 0.8, at + room, 0, 22.2, 0, 0.9, Shared.PIPE2, metal("Metal"), "Pipes")
		end
	end
end
