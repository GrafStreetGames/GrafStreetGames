--!strict
-- What the pieces of the under layer share: its colours, where the old walls are open to the street, lamps, fans,
-- steam and soft shafts of light. Not a piece itself: units.luau does not list it.
local Kit = require("../../kit")
local Layout = require("../../layout")

export type Rgb = { number }

local Shared = {}

-- Dark surfaces, but not black: under the upper city almost no sky light arrives, the lamps have to find them.
Shared.BRICK = { 134, 86, 74 }
Shared.CONCRETE = { 134, 136, 152 }
Shared.SLATE = { 116, 122, 142 }
Shared.RUST = { 133, 83, 61 }
Shared.TRIM = { 43, 41, 52 }
Shared.STEEL = { 90, 94, 108 }
Shared.PIPE = { 166, 104, 79 }
Shared.PIPE2 = { 94, 126, 137 }
-- The street: smooth and wet, with dry rough patches, its joints, its repairs, the wet films and the kerbs. BED is the bottom of a puddle.
Shared.ROAD = { 46, 52, 70 }
Shared.ROAD_MATERIAL = "SmoothPlastic"
-- A real engine reflection, so that lamps and signs stand in the wet street.
Shared.ROAD_SHINE = 0.1
Shared.ROAD_PATCH = { { 36, 40, 54 }, { 56, 58, 70 }, { 96, 92, 92 } }
Shared.JOINT = { 56, 50, 56 }
Shared.WET = { 30, 29, 36 }
Shared.PAVEMENT = { 140, 133, 126 }
Shared.BED = { 16, 17, 21 }
Shared.SOAKED = { 34, 38, 52 }
-- The cladding of the tower bases.
Shared.BASE = { 104, 116, 144 }
-- The lower wall of every building, up to DADO_TOP: pale, so that a dark figure stands out against it.
Shared.DADO_TOP = 8
Shared.DADO = { { 176, 146, 132 }, { 150, 166, 194 }, { 174, 146, 118 }, { 168, 170, 184 } }
Shared.FOOT = { 98, 102, 120 }
-- Backlit frosted glass: dim enough to stay glass, bright enough that a figure in front of it is a clear shape. Greyed,
-- because Neon turns a pure hue into a flat paint.
Shared.BACKLIT = { { 66, 74, 86 }, { 98, 76, 60 }, { 56, 76, 76 } }
Shared.PAINT = { 156, 134, 86 }
Shared.SHUTTER = { 104, 112, 122 }
Shared.PATCH = { { 101, 119, 130 }, { 140, 101, 79 }, { 76, 97, 97 }, { 119, 112, 112 } }
Shared.CLOTH = { { 202, 65, 54 }, { 47, 151, 155 }, { 212, 151, 54 }, { 108, 112, 126 } }
-- Neon looks brighter than its colour.
Shared.AMBER = { 214, 146, 58 }
Shared.ORANGE = { 204, 98, 42 }
Shared.CYAN = { 48, 164, 176 }
Shared.RED = { 188, 46, 34 }
Shared.PALE = { 220, 198, 140 }
-- Real lights.
Shared.WARM = { 255, 176, 104 }
Shared.FIRE = { 255, 112, 56 }
Shared.COLD = { 206, 222, 255 }
Shared.TEAL = { 80, 214, 226 }
Shared.REDLIGHT = { 255, 74, 52 }

Shared.GLOW = { material = "Neon", solid = false, shadow = false }
Shared.DECOR = { solid = false, shadow = false }

-- The same glass with a blind in front of the light.
function Shared.dim(rgb: { number }): { number }
	return { math.floor(rgb[1] * 0.6), math.floor(rgb[2] * 0.6), math.floor(rgb[3] * 0.6) }
end

