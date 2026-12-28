--!strict
-- A thin tube round a doorway: two jambs and a head on the plane of a face, so that an entrance reads from across a
-- street and nothing stands out to catch on. Takes the face's own box function, so it works on any face.
local NeonFrame = {}

local THIN = 0.15

-- `box(name, a0, a1, y0, y1, d0, d1)` builds one part along the face (a), upwards (y) and out of it (d).
function NeonFrame.door(
	box: (string, number, number, number, number, number, number) -> (),
	a0: number,
	a1: number,
	y0: number,
	y1: number
)
	-- The head sits a hair further out than the jambs, so that they share no face at the corners.
	box("tube", a0, a0 + THIN, y0 + 0.02, y1, 0.037, 0.037 + THIN)
	box("tube", a1 - THIN, a1, y0 + 0.02, y1, 0.037, 0.037 + THIN)
	box("tube", a0, a1, y1, y1 + THIN, 0.053, 0.053 + THIN)
end

return NeonFrame
