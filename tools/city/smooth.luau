--!strict
-- The smooth wall rule (docs/ART_DIRECTION.md, "Walls stay flush"): the standard for new buildings.
--   Smooth.frame(k, x, z, outX, outZ)  the frame of one straight stretch of wall, at any angle
--   Smooth.put(k, frame)               builds boxes in that frame: along the wall, up, and out of it
--   Smooth.joint(turn, d)              how much longer a box must be so that two turned stretches meet flush
--   parts/Frontage                     a whole flush street front, built in such a frame
-- The lists further down say which walls of the present city use it. That map is being replaced: do not widen them.
local Kit = require("./kit")

local Smooth = {}

export type Put = (
	group: string,
	name: string,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	d0: number,
	d1: number,
	rgb: { number },
	options: Kit.Options?
) -> any

-- Studs above a floor that a player runs, jumps and wall-runs along: nothing solid stands proud of a wall below this.
Smooth.RUN = 18
-- How thick the flush wall is that is built in front of a solid body, so that fronts and windows can lie inside it.
Smooth.DEEP = 2

-- (x, z) is the middle of the wall on its inner face, against the body; (outX, outZ) the way into the street.
-- In the frame u runs to the right of a viewer who faces the wall, y is up and d sticks out into the street.
function Smooth.frame(k: Kit.Kit, x: number, z: number, outX: number, outZ: number): any
	return k.CF.new(x, 0, z) * k.CF.Angles(0, math.atan2(outX, outZ), 0)
end

function Smooth.put(k: Kit.Kit, frame: any): Put
	return function(group, name, u0, u1, y0, y1, d0, d1, rgb, options)
		local cf = frame * k.CF.new((u0 + u1) / 2, (y0 + y1) / 2, (d0 + d1) / 2)
		return k.part(group, name, { u1 - u0, y1 - y0, d1 - d0 }, cf, rgb :: any, options)
	end
end

-- Where two stretches meet at an angle, a box whose outer face lies `d` out must reach this much past the point
-- where the inner faces meet (less than nothing: stop short of it). `turn` is in degrees: positive where the walls
-- turn away from each other (an outer corner), negative where they close towards the street. Then the two outer faces
-- end on the same line, with no lip and no gap, for joints of up to 10 degrees and more.
function Smooth.joint(turn: number, d: number): number
	return d * math.tan(math.rad(turn) / 2)
end

local TOWERS = { ORVANE = "+x", KALLUM = "-x" }

local FRONTS = {
	{ face = "-x", plane = 256, from = -200, to = -62 },
	{ face = "+x", plane = -256, from = 62, to = 200 },
}

-- Sides of upper buildings, by the side's name and where its wall lies.
local FACES = { { "-x", 262 }, { "+x", -262 } }

-- Is this side of an upper building built smooth? `at` is the x or z of its wall.
function Smooth.face(side: string, at: number): boolean
	for _, f in FACES do
		if f[1] == side and f[2] == at then
			return true
		end
	end
	return false
end

-- Is this side of this tower built smooth?
function Smooth.tower(name: string, side: string): boolean
	return (TOWERS :: { [string]: string })[name] == side
end

-- Is this stretch of street wall built smooth?
function Smooth.front(bay: { face: string, plane: number, at: number }): boolean
	for _, f in FRONTS do
		if f.face == bay.face and f.plane == bay.plane and bay.at > f.from and bay.at < f.to then
			return true
		end
	end
	return false
end

-- Is this point against one of those walls?
function Smooth.at(x: number, z: number): boolean
	for _, f in FRONTS do
		local alongZ = string.sub(f.face, 2) == "x"
		local off = (if alongZ then x else z) - f.plane
		local along = if alongZ then z else x
		if math.abs(off) < 4 and along > f.from - 4 and along < f.to + 4 then
			return true
		end
	end
	return false
end

return Smooth
