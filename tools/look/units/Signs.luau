--!strict
-- Neon signs, screens, light strips on buildings, and the coloured light and haze each sign throws on its wall.
-- Few and strong: each function below is one composition for one of the fixed cameras.
local Art = require("./SignArt")
local Glyphs = require("./Glyphs")
local Kit = require("../kit")
local Palette = require("../palette")
local Parts = require("./SignParts")
local Plan = require("../plan")
local Types = require("../types")
local Vehicles = require("./ParkedVehicles")

type Kit = Kit.Kit
type Pane = Types.Pane

local gui = Palette.gui

-- How far signs stand off the wall, so ledges, pipes and balconies fit behind them.
local STANDOFF = 3
local FAR_OFF = 2.5 -- the same for the far towers

-- Colours that only signs use.
local INK = {
	cyanLow = { 26, 150, 164 },
	cyanMid = { 96, 236, 236 },
	cyanDark = { 12, 74, 88 },
	creamLow = { 238, 196, 128 },
	blueHaze = { 40, 104, 220 },
	mintDim = { 44, 158, 136 },
	mintGhost = { 30, 112, 100 },
	board = { 20, 19, 28 },
	sky = { 150, 208, 255 },
}

local function block(name: string): Plan.Block
	for _, list in { Plan.near, Plan.far, Plan.low } do
		for _, entry in list do
			if entry.name == name then
				return entry
			end
		end
	end
	error(`no building named {name}`)
end

-- The wall of a building; u starts at its left edge as seen from outside and v at world height 0.
local function wall(kit: Kit, name: string, face: Parts.Wall): Parts.Mount
	local b = block(name)
	if face == "+z" then
		return Parts.mount(kit, face, b.x, 0, b.z + b.d, b.w)
	elseif face == "-z" then
		return Parts.mount(kit, face, b.x + b.w, 0, b.z, b.w)
	elseif face == "+x" then
		return Parts.mount(kit, face, b.x + b.w, 0, b.z + b.d, b.d)
	end
	return Parts.mount(kit, face, b.x, 0, b.z, b.d)
end

