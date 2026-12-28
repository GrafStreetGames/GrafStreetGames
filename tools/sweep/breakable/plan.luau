--!strict
-- Which faces of which ring pieces break (stage 1: R1 and its twin). The builders that would draw these fronts
-- leave them out, so that no old wall, window or pane stays behind an opening; tools/sweep/breakable draws them.
-- Piece 3 carries the portal pad and stays whole, as does the hall's front (pieces 2 to 4 on the plaza).
local Plan = {}

-- Whether the ring's walls that face the plaza break, on any floor. The owner has not decided: with them gone, the
-- upper floors see over 360 across the plaza (lune run sweep-check says how many spots). Off, those walls are baked
-- as static parts that look the same, and only their glass breaks. Re-bake after changing it (lune run sweep).
Plan.plazaBreaks = false

local FACES: { [string]: { [number]: { string } } } = {
	R1 = { [1] = { "in", "out" }, [2] = { "out" }, [5] = { "in", "out" } },
}

-- End pieces whose ring street face the street kit builds and adopt.luau then makes breakable, as it looks. R1's
-- are drawn by init.luau (above). The middle pieces stay whole: the hall, the pad, the view through the back door.
function Plan.adopted(id: string, i: number): boolean
	local lot = (id:gsub("t$", ""))
	return (lot == "R2" or lot == "R3") and (i == 1 or i == 5)
end

-- The walls between the end rooms and the hall.
function Plan.partition(id: string): boolean
	return id:match("^R[123]t?$") ~= nil
end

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