-- The same number for the same place, from 0 to 1.
function Shared.hash(a: number, b: number): number
	return math.abs(math.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1
end

export type Bay = {
	face: string,
	plane: number, -- the x or z of the wall
	at: number, -- middle along the wall
	wide: number,
	x: number,
	z: number,
	flush: boolean, -- a wall run or a stair passes: nothing may stick out low down
	tower: boolean, -- a tower's base: nothing may stick out further than 0.6
	block: number,
}

-- A box in front of a wall: along the wall from a0 to a1, out from it from d0 to d1.
function Shared.slab(
	k: Kit.Kit,
	where: string,
	name: string,
	bay: { face: string, plane: number },
	a0: number,
	a1: number,
	y0: number,
	y1: number,
	d0: number,
	d1: number,
	rgb: Rgb,
	options: Kit.Options?
): any
	local n = Layout.WAY[bay.face]
	if n[1] ~= 0 then
		return k.box(where, name, bay.plane + n[1] * d0, y0, a0, bay.plane + n[1] * d1, y1, a1, rgb, options)
	end
	return k.box(where, name, a0, y0, bay.plane + n[2] * d0, a1, y1, bay.plane + n[2] * d1, rgb, options)
end

local bays: { Bay }?, runs: { Bay }? = nil, nil

local function open(face: string, plane: number, at: number): boolean
	local n = Layout.WAY[face]
	local x = if n[1] ~= 0 then plane else at
	local z = if n[1] ~= 0 then at else plane
	for _, d in { 1.5, 4.5 } do
		if Layout.hit(Layout.solidLow, x + n[1] * d, z + n[2] * d, 0) then
			return false
		end
	end
	local px, pz = x + n[1] * 2, z + n[2] * 2
	if math.abs(px) > 434 or math.abs(pz) > 472 or (math.abs(px) < 72 and math.abs(pz) > 366) then
		return false
	end
	return not Layout.spotZone(x + n[1], z + n[2], 0, 1, 20)
end

local function passes(face: string, plane: number, a0: number, a1: number): boolean
	local n = Layout.WAY[face]
	for _, w in Layout.runs do
		local from, to = math.min(w.from, w.to), math.max(w.from, w.to)
		if w.face == face and math.abs(w.at - plane) < 1 and a1 > from - 1 and a0 < to + 1 then
			return true
		end
	end
	for at = a0, a1, 2 do
		local x = if n[1] ~= 0 then plane else at
		local z = if n[1] ~= 0 then at else plane
		if Layout.hit(Layout.wells, x + n[1] * 2, z + n[2] * 2, 1) then
			return true
		end
	end
	return false
end

-- Every open stretch of the old walls, cut into bays of about 16 studs. Also returns the whole stretches.
function Shared.walls(): ({ Bay }, { Bay })
	if bays and runs then
		return bays, runs
	end
	local found: { Bay }, long: { Bay } = {}, {}
	local bodies: { { box: Layout.Box, notch: Layout.Box?, tower: boolean } } = {}
	for _, b in Layout.blocks do
		if b.bottom < Layout.UNDER then
			table.insert(bodies, { box = b.box, tower = false })
		end
	end
	for _, t in Layout.towers do
		table.insert(bodies, { box = t.box, notch = t.notch, tower = true })
	end
	for index, b in bodies do
		local q = b.box
		for _, face in { "+x", "-x", "+z", "-z" } do
			local n = Layout.WAY[face]
			local plane = if n[1] > 0 then q[3] elseif n[1] < 0 then q[1] elseif n[2] > 0 then q[4] else q[2]
			local from, to = if n[1] ~= 0 then q[2] else q[1], if n[1] ~= 0 then q[4] else q[3]
			local start: number? = nil
			for at = from, to + 2, 2 do
				local here = at < to and open(face, plane, at + 1)
				-- A tower's cut corner has no wall on the outline of its box.
				if here and b.notch then
					local along = at + 1
					local px = if n[1] ~= 0 then plane - n[1] else along
					local pz = if n[1] ~= 0 then along else plane - n[2]
					here = not Layout.inside(b.notch, px, pz, 0)
				end
				if here then
					start = start or at
					continue
				end
				if not start then
					continue
				end
				local a0, a1 = start, math.min(at, to)
				start = nil
				if a1 - a0 < 6 then
					continue
				end
				local function bay(b0: number, b1: number): Bay
					local mid = (b0 + b1) / 2
					return {
						face = face,
						plane = plane,
						at = mid,
						wide = b1 - b0,
						x = if n[1] ~= 0 then plane else mid,
						z = if n[1] ~= 0 then mid else plane,
						flush = passes(face, plane, b0, b1),
						tower = b.tower,
						block = index,
					}
				end
				table.insert(long, bay(a0, a1))
				local count = math.max(1, math.floor((a1 - a0) / 21 + 0.5))
				for i = 1, count do
					table.insert(found, bay(a0 + (i - 1) * (a1 - a0) / count, a0 + i * (a1 - a0) / count))
				end
			end
		end
	end
	bays, runs = found, long
	return found, long
end

-- Where lamps go: greedily to the place that leaves the least floor and wall dark, so that every view has a lit
-- surface behind the fighting. The floor patches lie where these lamps throw their light, so both pieces ask here.
export type Lamp = { x: number, y: number, z: number, way: { number }? } -- way: out of the wall; nil: hung
local LAMPS = 64
local lamps: { Lamp }? = nil

function Shared.lamps(): { Lamp }
	if lamps then
		return lamps
	end
	local sites: { Lamp } = {}
	local samples: { { number } } = {} -- x, z, weight
	local _, long = Shared.walls()
	for _, run in long do
		local n = Layout.WAY[run.face]
		for at = run.at - run.wide / 2 + 3, run.at + run.wide / 2 - 3, 6 do
			local x = if n[1] ~= 0 then run.plane else at
			local z = if n[1] ~= 0 then at else run.plane
			table.insert(samples, { x + n[1], z + n[2], 0.8 })
			if not run.flush and not run.tower then
				table.insert(sites, { x = x + n[1] * 2.2, y = 16, z = z + n[2] * 2.2, way = n })
			end
		end
	end
	for x = -420, 420, 12 do
		for z = -450, 450, 12 do
			local d, kind = Layout.radius(x, z), Layout.floorKind(x, z)
			if d > Layout.R_STREET + 8 and kind ~= nil and Layout.lowerFree(x, z, 3) then
				table.insert(samples, { x, z, 1 })
				local bridge = d < Layout.R_T1 + 3
					and Layout.near(math.deg(math.atan2(z, x)) % 360, Layout.BRIDGES, 19)
				if kind ~= Layout.GRATE and not bridge then
					table.insert(sites, { x = x, y = 19, z = z })
				end
			end
		end
	end
	-- Places where the judges could not see a figure.
	for _, p in
		{ { 93, 262 }, { 345, 40 }, { 114, 215 }, { 104, 215 }, { 50, 145 }, { 100, 80 }, { 243, 180 } }
	do
		for _, s in { -1, 1 } do
			table.insert(samples, { p[1] * s, p[2] * s, 5 })
			table.insert(samples, { p[1] * s, -p[2] * s, 5 })
		end
	end
	local worth = table.create(#samples, 1)
	local placed: { Lamp } = {}
	local function place(best: Lamp)
		for i, p in samples do
			if (p[1] - best.x) ^ 2 + (p[2] - best.z) ^ 2 < 900 then
				worth[i] *= 0.12
			end
		end
		table.insert(placed, best)
	end
	-- A pool every 30 to 35 studs down the streets the judges walked: the wall lamp nearest to each of these spots.
	for _, p in
		{
			{ -94, -150 },
			{ -94, -183 },
			{ -94, -217 },
			{ -94, -250 },
			{ -54, -166 },
			{ -54, -150 },
			{ -100, -150 },
			{ -68, -150 },
			{ -20, -185 },
			{ -20, -220 },
			{ 250, -60 },
			{ 250, -95 },
			{ 250, -130 },
			{ 250, -165 },
		}
	do
		local best: Lamp?, least = nil, 22 * 22
		for _, site in sites do
			local d = (site.x - p[1]) ^ 2 + (site.z - p[2]) ^ 2
			local taken = false
			for _, other in placed do
				taken = taken or (other.x - site.x) ^ 2 + (other.z - site.z) ^ 2 < 24 * 24
			end
			for _, sign in Layout.signs do
				taken = taken or (sign.at[1] - site.x) ^ 2 + (sign.at[2] - site.z) ^ 2 < 10 * 10
			end
			if site.way and not taken and d < least then
				best, least = site, d
			end
		end
		if best then
			place(best)
		end
	end
	while #placed < LAMPS do
		local best: Lamp?, score = nil, 0
		for _, site in sites do
			local value = 0
			for i, p in samples do
				local dx, dz = p[1] - site.x, p[2] - site.z
				local d2 = dx * dx + dz * dz
				if d2 < 900 then
					value += p[3] * worth[i] * (1 - d2 / 1800)
				end
			end
			if value > score then
				best, score = site, value
			end
		end
		if not best then
			break
		end
		place(best)
	end
	lamps = placed
	return placed
end

-- Voxel masonry on a stretch of brick wall: deep joints and single bricks that stand proud, in two tones.
function Shared.masonry(k: Kit.Kit, bay: Bay, a0: number, a1: number, y0: number, y1: number)
	local options = { solid = false, shadow = false }
	local row = 0
	for y = y0, y1 - 1.2, 2.4 do
		row += 1
		Shared.slab(
			k,
			"UnderBlocks",
			"joint",
			bay,
			a0 + 0.2,
			a1 - 0.2,
			y,
			y + 0.2,
			0,
			0.12,
			Shared.TRIM,
			options
		)
		for at = a0 + 1 + Shared.hash(row, bay.at) * 6, a1 - 3.5, 11 do
			local lift = Shared.hash(at, y)
			if lift > 0.6 then
				local tone = if lift > 0.7 then { 168, 112, 92 } else { 100, 64, 60 }
				Shared.slab(
					k,
					"UnderBlocks",
					"brick",
					bay,
					at,
					at + 2.4,
					y + 0.35,
					y + 1.35,
					0,
					0.3,
					tone,
					options
				)
			end
		end
	end
end

-- A thin sheet of blue air across a street, faded out at both ends so that no edge shows.
function Shared.haze(k: Kit.Kit, part: any, from: any, to: any, high: number, clear: number)
	local r = k.r
	local beam = Shared.shaft(k, part, from, to, high, high, { 122, 138, 166 }, clear)
	beam.Transparency = r.NumberSequence.new({
		r.NumberSequenceKeypoint.new(0, 1),
		r.NumberSequenceKeypoint.new(0.3, clear),
		r.NumberSequenceKeypoint.new(0.7, clear),
		r.NumberSequenceKeypoint.new(1, 1),
	})
	beam.Segments = 8
end

-- A lamp's light as a wide cone that only points down: nothing of it can reach up through the floor above.
function Shared.down(k: Kit.Kit, part: any, rgb: Rgb, range: number, bright: number, angle: number?): any
	local spot = k.effect(part, "SpotLight", {
		Face = k.r.Enum.NormalId.Bottom,
		Angle = angle or 160,
		Range = range,
		Brightness = bright,
		Color = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
		Shadows = false,
	})
	k.count.lights += 1
	return spot
end

-- A picture in voxels: rows of "#" and ".". `put` gets one run of lit cells: its middle along and up, and its width.
function Shared.pixels(rows: { string }, cell: number, put: (along: number, up: number, wide: number) -> ())
	local high, wide = #rows, #rows[1]
	for r, row in rows do
		local from: number? = nil
		for c = 1, wide + 1 do
			if string.sub(row, c, c) == "#" then
				from = from or c
			elseif from then
				put(
					((from + c - 1) / 2 - 0.5 - wide / 2) * cell,
					(high / 2 - r + 0.5) * cell,
					(c - from) * cell
				)
				from = nil
			end
		end
	end
end

-- Our own little pictures for the neon of the old street.
Shared.ART = {
	bowl = { "..#..#...", ".#..#....", "..#..#...", ".........", "#########", ".#######.", "..#####.." },
	cup = { "..#.#....", "...#.#...", ".........", "######...", "#....###.", "#....#.#.", "######.#." },
	fish = { ".........", "...###..#", ".##...###", "#.#....#.", ".##...###", "...###..#", "........." },
	eye = { ".........", "..#####..", ".#..#..#.", "#..###..#", ".#..#..#.", "..#####..", "........." },
	bolt = { "....###..", "...###...", "..###....", ".######..", "...###...", "..##.....", ".##......" },
	key = { ".###.....", "#...#....", "#...#####", "#...#.#.#", ".###..#..", ".........", "........." },
	drop = { "....#....", "...#.#...", "..#...#..", ".#.....#.", ".#..#..#.", "..#...#..", "...###..." },
	moon = { "...###...", ".###.....", "###......", "###...#..", "###......", ".###..##.", "...####.." },
	house = { "....#....", "..##.##..", ".#.....#.", "#########", ".#..#..#.", ".#..#..#.", ".#######." },
	arrow = { "....#....", "....##...", "#######..", "########.", "#######..", "....##...", "....#...." },
}

-- A soft shaft of light or haze from one point to another. The attachments take a CFrame: a Position set here is not
-- written to the file.
function Shared.shaft(
	k: Kit.Kit,
	part: any,
	from: any,
	to: any,
	w0: number,
	w1: number,
	rgb: Rgb,
	clear: number
): any
	local r = k.r
	clear = clear + (1 - clear) * 0.35
	local a = k.effect(part, "Attachment", { CFrame = k.CF.new(part.CFrame:PointToObjectSpace(from)) })
	a.Name = "From"
	local b = k.effect(part, "Attachment", { CFrame = k.CF.new(part.CFrame:PointToObjectSpace(to)) })
	b.Name = "To"
	local colour = k.C.fromRGB(rgb[1], rgb[2], rgb[3])
	return k.effect(part, "Beam", {
		Attachment0 = a,
		Attachment1 = b,
		Width0 = w0,
		Width1 = w1,
		Color = r.ColorSequence.new(colour),
		Transparency = r.NumberSequence.new({
			r.NumberSequenceKeypoint.new(0, clear),
			r.NumberSequenceKeypoint.new(0.6, clear + (1 - clear) * 0.45),
			r.NumberSequenceKeypoint.new(1, 1),
		}),
		FaceCamera = true,
		LightEmission = 0.7,
		LightInfluence = 0,
		Segments = 1,
	})
end

-- Steam rising from a grate or a broken pipe.
function Shared.steam(k: Kit.Kit, part: any, big: number)
	local r = k.r
	k.effect(part, "ParticleEmitter", {
		Color = r.ColorSequence.new(k.C.fromRGB(150, 160, 178)),
		LightEmission = 0.1,
		LightInfluence = 0.9,
		Size = r.NumberSequence.new({
			r.NumberSequenceKeypoint.new(0, big * 0.4),
			r.NumberSequenceKeypoint.new(1, big * 1.9),
		}),
		Transparency = r.NumberSequence.new({
			r.NumberSequenceKeypoint.new(0, 1),
			r.NumberSequenceKeypoint.new(0.2, 0.8),
			r.NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = r.NumberRange.new(2.5, 4),
		Rate = 4,
		Speed = r.NumberRange.new(1.5, 3),
		SpreadAngle = r.Vector2.new(14, 14),
		Rotation = r.NumberRange.new(0, 360),
		RotSpeed = r.NumberRange.new(-20, 20),
		Acceleration = k.V.new(0.3, 0.6, 0.15),
	})
end

-- Water that drops from the ceiling.
function Shared.drip(k: Kit.Kit, part: any)
	local r = k.r
	k.effect(part, "ParticleEmitter", {
		Color = r.ColorSequence.new(k.C.fromRGB(150, 190, 220)),
		LightEmission = 0.2,
		LightInfluence = 0.8,
		Size = r.NumberSequence.new(0.18),
		Transparency = r.NumberSequence.new(0.35),
		Lifetime = r.NumberRange.new(1.05),
		Rate = 2.5,
		Speed = r.NumberRange.new(0.2, 0.4),
		EmissionDirection = r.Enum.NormalId.Bottom,
		Acceleration = k.V.new(0, -44, 0),
	})
end

-- A fan behind a grille. `cf` sits on the wall, its -Z looking away from it.
function Shared.fan(k: Kit.Kit, name: string, cf: any, seconds: number)
	local CF = k.CF
	local function piece(
		where: string,
		x: number,
		y: number,
		z: number,
		size: { number },
		rgb: Rgb,
		turn: any?
	)
		local at = cf * CF.new(x, y, z)
		k.part(where, "fan", size, if turn then at * turn else at, rgb, {
			material = "Metal",
			solid = false,
			shadow = false,
		})
	end
	-- The back plate reaches 0.5 behind `cf`, to meet a wall that lies behind the courses of its pier.
	piece("Pipes", 0, 0, 0.1, { 5, 5, 0.8 }, { 10, 10, 13 })
	for _, s in { -1, 1 } do
		piece("Pipes", s * 2.75, 0, -0.55, { 0.5, 6, 1.1 }, Shared.STEEL)
		piece("Pipes", 0, s * 2.75, -0.53, { 5, 0.5, 1.06 }, Shared.STEEL)
		piece("Pipes", s * 0.9, 0, -0.98, { 0.14, 5, 0.14 }, Shared.TRIM)
	end
	-- The runtime spins around the pivot's Y: turn it to point out of the wall.
	local rotor = k.mover(name, cf * CF.new(0, 0, -0.55) * CF.Angles(math.rad(-90), 0, 0), {
		{ "spin", Seconds = seconds },
	}, { range = 220 })
	for i = 0, 2 do
		piece(
			rotor,
			0,
			0,
			-0.55 - i * 0.02,
			{ 4.6, 0.55, 0.12 },
			{ 92, 96, 106 },
			CF.Angles(0, 0, math.rad(i * 60))
		)
	end
end

return Shared