-- Plaza, centre: the bright tower. A stepped light canopy, a ladder of tubes and a lit crown.
local function landmark(kit: Kit)
	kit:group("Landmark")
	local shades = { INK.cyanLow, INK.cyanMid, INK.cyanDark }
	local south, east = wall(kit, "Landmark", "+z"), wall(kit, "Landmark", "+x")
	local west = wall(kit, "Landmark", "-x")
	-- The belt drops one step towards the east, where the street opens. That half lies outside the podium: no mirror.
	Parts.lightbox(south, -4, 51.4, 4, 20, 4.8, shades, 5, "teal", 1.35, true)
	Parts.lightbox(south, 16, 49, 5, 19, 4.8, shades, 4.75, "teal", 1.35)
	Parts.lightbox(east, 0, 49, 4.4, 18, 4.8, shades, 4.5, "teal", 1.35)
	Parts.lightbox(west, 20, 51.4, 3.4, 10, 4.8, shades, 5, "teal", 1.35, true)
	Parts.lamp(south, 8, 47, 10, "cyan", 46, 0.8)
	Parts.lamp(east, 8, 45, 10, "cyan", 40, 0.6)
	kit:haze(-6, 38, -140, 42, 12, 8, "cyan", 24, 14, 0.92)

	-- Upper belt, above the bridge: the brightest thing on the skyline from the plaza and from the air.
	Parts.lightbox(south, -2, 90, 3, 34, 7, shades, 5.6, "teal", 1.6)
	Parts.lightbox(east, 0, 90, 3, 30, 7, shades, 5, "teal", 1.6)
	Parts.lightbox(west, 0, 90, 3, 30, 7, shades, 5, "teal", 1.6)
	kit:haze(-6, 86, -138, 42, 14, 6, "cyan", 22, 12, 0.92)

	-- Ladder: two rails and rungs that get rarer with height, up to an orange plate.
	for _, u in { 20.4, 24 } do
		Parts.solid(south, u - 0.3, 58, 1, 1.2, 74, 0.6, "trim")
		Parts.tube(south, u, 59, 1.6, 0.6, 72, 0.4, "teal")
	end
	local v = 60
	for rung = 1, 11 do
		Parts.tube(south, 21, v, 1.6, 3, 0.6, 0.4, "mint")
		v += 2.4 + rung * 0.7
	end
	local front = Parts.board(south, 17.4, 130, 1.4, 10, 12)
	local plate: { Pane } = {
		{ u = 0.4, v = 0.4, w = 9.2, h = 11.2, colour = gui.orange },
		{ u = 1.2, v = 1.2, w = 7.6, h = 9.6, colour = { 206, 74, 30 } },
	}
	Glyphs.panes(plate, Glyphs.set[6], 1.85, 2.4, 0.9, gui.amberPale)
	Parts.sheet(south, 17.4, 130, front, 10, 12, plate, { bright = 1.2 })

	-- Crown: a set-back light box under a dark cap.
	local b = block("Landmark")
	kit:box(b.x + 3, b.top, b.z + 3, b.w - 6, 1, b.d - 6, "trim", { detail = true })
	kit:box(b.x + 2.5, b.top + 6.5, b.z + 2.5, b.w - 5, 1, b.d - 5, "trim", { detail = true })
	kit:box(b.x + 4, b.top + 1, b.z + 4, b.w - 8, 5.5, b.d - 8, "black", { detail = true })
	for index, face in { "+z", "+x", "-x" } :: { Parts.Wall } do
		local m = wall(kit, "Landmark", face)
		local panes: { Pane } = {}
		for bay = 0, 3 do
			local left = bay * 5.5 + 0.3
			table.insert(panes, { u = left, v = 0.3, w = 4.9, h = 4.9, colour = INK.creamLow })
			table.insert(panes, { u = left, v = 1.3, w = 4.9, h = 2.9, colour = gui.cream })
		end
		Parts.sheet(m, 4, b.top + 1, -4, 22, 5.5, panes, { bright = if index == 1 then 1.9 else 1.6 })
		Parts.tube(m, 2.5, b.top + 7.5, -2.5, 25, 0.5, 0.5, "amber")
	end
end

-- Plaza, above the corner house: a red sheet of light with a carp, thrown up by a roof projector.
local function projection(kit: Kit)
	kit:group("Projection")
	local b = block("Corner")
	local floor, z = b.top, b.z + 20
	local mast = Parts.mount(kit, "+z", b.x + 2, floor, z)
	-- Projector: twin lattice masts, a cradle and a hot lens.
	for _, u in { 1, 24 } do
		Parts.solid(mast, u, 0, -1, 1.2, 16.8, 1.2, "steel")
		Parts.solid(mast, u, 0, 1.6, 1.2, 16.8, 0.8, "steel")
		for step = 0, 4 do
			Parts.solid(mast, u + 0.2, 1 + step * 3.4, 0.2, 0.8, 0.6, 1.4, "steelRed")
		end
	end
	Parts.solid(mast, 0, 15.5, -1.4, 26.4, 1.5, 4.2, "trim")
	Parts.solid(mast, 7, 10, -1, 12, 5.5, 3.4, "steel")
	Parts.tube(mast, 1.5, 17, 0.2, 23.4, 0.5, 0.8, "red")
	Parts.tube(mast, 8, 9.6, 0, 10, 0.4, 1.4, "orangeHot")

	local picture = Art.carp(60, 80)
	local w, h = 30, 40
	local panes: { Pane } = {}
	Art.panes(panes, picture, 0, 0, 0.5)
	-- A second, larger script column floats just in front of the sheet.
	local script: { Pane } = {}
	Glyphs.column(script, { 3, 8, 1, 10, 4 }, 0, 29.5, 0.56, { gui.cream }, 0.05)
	for _, face in { "+z", "-z" } :: { Parts.Wall } do
		local m = if face == "+z"
			then Parts.mount(kit, "+z", b.x + 1, floor + 19, z + 0.2)
			else Parts.mount(kit, "-z", b.x + 1 + w, floor + 19, z)
		Parts.sheet(m, 0, 0, 0, w, h, panes, { bright = 1.15 })
		if face == "+z" then
			Parts.sheet(m, w - 1.4, 9, 2.4, 4, 30, script, { bright = 1.5 })
		end
	end
	-- The folded edge: running text on a narrow side sheet.
	local side = Parts.mount(kit, "+x", b.x + 1 + w, floor + 19, z)
	local lines: { Pane } = { { u = 0, v = 0, w = 12, h = h, colour = { 150, 22, 38 }, alpha = 0.5 } }
	Glyphs.text(lines, 11, 1, h - 2, 10, 12, 0.5, gui.coral, 0.1)
	Parts.sheet(side, 0, 0, 0, 12, h, lines, { bright = 1.2 })
	kit:haze(b.x + 4, floor + 8, z - 3, 22, 14, 6, "coral", 18, 12, 0.92)
	kit:light(b.x + 15, floor + 12, z + 8, "coral", 44, 0.7)
