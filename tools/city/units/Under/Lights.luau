--!strict
-- Work lights of the under layer. Every one is a wide cone that only points down, so that none of it shows through
-- the floor of the city above. Where they go is planned in shared.luau: each leaves as little dark as it can.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")
local Smooth = require("../../smooth")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local R_T0, R_T1, GALLERY, PLAZA = Layout.R_T0, Layout.R_T1, Layout.GALLERY, Layout.PLAZA
	local part, box, CF, V = k.part, k.box, k.CF, k.V
	local GLOW, DECOR, hash = Shared.GLOW, Shared.DECOR, Shared.hash

	local WARM = { Shared.WARM, Shared.AMBER }
	local FIRE = { Shared.FIRE, Shared.ORANGE }
	-- Cold lamps are pale and short: between the pools the street stays dark.
	local COLD = { { 194, 214, 238 }, { 160, 178, 200 } }

	-- `cf` is on the wall at lamp height, its -Z looking away from the wall.
	local function lamp(cf: any, colour: { Shared.Rgb }, range: number, bright: number, drop: number)
		-- Its back end runs into the wall or column, which lies up to 0.5 behind `cf`.
		part("Lamps", "bracket", { 0.5, 0.5, 2.2 }, cf * CF.new(0, 0.5, -0.5), Shared.STEEL, DECOR)
		part("Lamps", "hood", { 2.6, 0.5, 1.6 }, cf * CF.new(0, 0.15, -1.9), Shared.TRIM, DECOR)
		local lens = part("Glow", "lens", { 2, 0.3, 1.1 }, cf * CF.new(0, -0.25, -1.9), colour[2], GLOW)
		Shared.down(k, lens, colour[1], range, bright)
		if drop > 0 then
			local top = (cf * CF.new(0, -0.4, -1.9)).Position
			local foot = (cf * CF.new(0, -drop, -2.8)).Position
			Shared.shaft(k, lens, top, foot, 1.4, 8, colour[1], 0.86)
		end
	end

	-- The streets and courts. Warm is the rule; each side of the map has one second colour.
	for i, spot in Shared.lamps() do
		local x, y, z = spot.x, spot.y, spot.z
		-- On a smooth front a lamp hangs above the height that players run at.
		if Smooth.at(x, z) then
			y = math.max(y, Smooth.RUN + 2.5)
		end
		local h = hash(x, z)
		local colour = if h < 0.67 then WARM else COLD
		local warm = colour == WARM
		local way = spot.way
		if way then
			local n = V.new(way[1], 0, way[2])
			local range, bright = if warm then 56 else 46, if warm then 5.2 else 4.2
			lamp(
				CF.lookAlong(V.new(x, y, z) - n * 1.9, n),
				colour,
				range,
				bright,
				if i % 3 ~= 1 then y - 3 else 0
			)
		else
			box(
				"Lamps",
				"stem",
				x - 0.2,
				y + 0.8,
				z - 0.2,
				x + 0.2,
				Layout.UNDER,
				z + 0.2,
				Shared.TRIM,
				DECOR
			)
			box("Lamps", "shade", x - 2, y + 0.1, z - 2, x + 2, y + 0.8, z + 2, Shared.STEEL, DECOR)
			local lens =
				box("Glow", "lens", x - 1.3, y - 0.3, z - 1.3, x + 1.3, y + 0.1, z + 1.3, colour[2], GLOW)
			Shared.down(k, lens, colour[1], if warm then 56 else 46, if warm then 5.8 else 4.6, 164)
			if i % 3 ~= 1 then
				Shared.shaft(k, lens, V.new(x, y - 0.3, z), V.new(x, 0, z), 2.6, 14, colour[1], 0.88)
			end
		end
	end

	-- Gallery and plaza: every other ring column, facing into the open round.
	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		if i % 2 == 0 then
			local x, z = math.floor(94 * cos(a) + 0.5), math.floor(94 * sin(a) + 0.5)
			local out = V.new(-cos(a), 0, -sin(a))
			lamp(CF.lookAlong(V.new(x, GALLERY + 14, z) + out * 3.6, out), WARM, 44, 3, 13)
		elseif i % 4 == 1 then
			local x, z = math.floor(56 * cos(a) + 0.5), math.floor(56 * sin(a) + 0.5)
			local out = V.new(-cos(a), 0, -sin(a))
			lamp(CF.lookAlong(V.new(x, PLAZA + 12, z) + out * 2.6, out), FIRE, 44, 3, 11)
		end
	end
	-- The cores under the terraces.
	for i = 0, 3 do
		local a = rad(i * 90 + (if i % 2 == 0 then 8 else -8))
		local way = if i % 2 == 0 then 1 else -1
		local d = if way > 0 then R_T1 + 0.2 else R_T0 - 0.2
		local n = V.new(way * cos(a), 0, way * sin(a))
		lamp(CF.lookAlong(V.new(d * cos(a), 15, d * sin(a)), n), if i < 2 then WARM else COLD, 48, 3.4, 0)
	end

	-- Wall washers: they light the wall and the floor behind a fighter where the street was dark, above the wall-run band
	-- of nothing, and reach no higher than the slab.
	local function washer(face: string, plane: number, at: number, y: number)
		local n = Layout.WAY[face]
		local x, z = if n[1] ~= 0 then plane else at, if n[1] ~= 0 then at else plane
		local way = V.new(n[1], 0, n[2])
		local cf = CF.lookAlong(V.new(x, y, z), way)
		part("Lamps", "washer hood", { 3.2, 0.5, 1.2 }, cf * CF.new(0, 0.3, -0.6), Shared.TRIM, DECOR)
		local lens =
			part("Glow", "washer", { 2.8, 0.25, 0.7 }, cf * CF.new(0, -0.1, -0.75), Shared.AMBER, GLOW)
		Shared.down(k, lens, Shared.WARM, 30, 4, 156)
	end
	-- The long bare walls of the judged places, nearest spot first.
	local _, long = Shared.walls()
	local washed: { { number } } = {}
	for _, spot in
		{
			{ -20, -195 },
			{ -20, -250 },
			{ -20, -300 },
			{ 20, 195 },
			{ 20, 250 },
			{ -235, -175 },
			{ 235, 175 },
			{ -384, -84 },
			{ -384, 84 },
			{ 384, -84 },
			{ 384, 84 },
		}
	do
		local best: Shared.Bay?, at, least = nil, 0, 40 * 40
		for _, run in long do
			if run.flush or Smooth.front(run) then
				continue
			end
			local n = Layout.WAY[run.face]
			local along = if n[1] ~= 0 then spot[2] else spot[1]
			local here = math.clamp(along, run.at - run.wide / 2 + 2, run.at + run.wide / 2 - 2)
			local x, z = if n[1] ~= 0 then run.plane else here, if n[1] ~= 0 then here else run.plane
			local d = (x - spot[1]) ^ 2 + (z - spot[2]) ^ 2
			local taken = false
			for _, other in washed do
				taken = taken or (x - other[1]) ^ 2 + (z - other[2]) ^ 2 < 20 * 20
			end
			if d < least and not taken then
				best, at, least = run, here, d
			end
		end
		if best then
			local n = Layout.WAY[best.face]
			table.insert(
				washed,
				{ if n[1] ~= 0 then best.plane else at, if n[1] ~= 0 then at else best.plane }
			)
			washer(best.face, best.plane + 0.02 * (n[1] + n[2]), at, 12.6)
		end
	end

	-- And the big blank ends of the cores beside the ring street, which face along the way one runs.
	for _, core in { { 180, -1 }, { 0, -1 }, { 90, 1 }, { 270, 1 } } do
		local e = core[2]
		local q = math.rad(core[1] + e * 15.8)
		local way = V.new(-sin(q), 0, cos(q)) * e
		local at = V.new(122 * cos(q), 12.6, 122 * sin(q)) + way * 0.82
		local cf = CF.lookAlong(at, way)
		part("Lamps", "washer hood", { 3.2, 0.5, 1.2 }, cf * CF.new(0, 0.3, -0.6), Shared.TRIM, DECOR)
		local lens =
			part("Glow", "washer", { 2.8, 0.25, 0.7 }, cf * CF.new(0, -0.1, -0.75), Shared.AMBER, GLOW)
		Shared.down(k, lens, Shared.WARM, 32, 4.2, 156)
	end

	-- The service tunnel.
	for _, s in { -1, 1 } do
		for _, t in { { 92, 0, FIRE }, { 114, 0, COLD }, { 165, 16, WARM } } do
			local x, z, c = s * t[1], s * t[2], t[3]
			local lens = box("Glow", "tunnel lamp", x - 2, -10.4, z - 0.6, x + 2, -10, z + 0.6, c[2], GLOW)
			Shared.down(k, lens, c[1], 36, 2.4, 168)
			box("Lamps", "tunnel housing", x - 2.4, -10.3, z - 1, x + 2.4, -9.92, z + 1, Shared.TRIM, DECOR)
		end
	end

	-- A few failing tubes: painted light only.
	local bays = Shared.walls()
	local tubes = 0
	for index, bay in bays do
		if tubes >= 10 then
			break
		end
		if bay.flush or bay.tower or index % 7 ~= 3 or bay.wide < 9 or Smooth.front(bay) then
			continue
		end
		local signed = false
		for _, sign in Layout.signs do
			signed = signed or math.abs(sign.at[1] - bay.x) + math.abs(sign.at[2] - bay.z) < bay.wide / 2 + 10
		end
		if signed then
			continue
		end
		tubes += 1
		local n = Layout.WAY[bay.face]
		local at = bay.at
		local tube = k.mover(
			`tube {tubes}`,
			CF.new(bay.x + n[1] * 1.5, 12, bay.z + n[2] * 1.5),
			{ { "flicker", Quiet = 4 + tubes % 5 } },
			{ phase = tubes * 1.7, range = 240 }
		)
		Shared.slab(k, tube, "tube", bay, at - 3, at + 3, 12, 12.35, 1.4, 1.75, { 180, 214, 230 }, GLOW)
		Shared.slab(
			k,
			"Lamps",
			"tube back",
			bay,
			at - 3.3,
			at + 3.3,
			12.35,
			12.7,
			0,
			1.85,
			Shared.TRIM,
			DECOR
		)
	end
end
