--!strict
-- The doorway a rocket makes when it is aimed low on a flat wall. Pure: plain numbers in a structure's local
-- studs.
local VoxelCut = require("./VoxelCut")

export type Rules = {
	width: number,
	height: number,
	aim: number, -- a hit up to this high over the wall's foot makes the doorway
	maxThickness: number, -- thicker than this is not a flat wall
}

local Breach = {}

local function half(n: number): number
	return math.round(n * 2) / 2
end

-- The box to clear out of a wall spanning `wall`, hit at (x, y, z). Nil: no doorway, only the ragged hole. The
-- box keeps inside the wall's ends, so a hit near a post still leaves the full width.
function Breach.door(wall: VoxelCut.Box, x: number, y: number, z: number, rules: Rules): VoxelCut.Box?
	local alongX = wall.sz <= wall.sx
	local thickness = if alongX then wall.sz else wall.sx
	local length = if alongX then wall.sx else wall.sz
	local up = y - wall.y
	if thickness > rules.maxThickness or length < rules.width or wall.sy < rules.height then
		return nil
	end
	if up < -1 or up > rules.aim then
		return nil
	end
	local low = if alongX then wall.x else wall.z
	local hit = if alongX then x else z
	local from = half(math.clamp(hit - rules.width / 2, low, low + length - rules.width))
	-- A little deeper than the wall, for what is fixed to its faces.
	if alongX then
		return {
			x = from,
			y = wall.y,
			z = wall.z - 0.5,
			sx = rules.width,
			sy = rules.height,
			sz = wall.sz + 1,
		}
	end
	return { x = wall.x - 0.5, y = wall.y, z = from, sx = wall.sx + 1, sy = rules.height, sz = rules.width }
end

return Breach