end

-- Plaza, corner house: a white tube word with a blue halo and a tall blade on its street edge.
local function corner(kit: Kit)
	kit:group("Corner")
	local south = wall(kit, "Corner", "+z")
	local rail = 1.6
	-- It stands on the ledge between the lower and the upper house.
	for _, v in { 42.4, 48.3 } do
		Parts.solid(south, 1, v, rail - 0.4, 28.6, 0.5, 0.5, "steel")
	end
	for _, u in { 3, 14, 27 } do
		Parts.solid(south, u, 41.2, rail - 0.9, 0.7, 9, 0.5, "steel")
		Parts.solid(south, u, 46, -3, 0.7, 0.7, rail + 2.5, "steel")
	end
	local long = Parts.word(south, { 2, 7, 4, 9, 11 }, 2, 43, rail + 0.2, 0.65, "white", nil, true, true)
	-- Offset blue copy behind the word gives the halo its colour.
	Parts.word(south, { 2, 7, 4, 9, 11 }, 2.3, 42.7, rail - 0.2, 0.65, "blue", nil, true)
	Parts.spill(south, 3, 43, -2.2, long, 5.2, 6, INK.blueHaze, 0.1)
	Parts.lamp(south, 15, 45, 6, "blue", 38, 0.9)

	local east = wall(kit, "Corner", "+x")
	Parts.blade(east, 2, 11, 2.8, 5, 21, function(into, w, h)
		table.insert(into, { u = 0.35, v = 0.35, w = w - 0.7, h = h - 0.7, colour = gui.pink })
		table.insert(into, { u = 0.8, v = 0.8, w = w - 1.6, h = h - 1.6, colour = { 44, 12, 30 } })
		Glyphs.column(into, { 5, 12, 3, 8, 10 }, 1.1, h - 1.6, 0.4, { gui.cream, gui.pink })
	end, "pink", 1.35, true)
	Parts.lamp(south, 35, 20, 4, "pink", 30, 0.7)
end

