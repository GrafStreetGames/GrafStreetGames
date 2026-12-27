--!strict
-- What the pieces of the under layer share: its colours, where the old walls are open to the street, lamps, fans,
-- steam and soft shafts of light. Not a piece itself: units.luau does not list it.
local Kit = require("../../kit")
local Layout = require("../../layout")

export type Rgb = { number }

local Shared = {}

-- Dark surfaces, but not black: under the upper city almost no sky light arrives, the lamps have to find them.
Shared.BRICK = { 112, 68, 61 }
Shared.CONCRETE = { 112, 112, 128 }
Shared.SLATE = { 90, 104, 134 }
Shared.RUST = { 133, 83, 61 }
Shared.TRIM = { 43, 41, 52 }
Shared.STEEL = { 90, 94, 108 }
Shared.PIPE = { 166, 104, 79 }
Shared.PIPE2 = { 94, 126, 137 }
Shared.ROAD = { 112, 112, 126 }
Shared.WET = { 28, 32, 46 }
Shared.PAINT = { 128, 104, 58 }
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
	return not Layout.gateZone(x + n[1], z + n[2], 0)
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
	for index, b in Layout.blocks do
		if b.bottom >= Layout.UNDER then
			continue
		end
		local q = b.box
		for _, face in { "+x", "-x", "+z", "-z" } do
			local n = Layout.WAY[face]
			local plane = if n[1] > 0 then q[3] elseif n[1] < 0 then q[1] elseif n[2] > 0 then q[4] else q[2]
			local from, to = if n[1] ~= 0 then q[2] else q[1], if n[1] ~= 0 then q[4] else q[3]
			local start: number? = nil
			for at = from, to + 2, 2 do
				local here = at < to and open(face, plane, at + 1)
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
	piece("Pipes", 0, 0, -0.15, { 5, 5, 0.3 }, { 10, 10, 13 })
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
