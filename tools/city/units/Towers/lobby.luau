--!strict
-- Base below and open lobby on the promenade, the same for all towers: routes run through it. The side of the wall
-- run stays one flat wall, the gate side stays closed behind the gate, the plaza side is open between columns, and
-- the street side has three doors and a band of windows for the floor above. The floors inside come from family.luau.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local WALL = { 70, 78, 94 }

return function(k: Kit.Kit, t: Layout.Tower)
	local UP, UNDER, inside = Layout.UP, Layout.UNDER, Layout.inside
	local EDGE = Palette.EDGE
	local box = k.box
	local LOBBY = 54
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local rects = { t.box }
	if t.notch then
		-- The corner that would stand on the promenade is cut off.
		local n = t.notch
		if n[1] == x0 then
			rects = { { n[3], z0, x1, z1 }, { x0, z0, n[3], n[2] } }
		else
			rects = { { x0, z0, n[1], z1 }, { n[1], n[4], x1, z1 } }
		end
	end
	for _, q in rects do
		box("UnderBlocks", t.name, q[1], -9, q[2], q[3], UNDER, q[4], { 50, 50, 58 })
	end
	local wallX = if t.wall == "+x" then x1 - 3 else x0
	local wz0, wz1 = z0, z1
	if t.notch then
		if t.notch[2] == z0 then
			wz0 = t.notch[4]
		else
			wz1 = t.notch[2]
		end
	end
	box("Towers", "lobby wall", wallX, UP - 0.5, wz0, wallX + 3, LOBBY, wz1, WALL)
	local other = if t.wall == "+x" then x0 else x1 - 3
	box(
		"Towers",
		"gate wall",
		other,
		UP - 0.5,
		if cz < 0 then z0 else cz - 40,
		other + 3,
		LOBBY,
		if cz < 0 then cz + 40 else z1,
		WALL
	)
	-- The street side: doors at -30, 0 and +30, windows above them.
	local back = if cz < 0 then z0 else z1 - 3
	local from = x0 + 3
	for _, door in { cx - 27, cx, cx + 27 } do
		box("Towers", "street wall", from, UP - 0.5, back, door - 7, LOBBY, back + 3, WALL)
		box("Towers", "door head", door - 7, UP + 11, back, door + 7, UP + 16, back + 3, EDGE)
		box("Towers", "window sill", door - 7, UP + 22, back + 0.2, door + 7, LOBBY, back + 2.8, EDGE)
		from = door + 7
	end
	box("Towers", "street wall", from, UP - 0.5, back, x1 - 3, LOBBY, back + 3, WALL)
	local z = if cz < 0 then z1 - 3 else z0 + 3
	for x = x0 + 10, x1 - 10, (x1 - x0 - 20) / 3 do
		local cut = t.notch and inside(t.notch, x, z, 3)
		if not cut then
			box("Towers", "lobby column", x - 2, UP - 0.5, z - 2, x + 2, LOBBY, z + 2, EDGE)
		end
	end
end