-- West side of the plaza: the mural, the umbrella and the low shop signs under the arcade.
local function arcade(kit: Kit)
	kit:group("Arcade")
	local b = block("Arcade")
	local east = wall(kit, "Arcade", "+x")
	local function along(z: number): number
		return b.z + b.d - z
	end

	-- Mural screen of half-stud pixels in a heavy frame, lit from its foot.
	local w, h = 24, 17
	local u = along(12)
	local front = Parts.board(east, u, 13, STANDOFF + 0.1, w, h)
	local mural: { Pane } = {}
	Art.panes(mural, Art.snail(48, 34), 0, 0, 0.5)
	Parts.sheet(east, u, 13, front, w, h, mural, { bright = 1.1, mirror = true })
	Parts.solid(east, u - 1, 11, STANDOFF - 0.4, w + 2, 1, 2.4, "trim")
	Parts.tube(east, u + 1, 12, front + 0.7, w - 9, 0.4, 0.4, "red", true)
	Parts.lamp(east, u + w * 0.3, 18, 11, "coral", 34, 0.6)
	kit:haze(b.x + b.w + 3, 2, -12, 8, 16, 24, "coral", 16, 10, 0.93)

	-- Umbrella line sign on a dark board: stepped dome, shaft and hook, with rain pieces that fall past it.
	local dome = along(-38)
	local plate = Parts.board(east, dome - 2.5, 17, 2.5, 16.5, 15.5)
	local function line(du: number, dv: number, lw: number, lh: number, colour: string)
		Parts.tube(east, dome + du, 19 + dv, plate, lw, lh, 0.8, colour, true)
	end
	for _, piece in
		{
			{ 0, 5, 0.5, 1.5 },
			{ 0.5, 6.5, 0.5, 1.5 },
			{ 1, 8, 1, 0.5 },
			{ 2, 8.5, 1.5, 0.5 },
			{ 3.5, 9, 4, 0.5 },
			{ 7.5, 8.5, 1.5, 0.5 },
			{ 9, 8, 1, 0.5 },
			{ 10, 6.5, 0.5, 1.5 },
			{ 10.5, 5, 0.5, 1.5 },
			{ 0.5, 4.5, 2.5, 0.5 },
			{ 4, 4.5, 3, 0.5 },
			{ 8, 4.5, 2.5, 0.5 },
		}
	do
		line(piece[1], piece[2], piece[3], piece[4], "cyanHot")
	end
	line(5.3, 0.5, 0.5, 4, "white")
	line(5.8, 0, 2, 0.5, "white")
	line(7.8, 0.5, 0.5, 1.5, "white")
	for _, drop in { { 1.5, 11 }, { 6, 11.5 }, { 11.8, 9 }, { 12.6, 4.5 }, { -1.2, 3 } } do
		line(drop[1], drop[2], 0.5, 1.5, "blue")
	end
	Parts.spill(east, dome + 0.5, 20, plate + 0.05, 10.5, 9, 2.8, INK.blueHaze, 0.11)
	Parts.lamp(east, dome + 5, 22, 8, "cyan", 28, 0.6)

	Parts.blade(east, along(-26), 11, 1.4, 3.4, 13, function(into, bw, bh)
		table.insert(into, { u = 0.2, v = 0.2, w = bw - 0.4, h = bh - 0.4, colour = { 120, 24, 24 } })
		Glyphs.column(into, { 11, 2, 7, 4 }, 0.65, bh - 0.8, 0.3, { gui.amberPale, gui.coral })
	end, "red", 1.3, true)

	-- Roof sign on the south edge, for the view from above.
	kit:group("ArcadeRoof")
	local south = wall(kit, "Arcade", "+z")
	Parts.truss(south, 6, b.top, -4, 30, 11)
	Parts.word(south, { 10, 1, 5, 8 }, 7.5, b.top + 2.4, -3.05, 0.85, "pink", nil)
	Parts.lamp(south, 20, b.top + 5, 3, "pink", 34, 0.7)
end

