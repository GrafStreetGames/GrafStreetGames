--!strict
-- The point halls' outer walls: stretches beside the doors break, so that attackers have more ways in. The doors,
-- the walls over them with the point's letters, the run walls, the lift's side and everything from the floor in
-- (gallery, columns, roof) stay. One structure per flat face.
local r = require("@lune/roblox")

local Adopt = require("./adopt")
local Facade = require("../points/Facade")
local Frame = require("../frame")

local CF = r.CFrame

local Halls = {}

-- Stretches of the ground floor, picked one at a time with the sight line check: every one not listed gave a view of
-- 380 to 520 along the outer streets once broken. C and A, per face of Facade.faces (1 the front, 2 the clean run
-- wall, 3 and 4 the sides), x along the face; doors stand at -30 and 30 on the front and at 0 on the sides, 14 wide.
local STRAIGHT: { [number]: { { number } } } = {
	[1] = { { -57, -39 }, { -21, -7 }, { -7, 7 }, { 7, 21 } },
	[3] = { { -45, -29 }, { -29, -9 }, { 9, 29 } },
	[4] = { { -29, -9 }, { 9, 29 } },
}
-- D and E, per piece and side: the pieces without a door. Piece 2's far side has the lift behind it.
local ARC: { [string]: { [number]: { { number } } } } = {
	["in"] = { [3] = { { -10, 10 } }, [5] = { { -10, 10 } } },
	out = { [4] = { { -14, 0 }, { 0, 14 } } },
}

local function stretches(list: { { number } }): { Adopt.Stretch }
	local cells = {}
	for _, at in list do
		table.insert(cells, { x0 = at[1], x1 = at[2], storey = 1 })
	end
	return cells
end

function Halls.join(k: any, model: any, lot: any)
	if lot.kind == "arc" then
		for _, side in { "in", "out" } do
			for i = 1, lot.n do
				local list = ARC[side][i]
				if list then
					local face = Frame.piece(lot, i, side, 0)
					local id = `{lot.id}/{i}{side}`
					Adopt.face(k, model, id, face, `{lot.id}/{i}`, stretches(list))
				end
			end
		end
	else
		local mid = Frame.at(lot.c, lot.a) * CF.new(0, 0, lot.r0 + lot.l / 2)
		local faces = Facade.faces(mid, lot.w, lot.l)
		for n = 1, 4 do
			if STRAIGHT[n] then
				Adopt.face(k, model, `{lot.id}/w{n}`, faces[n][1], `{lot.id}/1`, stretches(STRAIGHT[n]))
			end
		end
	end
end

return Halls
