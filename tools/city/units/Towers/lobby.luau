--!strict
-- Base below and open lobby on the promenade, the same for all towers: routes run through it. The side of the wall
-- run stays one flat wall, the gate side stays closed behind the gate, the plaza side is open between columns, and
-- the street side has three doors and a band of windows for the floor above. The floors inside come from family.luau.
local Common = require("./common")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Marks = require("./marks")
local Palette = require("../../palette")
local Smooth = require("../../smooth")

local LINER = { 168, 170, 176 }
local TONES = { { 84, 88, 98 }, { 74, 78, 88 }, { 64, 68, 78 } }
local JOINT, STONE, BOARD = { 58, 64, 80 }, { 104, 104, 112 }, { 30, 34, 46 }
local RIB = { 92, 100, 118 }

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
	local own = Palette.towers[t.name]
	-- A wall with a pale face inside and a built surface outside: a stone base course, staggered brushed panels in
	-- close tones, joints and vents set inward, and above the running band a ledge, fins and the tower's mark. Nothing
	-- stands proud of the wall below that band: that side is a wall run.
	local function panelled(x: number, out: number, from_: number, to: number, marked: boolean)
		local face = if out > 0 then x + 3 else x
		local liner = if out > 0 then x else x + 1.5
		box(
			"Towers",
			"lobby liner",
			liner,
			UP - 0.5,
			from_,
			liner + 1.5,
			LOBBY,
			to,
			LINER,
			{ material = "Concrete" }
		)
		-- `d0` to `d1` is the depth into the wall, negative stands out of it; `u` runs along z.
		local function skin(name: string, u0, y0, u1, y1, d0, d1, rgb, material: string)
			box(
				"Towers",
				name,
				face - out * d1,
				y0,
				u0,
				face - out * d0,
				y1,
				u1,
				rgb,
				{ material = material }
			)
		end
		skin("wall core", from_, UP - 0.5, to, LOBBY, 0.3, 1.5, JOINT, "Metal")
		local count = math.max(1, math.floor((to - from_) / 9.6 + 0.5))
		local wide = (to - from_) / count
		-- A row of panels, `shift` of a panel out of step with the joints of the first row.
		local function row(
			name: string,
			y0,
			y1,
			shift: number,
			tone: number,
			material: string,
			stone: boolean?
		)
			local a = from_
			for i = 1, count + (if shift > 0 then 1 else 0) do
				local b = math.min(to, from_ + (i - shift) * wide)
				local rgb = if stone then STONE else TONES[(i + tone) % 3 + 1]
				skin(name, a, y0, if b < to then b - 0.25 else to, y1, 0, 0.3, rgb, material)
				a = b
			end
		end
		row("base course", UP - 0.5, UP + 2.6, 0, 0, "Slate", true)
		row("lobby panel", UP + 2.85, UP + 9.6, 0.5, 0, "Metal")
		row("lobby panel", UP + 9.85, UP + 15.4, 0, 1, "Metal")
		-- Vents in every other bay: the joint colour shows behind two slats set back in the gap.
		for i = 0, count - 1 do
			local a = from_ + i * wide
			local b = a + wide - (if i < count - 1 then 0.25 else 0)
			if i % 2 == 0 then
				skin("lobby panel", a, UP + 15.65, b, UP + 18, 0, 0.3, TONES[3], "Metal")
			else
				skin("vent slat", a + 0.6, UP + 16.6, b - 0.6, UP + 17.1, 0.1, 0.3, LINER, "Metal")
			end
		end
		-- Above the band: a course, the mark in the middle and fins beside it. On the side built smooth the course
		-- and the fins lie level with the wall.
		local smooth = Smooth.tower(t.name, if out > 0 then "+x" else "-x")
		skin("ledge", from_, UP + 18.2, to, UP + 18.9, if smooth then 0 else -0.8, 0.3, EDGE, "Concrete")
		local mark = Marks[t.name]
		local padded = { string.rep(".", #mark[1] + 2) }
		for _, text in mark do
			table.insert(padded, "." .. text .. ".")
		end
		table.insert(padded, padded[1])
		local cell = math.min(0.75, 6 / #padded)
		local width = #padded[1] * cell
		local mid = (from_ + to) / 2
		local left, top = mid - width / 2, UP + 25.8
		local bottom = top - #padded * cell
		for _, want in if marked then { ".", "#" } else {} do
			Common.blocks(padded, function(a, b, first, last)
				skin(
					"inlaid mark",
					left + a * cell,
					top - last * cell,
					left + b * cell,
					top - first * cell,
					0,
					0.3,
					if want == "#" then own.glow else BOARD,
					if want == "#" then "Neon" else "Metal"
				)
			end, want)
		end
		local fins: { number } = {}
		for _, span in { { from_, left - 0.25 }, { left + width + 0.25, to } } do
			local n = math.max(1, math.floor((span[2] - span[1]) / 7.6 + 0.5))
			local step = (span[2] - span[1]) / n
			for i = 0, n - 1 do
				local a = span[1] + i * step
				table.insert(fins, a + 0.6)
				if smooth then
					skin("fin", a + 0.6, UP + 18.9, a + 1.4, UP + 24.6, 0, 0.3, EDGE, "Metal")
				else
					skin("fin", a + 0.6, UP + 18.9, a + 1.4, UP + 24.6, -0.9, 0, EDGE, "Metal")
				end
			end
		end
		-- A panel of the top row. Where fins lie level with the wall it is cut round them.
		local function upper(u0: number, u1: number)
			if not smooth then
				skin("upper panel", u0, UP + 19.15, u1, LOBBY, 0, 0.3, TONES[1], "Metal")
				return
			end
			local u = u0
			for _, fin in fins do
				if fin >= u0 - 0.1 and fin + 0.8 <= u1 + 0.1 then
					skin("upper panel", u, UP + 19.15, fin - 0.2, LOBBY, 0, 0.3, TONES[1], "Metal")
					skin("upper panel", fin, UP + 24.75, fin + 0.8, LOBBY, 0, 0.3, TONES[1], "Metal")
					u = fin + 1
				end
			end
			skin("upper panel", u, UP + 19.15, u1, LOBBY, 0, 0.3, TONES[1], "Metal")
		end
		if marked then
			upper(from_, left - 0.25)
			upper(left + width + 0.25, to)
			skin("upper panel", left, UP + 19.15, left + width, bottom - 0.25, 0, 0.3, TONES[2], "Metal")
		else
			upper(from_, to)
		end
		-- Inside: a skirting and ribs, so that the lobby is not a bare wall.
		local within = if out > 0 then x else x + 3
		local deep = -out
		box("Towers", "lobby skirting", within, UP, from_ + 3, within + deep * 0.3, UP + 2.3, to - 3, RIB, {
			material = "Metal",
			solid = false,
		})
		for z = from_ + 6, to - 4, 16 do
			box("Towers", "lobby rib", within, UP + 2.3, z, within + deep * 0.35, UP + 13.4, z + 0.8, RIB, {
				material = "Metal",
				solid = false,
			})
		end
	end
	panelled(wallX, if t.wall == "+x" then 1 else -1, wz0, wz1, true)
	local other = if t.wall == "+x" then x0 else x1 - 3
	panelled(
		other,
		if t.wall == "+x" then -1 else 1,
		if cz < 0 then z0 else cz - 40,
		if cz < 0 then cz + 40 else z1,
		false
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
		box("Towers", "street wall", a, UP - 0.5, out, b, LOBBY, out + 1.5, TONES[1], { material = "Metal" })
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
			{ material = "Concrete" }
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
			box(
				"Towers",
				"lobby column",
				x - 1.7,
				UP - 0.5,
				z - 1.7,
				x + 1.7,
				LOBBY,
				z + 1.7,
				EDGE,
				{ material = "Marble" }
			)
			for _, at in { { UP, UP + 1.6 }, { UP + 12, UP + 13 } } do
				box(
					"Towers",
					"column base",
					x - 2.3,
					at[1],
					z - 2.3,
					x + 2.3,
					at[2],
					z + 2.3,
					RIB,
					{ material = "Metal" }
				)
			end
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