-- West: a tall blue poster on the stacked block and a stepped line running up the tower behind it.
local function west(kit: Kit)
	kit:group("Poster")
	local south = wall(kit, "Stack", "+z")
	local w, h = 26, 36
	local front = Parts.board(south, 9, 52, 0.6, w, h)
	-- Struts back to the two set-back parts of the house.
	for _, u in { 14, 29 } do
		Parts.solid(south, u, 57.3, -4.5, 1, 1, 5.3, "steel")
		Parts.solid(south, u, 84, -8.5, 1, 1, 9.3, "steel")
	end
	local panes: { Pane } = {}
	Art.panes(panes, Art.umbrella(52, 72), 0, 0, 0.5)
	Glyphs.text(panes, 21, 3, h - 2.6, 17, 2, 0.5, gui.white)
	Parts.sheet(south, 9, 52, front, w, h, panes, { bright = 1.6 })
	Parts.solid(south, 7, 50, -1, w + 4, 1.6, 3.4, "trim")
	Parts.tube(south, 11, 51.6, front + 0.6, 14, 0.4, 0.4, "cyanHot")
	Parts.spill(south, 9, 52, -3.4, w, 14, 6, INK.blueHaze, 0.1)
	Parts.lamp(south, 22, 66, 14, "blue", 52, 1)
	kit:haze(-108, 46, -90, 34, 30, 8, "blue", 34, 12, 0.92)

	-- Lantern on the roof: a block of pale blue slats that swallows the roof clutter below it.
	kit:group("Lantern")
	local x, z = -99.3, -136.2
	kit:box(x, 95.8, z, 20, 13.7, 22, "black", { detail = true })
	kit:box(x - 1, 109.5, z - 1, 22, 1, 24, "trim", { detail = true })
	kit:box(x - 1, 98.5, z - 1, 22, 1, 24, "trim", { detail = true })
	for index, side in
		{
			Parts.mount(kit, "+z", x, 99.5, z + 22, 20),
			Parts.mount(kit, "+x", x + 20, 99.5, z + 22, 22),
			Parts.mount(kit, "-x", x, 99.5, z, 22),
		}
	do
		local long = assert(side.wide, "a side needs its width")
		local bars: { Pane } = {}
		for bar = 0, math.floor(long / 1.8) - 1 do
			local low = if (bar * 3 + index) % 7 == 0 then 4.6 else 0.6
			table.insert(bars, { u = 0.5 + bar * 1.8, v = low, w = 1.2, h = 9.4 - low, colour = INK.sky })
			table.insert(bars, { u = 0.5 + bar * 1.8, v = low, w = 1.2, h = 1.2, colour = gui.blue })
		end
		Parts.sheet(side, 0, 0, 0, long, 9.9, bars, { bright = 1.5 })
	end
	kit:light(x + 24, 104, z + 26, "blue", 50, 0.9)

	kit:group("StepLine")
	local tower = wall(kit, "T12", "+z")
	local u, v = 13, 86
	for step = 1, 7 do
		local up = 8 + (step * 5) % 9
		Parts.tube(tower, u, v, -1.6, 1.2, up, 0.6, "amberHot")
		Parts.solid(tower, u + 0.2, v + up * 0.4, -8, 0.8, 0.8, 6.4, "steel")
		v += up
		local across = if step == 4 then 7 else 3.4
		Parts.tube(tower, u, v, -1.6, across + 1.2, 1.2, 0.6, "amberHot")
		u += across
	end
	local side = wall(kit, "T12", "+x")
	Parts.tube(tower, 2, 197, FAR_OFF, 40, 1, 0.6, "blue")
	Parts.stays(tower, 2, 197, 40, -9, FAR_OFF)
	Parts.tube(side, 2, 197, FAR_OFF, 56, 1, 0.6, "blue")
	Parts.stays(side, 2, 197, 56, -9, FAR_OFF)
end

