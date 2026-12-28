--!strict
-- ORVANE, north-west: the family tower in ice blue. A mast and a broken tilted ring that turns on its top, and water
-- over the middle door of the street.
local Common = require("./common")
local Family = require("./family")
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Marks = require("./marks")
local Palette = require("../../palette")
local Signs = require("./signs")

local WHITE = { 62, 66, 74 }
local CAPGREY = { 46, 50, 58 }

return function(k: Kit.Kit, t: Layout.Tower)
	local c = Palette.towers.ORVANE
	local CF, rad = k.CF, math.rad
	local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
	local centre = CF.new(cx, 0, cz)
	local FAR = Common.FAR_STONE
	local function block(where, name, frame, side, y0, y1, rgb, options)
		return k.part(where, name, { side, y1 - y0, side }, frame * CF.new(0, (y0 + y1) / 2, 0), rgb, options)
	end
	local MARK = Marks.ORVANE
	Family.build(k, t, c.glow, MARK)
	local shaft = Family.shaftRect(t)
	-- Steps back twice, on different sides, so that the outline is not one box from any view.
	Family.stack(k, t, shaft, {
		{ top = 200, inset = { 0, 0, 0, 0 }, slot = true },
		{ top = 290, inset = { 5, 0, 5, 0 }, slot = true },
		{ top = 356, inset = { 7, 7, 0, 7 } },
	}, c.glow, 1, "+x")
	local top = Family.inset(shaft, { 7, 7, 0, 7 })
	block("ORVANE", "cap edge", centre, 24, 355.7, 359, WHITE, FAR)
	block("ORVANE", "cap", centre, 20, 359, 367, CAPGREY, FAR)
	local y = 351

	-- A lit edge under the cap, and the one picture sign, towards the south for the north tower.
	for _, side in { "+x", "-x", "+z", "-z" } do
		local frame, half = Common.face(k, top, side)
		Common.put(k, frame)(
			"Marks",
			"crown line",
			-half + 4,
			half - 4,
			353.8,
			354.6,
			0.3,
			0.6,
			c.glow,
			Common.FAR_LINE
		)
	end
	local lower = Family.inset(shaft, { 5, 0, 5, 0 })
	Signs.build(k, (Common.face(k, lower, "+z")), t.name, 0, 214)
	Signs.front(k, shaft, t.name)
	-- A large picture sign over the lobby, on the front towards the plaza.
	do
		local b = t.box
		local at = { face = "+z" :: "+z", x = (b[1] + b[3]) / 2 + -24, y = Layout.UP + 22, z = b[4] + 1 }
		LiveSigns.place(k, "panel", at, { colour = "cyanHot", wide = 24, high = 14, thick = 0.26 })
	end

	block("ORVANE", "mast foot", centre, 8, y + 15, y + 22, CAPGREY, FAR)
	block("ORVANE", "mast", centre, 3, y + 22, 406, WHITE, Common.FAR_METAL)
	for _, at in { 396, 401 } do
		block("ORVANE", "mast ring", centre, 6, at, at + 0.8, CAPGREY, Common.FAR_METAL)
	end
	local beacon = k.mover(
		"Orvane beacon",
		centre,
		{ { "pulse", Seconds = 2.4, Dim = 0.25 } },
		{ range = 1600, far = true }
	)
	block(beacon, "beacon", centre, 4.4, 406, 409, c.glow, Common.LINE)

	local pivot = CF.new(cx, 386, cz)
	local tilted = pivot * CF.Angles(rad(15), 0, 0)
	local halo = k.mover("Orvane ring", pivot, { { "spin", Seconds = 36 } }, Common.SEEN)
	for i = 0, 23 do
		if i >= 5 and i <= 7 then
			continue
		end
		local cf = tilted * CF.Angles(0, rad(i * 15), 0) * CF.new(38, 0, 0)
		local high = if i % 2 == 0 then 6 else 5.6
		k.part(halo, "ring", { 4.5, high, 10.4 }, cf, WHITE, Common.STONE)
		k.part(halo, "ring light", { 0.6, 1.6, 9 }, cf * CF.new(2.5, 0, 0), c.glow, Common.LINE)
		if i % 4 == 1 then
			k.part(halo, "ring stay", { 34, 0.8, 0.8 }, cf * CF.new(-19, 0, 0), CAPGREY, Common.METAL)
		end
	end
	block(beacon, "crown glow", centre, 5.6, y + 22.2, y + 24, c.glow, Common.LINE)

	local frame = Common.face(k, t.box, "-z")
	Common.sheet(
		k,
		"Orvane door water",
		frame,
		-6,
		6,
		44.4,
		49,
		0.35,
		-0.4,
		{ 74, 142, 178 },
		{ { 214, 244, 250 }, { 160, 220, 236 }, { 250, 255, 255 } },
		0.05
	)
end
