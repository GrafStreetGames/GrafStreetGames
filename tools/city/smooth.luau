--!strict
-- The smooth wall rule (docs/ART_DIRECTION.md, "Walls stay flush"), and where it is applied so far. It is a trial on
-- one tower face and one street front, each with its twin across the middle, so that the map stays fair. Widen the
-- two lists, or make the two questions always answer true, to apply it to the whole city.
local Smooth = {}

-- Studs above a floor that a player runs, jumps and wall-runs along: nothing solid stands proud of a wall below this.
Smooth.RUN = 18
-- How thick the flush wall is that is built in front of a solid body, so that fronts and windows can lie inside it.
Smooth.DEEP = 2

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