-- North: marks on the middle and far towers. Large pixels, few shapes, readable through the haze.
local function skyline(kit: Kit)
	kit:group("Skyline")
	-- Orange script column on the tenement, on the outer edge of its street wall.
	local tenement = wall(kit, "Tenement", "+z")
	local front = Parts.board(tenement, 18, 25, 4.2, 6.4, 40)
	local column: { Pane } = {}
	Glyphs.column(column, { 4, 9, 1, 12, 6 }, 0.85, 38.2, 0.68, { gui.orange, gui.orange, gui.amber })
	Parts.sheet(tenement, 18, 25, front, 6.4, 40, column, { bright = 1.4 })
	Parts.lamp(tenement, 21, 46, 10, "orange", 36, 0.6)

	-- Mint slats of unequal length.
	local slats = wall(kit, "T05", "+z")
	Parts.solid(slats, 7, 127, -3.4, 31, 36, 0.8, "black")
	for index, long in { 28, 28, 18, 28, 10, 21 } do
		local v = 161 - index * 5.4
		Parts.solid(slats, 8, v + 1, -2.6, 29, 0.8, 1, "trim")
		Parts.tube(slats, if index % 2 == 0 then 36.5 - long else 8.5, v, -2.4, long, 1, 0.6, "teal")
	end

	-- A page of mint script, printed in light on the big eastern tower.
	local page = wall(kit, "T06", "+z")
	local lines: { Pane } = { { u = 0, v = 0, w = 40, h = 46, colour = INK.board, alpha = 0.12 } }
	Glyphs.text(lines, 31, 2, 44, 36, 7, 1, gui.mint, 0.05)
	Parts.sheet(page, 5, 118, FAR_OFF, 40, 46, lines, { bright = 1.9 })
	Parts.tube(page, 5, 166, FAR_OFF, 26, 1, 0.6, "mint")
	Parts.stays(page, 5, 166, 26, -9, FAR_OFF)

	-- Amber plate high on the northern tower.
	local plate = wall(kit, "T03", "+z")
	local high: { Pane } = {}
	Glyphs.panes(high, Glyphs.set[8], 2.1, 3, 1.4, gui.amber)
	Parts.outline(0, 0, 14, 18, 1, function(u, v, w, h)
		table.insert(high, { u = u, v = v, w = w, h = h, colour = gui.orange })
	end, 3)
	Parts.solid(plate, 4, 229, FAR_OFF - 0.4, 14, 18, 0.4, "black")
	Parts.stays(plate, 4, 238, 14, -9, FAR_OFF - 0.4)
	Parts.sheet(plate, 4, 229, FAR_OFF, 14, 18, high, { bright = 1.6 })

	-- Two lit rails on the cyan tower, one broken.
	local rails = wall(kit, "T01", "+x")
	for _, v in { 72, 94, 112, 144 } do
		Parts.solid(rails, 16.5, v, -9, 5, 0.6, 5.3, "steel")
	end
	Parts.tube(rails, 17, 68, -3.8, 1, 80, 0.6, "cyanHot")
	Parts.tube(rails, 20, 68, -3.8, 1, 30, 0.6, "cyanHot")
	Parts.tube(rails, 20, 108, -3.8, 1, 40, 0.6, "cyanHot")
end

