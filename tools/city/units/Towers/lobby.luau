--!strict
-- Base below and open lobby on the promenade, the same for all towers: routes run through it. The side of the wall
-- run stays one flat wall, the gate side stays closed behind the gate, the plaza side is open between columns, and
-- the street side has three doors and a band of windows for the floor above. The floors inside come from family.luau.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

local LINER = { 176, 172, 166 }
local TONES = { { 140, 148, 164 }, { 126, 134, 152 } }
local JOINT = { 92, 98, 114 }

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
	-- A wall with a pale face inside and calm panels outside. Every panel ends in the same plane, so that the side of
	-- the wall run stays flat: the joints are only darker, nothing stands out.
	local SMOOTH = { material = "SmoothPlastic" }
	local METAL = { material = "Metal" }
	local function panelled(name: string, x: number, out: number, from_: number, to: number)
		local skin = if out > 0 then x + 1.5 else x
		local liner = if out > 0 then x else x + 1.5
		box("Towers", "lobby liner", liner, UP - 0.5, from_, liner + 1.5, LOBBY, to, LINER, SMOOTH)
		local function face(z0_, y0, z1_, y1, rgb, options)
			box("Towers", name, skin, y0, z0_, skin + 1.5, y1, z1_, rgb, options)
		end
		face(from_, UP - 0.5, to, UP + 2, JOINT, SMOOTH)
		face(from_, UP + 15, to, UP + 15.4, JOINT, SMOOTH)
		local count = math.max(1, math.floor((to - from_) / 10 + 0.5))
		local wide = (to - from_) / count
		for i = 0, count - 1 do
			local a = from_ + i * wide
			local b = a + wide - (if i < count - 1 then 0.3 else 0)
			face(a, UP + 2, b, UP + 15, TONES[i % 2 + 1], SMOOTH)
			face(a, UP + 15.4, b, LOBBY, TONES[(i + 1) % 2 + 1], METAL)
			if i < count - 1 then
				face(b, UP + 2, a + wide, UP + 15, JOINT, SMOOTH)
				face(b, UP + 15.4, a + wide, LOBBY, JOINT, SMOOTH)
			end
		end
	end
	panelled("lobby wall", wallX, if t.wall == "+x" then 1 else -1, wz0, wz1)
	local other = if t.wall == "+x" then x0 else x1 - 3
	panelled(
		"gate wall",
		other,
		if t.wall == "+x" then -1 else 1,
		if cz < 0 then z0 else cz - 40,
		if cz < 0 then cz + 40 else z1
	)
	-- The street side: doors at -30, 0 and +30, windows above them.
	local back = if cz < 0 then z0 else z1 - 3
	local from = x0 + 3
	-- Outside and inside of the street wall, and the door frames in the tower's colour just in front of it.
	local out = if cz < 0 then back else back + 1.5
	local within = if cz < 0 then back + 1.5 else back
	local proud = if cz < 0 then back - 0.3 else back + 3
	local glow = Palette.towers[t.name].glow
	local function street(a: number, b: number)
		box(
			"Towers",
			"street wall",
			a,
			UP - 0.5,
			out,
			b,
			LOBBY,
			out + 1.5,
			TONES[1],
			{ material = "SmoothPlastic" }
		)
		box(
			"Towers",
			"street liner",
			a,
			UP - 0.5,
			within,
			b,
			LOBBY,
			within + 1.5,
			LINER,
			{ material = "SmoothPlastic" }
		)
	end
	for _, door in { cx - 27, cx, cx + 27 } do
		street(from, door - 7)
		for _, x in { door - 7.6, door + 7 } do
			box("Towers", "door frame", x, UP, proud, x + 0.6, UP + 11.6, proud + 0.3, glow, Palette.GLOW)
		end
		box(
			"Towers",
			"door frame",
			door - 7,
			UP + 11,
			proud,
			door + 7,
			UP + 11.6,
			proud + 0.3,
			glow,
			Palette.GLOW
		)
		box("Towers", "door head", door - 7, UP + 11, back, door + 7, UP + 16, back + 3, EDGE)
		box("Towers", "window sill", door - 7, UP + 22, back + 0.2, door + 7, LOBBY, back + 2.8, EDGE)
		from = door + 7
	end
	street(from, x1 - 3)
	local z = if cz < 0 then z1 - 3 else z0 + 3
	for x = x0 + 10, x1 - 10, (x1 - x0 - 20) / 3 do
		local cut = t.notch and inside(t.notch, x, z, 3)
		if not cut then
			box("Towers", "lobby column", x - 2, UP - 0.5, z - 2, x + 2, LOBBY, z + 2, EDGE)
			box(
				"Towers",
				"column band",
				x - 2.15,
				UP + 9,
				z - 2.15,
				x + 2.15,
				UP + 9.5,
				z + 2.15,
				Palette.towers[t.name].glow,
				Palette.GLOW
			)
		end
	end
end
