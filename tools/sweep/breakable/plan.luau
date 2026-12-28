--!strict
-- Which faces of which ring pieces break (stage 1: R1 and its twin). The builders that would draw these fronts
-- leave them out, so that no old wall, window or pane stays behind an opening; tools/sweep/breakable draws them.
-- Piece 3 carries the portal pad and stays whole, as does the hall's front (pieces 2 to 4 on the plaza).
local Plan = {}

local FACES: { [string]: { [number]: { string } } } = {
	R1 = { [1] = { "in", "out" }, [2] = { "out" }, [5] = { "in", "out" } },
}

function Plan.faces(id: string, i: number): { string }?
	local lot = FACES[(id:gsub("t$", ""))]
	return lot and lot[i]
end

function Plan.open(id: string, i: number, side: string): boolean
	local faces = Plan.faces(id, i)
	return faces ~= nil and table.find(faces, side) ~= nil
end

-- Whether an end room's floors and desks break too.
function Plan.floors(id: string, i: number): boolean
	return (i == 1 or i == 5) and Plan.faces(id, i) ~= nil
end

return Plan