-- East side of the walkway: shop fronts at deck height, a double blade, a roof word and a poster.
local function shops(kit: Kit)
	kit:group("Shops")
	local b = block("Shops")
	local west_, south = wall(kit, "Shops", "-x"), wall(kit, "Shops", "+z")
	local deck = Plan.deck.top

	-- Door at the end of the link bridge.
	local door = Plan.deckLink.z1 - b.z
	Parts.solid(west_, door + 0.8, deck + 8.6, -1.3, 5.4, 0.8, 3.4, "black")
	Parts.tube(west_, door + 1, deck + 8.8, 2, 5, 0.4, 0.4, "cyanHot")
	local face = Parts.board(west_, door - 1, deck + 13, STANDOFF - 0.5, 10, 3.4)
	local name: { Pane } = {}
	for index, pick in { 9, 4, 12, 2 } do
		Glyphs.panes(name, Glyphs.set[pick], 0.7 + (index - 1) * 2.3, 0.7, 0.25, gui.cream)
	end
	Parts.sheet(west_, door - 1, deck + 13, face, 10, 3.4, name, { bright = 1.4 })
	Parts.lamp(west_, door + 4, deck + 7, 6, "cyan", 24, 0.7)

	-- Double blade at the corner: the back row is an offset, dimmer copy.
	Parts.solid(south, 1.4, 31, 0, 0.6, 0.6, 5, "steel")
	Parts.solid(south, 1.4, 45, 0, 0.6, 0.6, 5, "steel")
	local ghost: { Pane } = {}
	Glyphs.column(ghost, { 7, 1, 10, 5 }, 1, 15.4, 0.38, { INK.mintGhost })
	Glyphs.column(ghost, { 7, 1, 10, 5 }, 0.6, 15.8, 0.38, { gui.mint })
	Parts.solid(south, 0.4, 30, 5, 4, 16.4, 0.4, "black")
	Parts.sheet(south, 0.4, 30, 5.4, 4, 16.4, ghost, { bright = 1.2 })
	Parts.lamp(south, 2.4, 38, 3, "mint", 22, 0.7)

	-- Small amber advert on the set-back upper floors.
	local poster = Parts.board(south, 22, 49.8, -3, 9, 12.5)
	Parts.stays(south, 22, 57, 9, -9, -3)
	local advert: { Pane } = {}
	Art.panes(advert, Art.kettle(36, 50), 0, 0, 0.25)
	Glyphs.text(advert, 5, 1.2, 12, 5, 2, 0.25, gui.cream)
	Parts.sheet(south, 22, 49.8, poster, 9, 12.5, advert)
	Parts.lamp(south, 26, 54, 3, "orange", 22, 0.5)

	-- Blue roof word on a lattice, facing the walkway.
	kit:group("ShopsRoof")
	Parts.truss(west_, 1, b.top + 0.6, -5.4, 24, 9)
	Parts.word(west_, { 6, 3, 11, 8 }, 2.2, b.top + 3, -4.45, 0.68, "blue", nil)
	Parts.lamp(west_, 13, b.top + 5, -1, "blue", 30, 0.8)

	-- Landing pad: a big cream light box in a deep tray. The tray hides it from the walkway below.
	kit:group("Pad")
	local x, y, z = b.x + 5, b.top + 0.6, b.z + 27
	local w, d = 33, 27
	local rise, high = 5, 6.5
	kit:box(x + 5.2, y - 0.2, z + 5.2, w - 10.4, rise + 0.2, d - 10.4, "black", { detail = true })
	kit:box(x, y + rise, z, w, 0.8, d, "trim", { detail = true })
	for _, lip in { { x, z + d - 0.7, w, 0.7 }, { x, z, 0.7, d - 0.7 } } do
		kit:box(lip[1], y + rise + 0.8, lip[2], lip[3], 2.1, lip[4], "steel", { detail = true })
	end
	-- Ribs and small lamps under the tray.
	for rib = 0, 5 do
		kit:box(x + 0.4, y + rise - 0.8, z + 1.5 + rib * 4.8, 4.6, 0.8, 0.8, "steel", { detail = true })
		kit:box(x + 5 + rib * 4.8, y + rise - 0.8, z + d - 5, 0.8, 0.8, 4.6, "steel", { detail = true })
	end
	for _, at in { 4.4, 18.8 } do
		kit:glow(x + 1.4, y + rise - 0.4, z + at, 2, 0.4, 0.8, "amber", { detail = true })
	end
	local base = y + rise + 0.8
	local inX, inZ, inW, inD = x + 4, z + 1, w - 5, d - 5
	kit:box(inX, base, inZ, inW, high, inD, "black", { detail = true })
	kit:box(inX - 0.6, base + high, inZ - 0.6, inW + 1.2, 0.8, inD + 1.2, "steel", { detail = true })
	for _, side in
		{
			Parts.mount(kit, "+z", inX, base, inZ + inD, inW),
			Parts.mount(kit, "-x", inX, base, inZ, inD),
		}
	do
		local long = assert(side.wide, "a side needs its width")
		local bays = math.round(long / 6)
		local shine: { Pane } = {}
		for bay = 0, bays - 1 do
			local bw = long / bays
			table.insert(
				shine,
				{ u = bay * bw + 0.15, v = 0.2, w = bw - 0.3, h = high - 0.4, colour = INK.creamLow }
			)
			table.insert(
				shine,
				{ u = bay * bw + 0.15, v = 1.1, w = bw - 0.3, h = high - 1.8, colour = gui.cream }
			)
		end
		Parts.sheet(side, 0, 0, 0, long, high, shine, { bright = 1.9 })
		Parts.tube(side, -0.6, high + 0.2, 0.6, long + 1.2, 0.3, 0.4, "teal")
	end
	local marks: { Pane } = {}
	local function mark(u: number, v: number, mw: number, mh: number)
		table.insert(marks, { u = u, v = v, w = mw, h = mh, colour = gui.amber })
	end
	Parts.outline(2, 2, inW - 4, inD - 4, 0.8, mark, 6)
	Glyphs.panes(marks, Glyphs.set[11], 4, 3.6, 1.1, gui.amber)
	kit:panel("+y", inX, base + high + 0.8, inZ, inW, inD, marks, { bright = 1.2 })
	kit:group("Parked")
	Vehicles.place(kit, "bubble", inX + 9, base + high + 1.1, inZ + 5, "-x")
	Vehicles.place(kit, "saloon", inX + 20, base + high + 1.1, inZ + 11, "+z")
	kit:group("Pad")
	kit:light(inX - 4, base + 3, inZ + inD + 4, "white", 30, 0.6)
end

-- North-east: the works building, seen from the walkway past the crane and from the plaza over the road.
local function machine(kit: Kit)
	kit:group("Machine")
	local b = block("Machine")
	local south = wall(kit, "Machine", "+z")

	-- White slat box above the light slots of the south wall.
	local face = Parts.board(south, 16, 22, 2.4, 11, 6)
	local slats: { Pane } = {}
	for index = 0, 6 do
		table.insert(slats, { u = 0.6 + index * 1.45, v = 0.7, w = 0.95, h = 4.6, colour = gui.white })
	end
	Parts.sheet(south, 16, 22, face, 11, 6, slats, { bright = 1.2 })
	Parts.lamp(south, 21, 26, 7, "white", 22, 0.5)

	-- Mint page of script above the roof: two sheets, one behind the other.
	local emitter = Parts.mount(kit, "-x", b.x + 8, b.top, b.z + 16)
	Parts.solid(emitter, 23, -2.5, -2, 11, 5.5, 3, "steel")
	Parts.tube(emitter, 24, 3, -1, 9, 0.4, 1, "teal")
	local near: { Pane } = {}
	Glyphs.text(near, 41, 0, 25, 35, 4, 1, gui.mint, 0.1)
	Parts.sheet(emitter, 0, 21, 0, 36, 26, near, { bright = 1.5 })
	local behind: { Pane } = {}
	Glyphs.text(behind, 41, 0.6, 24.4, 35, 4, 1, INK.mintDim, 0.55)
	Parts.sheet(emitter, 0, 21, -1.6, 36, 26, behind)
	Parts.lamp(emitter, 28, 6, 4, "mint", 34, 0.5)
end

-- Vehicles that wait: one at the market gallery, one at the walkway, one by the tower door. Two stand on the pad.
local function parked(kit: Kit)
	kit:group("Parked")
	Vehicles.place(kit, "parcel", 113.6, Plan.deck.top - 0.4, -44, "-z")
	Vehicles.place(kit, "flatbed", 64.4, Plan.deck.top - 3, -42, "+z")
	Vehicles.place(kit, "racer", 1, 0.5, -132, "+x")
end

local function build(kit: Kit): boolean
	landmark(kit)
	projection(kit)
	corner(kit)
	arcade(kit)
	west(kit)
	skyline(kit)
	shops(kit)
	machine(kit)
	parked(kit)
	return true
end

return build
