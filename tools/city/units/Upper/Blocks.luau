--!strict
-- The buildings above the promenade, in three families. Each has a set-back ground floor with shops behind piers,
-- storeys with a glass core behind stone, and a roof of its own. Faces with a wall run or a portal gate stay flush
-- and bare at the ground.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

type Rgb = Lib.Rgb

local UP, UNDER = Layout.UP, Layout.UNDER

type Family = {
	walls: { Rgb },
	glass: Rgb,
	lower: Rgb, -- behind the shop fronts
	trim: Rgb,
	storey: number,
	spandrel: number, -- height of the floor band
	pier: number, -- distance between piers
	thick: number, -- width of a pier
}

local FAMILY: { [string]: Family } = {
	pale = {
		walls = { { 220, 214, 200 }, { 204, 206, 204 }, { 226, 218, 198 } },
		glass = { 62, 90, 106 },
		lower = { 70, 74, 84 },
		trim = { 240, 236, 228 },
		storey = 9,
		spandrel = 3,
		pier = 14,
		thick = 2.2,
	},
	warm = {
		walls = { { 190, 128, 94 }, { 202, 156, 110 }, { 172, 108, 88 } },
		glass = { 72, 76, 84 },
		lower = { 84, 68, 62 },
		trim = { 232, 214, 188 },
		storey = 10,
		spandrel = 4,
		pier = 18,
		thick = 3.6,
	},
	glass = {
		walls = { { 176, 190, 198 }, { 154, 180, 186 }, { 192, 196, 206 } },
		glass = { 66, 118, 140 },
		lower = { 58, 72, 84 },
		trim = { 64, 72, 84 },
		storey = 8,
		spandrel = 1.2,
		pier = 10.5,
		thick = 0.6,
	},
}

local AWNINGS: { Rgb } =
	{ { 214, 120, 84 }, { 236, 228, 206 }, { 84, 140, 128 }, { 216, 176, 92 }, { 90, 112, 140 } }
local GOODS: { Rgb } = { { 250, 214, 148 }, { 255, 232, 190 }, { 170, 224, 222 }, { 244, 186, 140 } }
local LIT: { Rgb } = { { 252, 214, 140 }, { 244, 232, 196 }, { 226, 176, 118 } }

return function(k: Kit.Kit)
	local box = k.box
	local V = k.V

	-- Where players come close: round the plaza and round the two upper objectives.
	local function nearPlay(x: number, z: number): boolean
		return Layout.radius(x, z) < 290 or Layout.court(x, z) < 120
	end

	-- Is this spot just outside a face covered by a neighbour or a tower?
	local function covered(x: number, z: number, own: any): boolean
		for _, other in Layout.blocks do
			if other ~= own and other.top > UP and Layout.inside(other.box, x, z, 0) then
				return true
			end
		end
		for _, t in Layout.towers do
			if Layout.inside(t.box, x, z, 0) then
				return true
			end
		end
		-- The walls of the two bases.
		if math.abs(x) < 72 and math.abs(z) > 370 then
			return true
		end
		return false
	end

	local screens = 0
	local function screen(face: Lib.Face, a: number, y: number, wide: number, high: number, seed: number)
		screens += 1
		face.box(
			"UpperBlocks",
			"screen frame",
			a - 0.8,
			a + wide + 0.8,
			y - 0.8,
			y + high + 0.8,
			0.2,
			1,
			Lib.STEEL,
			Lib.METAL
		)
		local x, z = face.point(a + wide / 2, 1.3)
		local group = k.mover(
			"screen",
			k.CF.new(x, y + high / 2, z),
			{ { "pictures", Seconds = 6 + seed % 4 * 2 } },
			{ range = 500, phase = seed * 1.7 }
		)
		local alongZ = face.way[1] ~= 0
		local size = if alongZ then { 0.4, high, wide } else { wide, high, 0.4 }
		local p = k.part(
			group,
			"screen",
			size,
			k.CF.new(x, y + high / 2, z),
			{ 30, 40, 52 },
			{ material = "SmoothPlastic", solid = false, shadow = false }
		)
		local gui = k.effect(p, "SurfaceGui", {
			Face = k.r.Enum.NormalId[Layout.FACE[face.name]],
			CanvasSize = k.r.Vector2.new(320, math.floor(320 * high / wide)),
			LightInfluence = 0.25,
			Brightness = 1.2,
		})
		-- Abstract pictures of our own: a sun over bands, a run of bars, nested squares.
		local function frame(
			parent: any,
			x0: number,
			y0: number,
			w: number,
			h: number,
			rgb: Rgb,
			round: number?
		)
			local f = k.effect(parent, "Frame", {
				Position = k.r.UDim2.fromScale(x0, y0),
				Size = k.r.UDim2.fromScale(w, h),
				BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
				BorderSizePixel = 0,
			})
			if round then
				k.effect(f, "UICorner", { CornerRadius = k.r.UDim.new(round, 0) })
			end
			return f
		end
		local schemes: { { Rgb } } = {
			{ { 24, 70, 96 }, { 255, 190, 96 }, { 90, 214, 216 } },
			{ { 120, 52, 44 }, { 250, 226, 184 }, { 240, 140, 86 } },
			{ { 30, 84, 66 }, { 214, 240, 160 }, { 96, 200, 170 } },
		}
		for n = 1, 3 do
			local c = schemes[(seed + n) % 3 + 1]
			local picture = frame(gui, 0, 0, 1, 1, c[1])
			picture.Name = `Picture {n}`
			picture.Visible = n == 1
			if n == 1 then
				frame(picture, 0.34, 0.12, 0.32, 0.42, c[2], 0.5)
				for i = 0, 2 do
					frame(picture, 0.08 + i * 0.06, 0.62 + i * 0.1, 0.84 - i * 0.12, 0.05, c[3])
				end
			elseif n == 2 then
				for i = 0, 5 do
					local h = 0.2 + Lib.noise(seed, i) * 0.55
					frame(picture, 0.1 + i * 0.14, 0.86 - h, 0.09, h, if i % 2 == 0 then c[2] else c[3], 0.15)
				end
			else
				for i = 0, 3 do
					frame(
						picture,
						0.14 + i * 0.09,
						0.12 + i * 0.09,
						0.72 - i * 0.18,
						0.76 - i * 0.18,
						if i % 2 == 0 then c[2] else c[1],
						0.12
					)
				end
				frame(picture, 0.45, 0.43, 0.1, 0.14, c[3], 0.3)
			end
		end
	end

	-- What is seen through a shop window, drawn on its pane: glazing bars, shelves with goods and a dim back.
	local function glaze(pane: any, face: Lib.Face, seed: number)
		if not pane then
			return
		end
		local wide = if face.way[1] ~= 0 then pane.Size.Z else pane.Size.X
		local high = pane.Size.Y
		local gui = k.effect(pane, "SurfaceGui", {
			Face = k.r.Enum.NormalId[Layout.FACE[face.name]],
			CanvasSize = k.r.Vector2.new(math.floor(wide * 20), math.floor(high * 20)),
			LightInfluence = 0.55,
			MaxDistance = 260,
		})
		local function frame(x: number, y: number, w: number, h: number, rgb: Rgb, clear: number?)
			k.effect(gui, "Frame", {
				Position = k.r.UDim2.fromScale(x, y),
				Size = k.r.UDim2.fromScale(w, h),
				BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
				BackgroundTransparency = clear or 0,
				BorderSizePixel = 0,
			})
		end
		local dark: Rgb = { 46, 52, 62 }
		-- Shade under the head and on the floor inside.
		frame(0, 0, 1, 0.16, { 90, 70, 56 }, 0.45)
		frame(0, 0.86, 1, 0.14, { 90, 70, 56 }, 0.3)
		for row = 0, 1 do
			local y = 0.46 + row * 0.24
			frame(0.04, y, 0.92, 0.022, dark, 0.2)
			for n = 0, 6 do
				local roll = Lib.noise(seed + n * 3, row)
				if roll > 0.3 then
					local h = 0.05 + roll * 0.13
					frame(
						0.07 + n * 0.13,
						y - h,
						0.055 + roll * 0.035,
						h,
						AWNINGS[(seed + n + row) % #AWNINGS + 1]
					)
				end
			end
		end
		local panes = math.max(2, math.floor(wide / 3.6 + 0.5))
		for n = 0, panes do
			frame(n / panes * 0.975, 0, 0.025, 1, dark)
		end
		frame(0, 0.2, 1, 0.035, dark)
		frame(0, 0, 1, 0.035, dark)
		frame(0, 0.95, 1, 0.05, dark)
		-- A slant of sky on the glass.
		frame(0.08, 0.04, 0.07, 0.15, { 226, 244, 255 }, 0.55)
		frame(0.17, 0.04, 0.03, 0.15, { 226, 244, 255 }, 0.65)
	end

	-- A small shop sign: a dark board with three strokes of its own.
	local function sign(face: Lib.Face, a: number, y: number, seed: number)
		local rgb = ({ { 40, 150, 160 }, { 190, 110, 50 }, { 170, 70, 60 }, { 90, 150, 90 } })[seed % 4 + 1]
		if not face.box("UpperShops", "sign", a - 3, a + 3, y, y + 2.2, 0.35, 0.7, Lib.STEEL, Lib.DECOR) then
			return
		end
		for i = 0, 0 do
			local w = 1 + Lib.noise(seed, i) * 2.6
			local from = a - 2.5 + Lib.noise(seed, i + 7) * (5 - w)
			face.box(
				"UpperShops",
				"stroke",
				from,
				from + w,
				y + 0.4 + i * 0.9,
				y + 0.9 + i * 0.9,
				0.7,
				0.85,
				rgb,
				Lib.GLOW
			)
		end
	end

	local vents = 0
	for index, b in Layout.blocks do
		if b.top <= UP then
			continue
		end
		-- The south half is the north half turned, and comes right after it in the list.
		local twin = (index - 1) % 2
		local i = (index + 1) // 2
		local family = FAMILY[b.look]
		local wall = family.walls[(i + twin) % 3 + 1]
		local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
		local high = b.top - UP
		local ground = math.min(13.4 + i % 3 * 0.3, high - 4)
		local roof = b.top - 3
		local nearX = math.clamp(if (x0 + x1) > 0 then 384 else -384, x0, x1)
		local remote = (
			math.min(math.abs(x0), math.abs(x1)) >= 334 or math.min(math.abs(z0), math.abs(z1)) >= 440
		) and not nearPlay(nearX, math.clamp(0, z0, z1))
		local faces = Lib.faces(k, b.box)
		-- A few hundredths per building, so that neighbours never share a plane.
		local j = (index * 0.0277) % 0.37

		local open: { [string]: boolean } = {} -- seen from outside
		local recess: { [string]: number } = {}
		for _, f in faces do
			local seen, hidden = 0, 0
			for n = 0, 8 do
				local px, pz = f.point(f.from + 1 + (f.to - f.from - 2) * n / 8, 1)
				if covered(px, pz, b) then
					hidden += 1
				else
					seen += 1
				end
			end
			open[f.name] = seen > 0 and math.abs(f.at) <= 436
			local busy = Layout.busy[f.name .. "/" .. f.at]
			recess[f.name] = if open[f.name]
					and hidden == 0
					and not busy
					and not remote
					and ground > 9
				then 1.6
				else 0
		end

		-- The solid body: shop floor, then a glass core behind the storeys.
		box(
			"UpperBlocks",
			b.name,
			x0 + recess["-x"],
			UNDER,
			z0 + recess["-z"],
			x1 - recess["+x"],
			UP + ground - 2.2 - j,
			z1 - recess["+z"],
			if recess["+x"] + recess["-x"] + recess["+z"] + recess["-z"] > 0 then family.lower else wall,
			{}
		)
		box(
			"UpperBlocks",
			b.name .. " core",
			x0 + 0.8,
			UP + ground,
			z0 + 0.8,
			x1 - 0.8,
			roof,
			z1 - 0.8,
			family.glass,
			{ material = "Glass" }
		)
		-- The band over the shops, then one floor band per storey.
		-- It stands out a little, but is flush on a face with a wall run or a gate.
		local function lip(face: string, at: number): number
			return if Layout.busy[face .. "/" .. at] then 0 else 0.3
		end
		box(
			"UpperBlocks",
			"fascia",
			x0 - lip("-x", x0),
			UP + ground - 2.2 - j,
			z0 - lip("-z", z0),
			x1 + lip("+x", x1),
			UP + ground + 0.4 + j,
			z1 + lip("+z", z1),
			family.trim
		)
		local storeys: { number } = {}
		local y = UP + ground + 0.4 + j
		while y + family.storey * 0.7 < roof do
			table.insert(storeys, y)
			local top = math.min(y + family.storey, roof)
			if top < roof then
				box(
					"UpperBlocks",
					"floor band",
					x0,
					top - family.spandrel,
					z0,
					x1,
					top,
					z1,
					wall,
					{ shadow = not remote }
				)
			end
			y += family.storey
		end

		-- Corners.
		for n, c in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } } do
			local s = (if b.look == "glass" then 1.4 else 2.6) + j
			local sx, sz = if c[1] == x0 then 1 else -1, if c[2] == z0 then 1 else -1
			local cx0, cz0 = c[1] - sx * (0.55 + j), c[2] - sz * (0.55 + j)
			local cx1, cz1 = c[1] + sx * s, c[2] + sz * s
			local x2, x3, z2, z3 =
				math.min(cx0, cx1), math.max(cx0, cx1), math.min(cz0, cz1), math.max(cz0, cz1)
			local foot = if Lib.clear(x2, UP, z2, x3, UP + 18, z3) then UP - 0.1 - j else UP + 18 + j
			if math.abs(c[1]) < 436 and foot < roof then
				box("UpperBlocks", "corner", x2, foot, z2, x3, roof + 0.02 * n + j, z3, family.trim)
			end
		end

		for n, f in faces do
			if not open[f.name] then
				continue
			end
			local length = f.to - f.from
			local bays = math.max(1, math.floor(length / family.pier + 0.5))
			local bay = length / bays
			-- Piers and, on some bays, a deeper frame: two calm bays for each busy one.
			for p = 1, if math.abs(f.at) < 330
					or math.abs(f.at) == 436
					or f.at == -334
					or f.at == -84
				then bays - 1
				else 0 do
				local a = f.from + p * bay
				local px, pz = f.point(a, 1)
				if not covered(px, pz, b) then
					local t = family.thick / 2
					f.box(
						"UpperBlocks",
						"pier",
						a - t,
						a + t,
						UP + ground + 0.4,
						roof - 0.1 - j,
						-0.8,
						0.45,
						if b.look == "warm" then wall else family.trim,
						{ shadow = not remote }
					)
				end
			end
			if remote then
				continue
			end
			for p = 0, bays - 1 do
				local a0, a1 = f.from + p * bay + family.thick / 2, f.from + (p + 1) * bay - family.thick / 2
				local mx, mz = f.point((a0 + a1) / 2, 1)
				if covered(mx, mz, b) or a1 - a0 < 2 then
					continue
				end
				for s, sy in storeys do
					local roll = Lib.noise(index * 31 + p, s * 7 + n)
					if sy + family.storey > roof + 0.5 then
						continue
					end
					if roll < 0.052 then
						-- A lit window, or a blind pulled half down.
						local c = LIT[math.floor(roll * 1000) % 3 + 1]
						f.box(
							"UpperWindows",
							"window",
							a0 + 0.4,
							a1 - 0.4,
							sy + 1 + j + n * 0.027,
							sy + family.storey - family.spandrel - 0.6,
							-0.8,
							-0.65,
							c,
							{ material = "SmoothPlastic", solid = false, shadow = false }
						)
					elseif b.look == "warm" and s % 2 == 1 and p % 3 == 1 then
						-- A balcony with a planter.
						if
							f.box(
								"UpperBlocks",
								"balcony",
								a0 + 0.3 + j,
								a1 - 0.3 - j,
								sy - 0.37,
								sy + 0.33 + j / 3,
								-0.04 - j / 4,
								2,
								family.trim,
								Lib.SOFT
							)
						then
							f.box(
								"UpperBlocks",
								"balcony rail",
								a0 + 0.3,
								a1 - 0.3,
								sy + 2.6,
								sy + 2.9,
								1.7,
								2,
								Lib.STEEL,
								Lib.METAL
							)
							f.box(
								"UpperBlocks",
								"balcony glass",
								a0 + 0.52 + j,
								a1 - 0.52 - j,
								sy + 0.3,
								sy + 2.6,
								1.75,
								1.9,
								{ 150, 186, 196 },
								{ material = "Glass", clear = 0.55, solid = false, shadow = false }
							)
							f.box(
								"UpperGreen",
								"balcony plant",
								a0 + 0.8,
								a0 + 0.8 + (a1 - a0) * (0.3 + roll * 0.4),
								sy + 0.3,
								sy + 1.4 + roll,
								0.3,
								1.5,
								if s % 4 == 1 then Lib.LEAF else Lib.LEAF2,
								{ material = "Grass", solid = false }
							)
						end
					elseif b.look == "pale" and roll > 0.9 then
						f.box(
							"UpperBlocks",
							"sun shade",
							a0 + 0.04 + j,
							a1 - 0.04 - j,
							sy + family.storey - family.spandrel - 0.5,
							sy + family.storey - family.spandrel,
							0,
							1.5,
							Lib.STEEL,
							Lib.METAL
						)
					end
				end
			end
			local played = false
			for _, a in { f.from + 2, math.clamp(if f.at == -84 then -384 else 0, f.from, f.to), f.to - 2 } do
				played = played or nearPlay(f.point(a, 2))
			end
			-- A hanging garden climbs one bay of every third face.
			if
				(i + n) % 3 == 0
				and b.look ~= "warm"
				and b.name ~= "Office south"
				and b.name ~= "Exchange"
				and b.name ~= "Court hall"
				and bays >= 3
				and #storeys >= 2
			then
				local a0 = f.from + bay * (1 + (i % (bays - 2))) + family.thick / 2
				local mx, mz = f.point(a0 + 2, 1)
				if not covered(mx, mz, b) then
					local gy = UP + ground + 0.4
					local part = 0
					while gy < roof - 4 do
						part += 1
						local tall = math.min(4 + Lib.noise(i, part) * 5, roof - 4 - gy)
						f.box(
							"UpperGreen",
							"wall garden",
							a0 + Lib.noise(part, n) + j,
							a0 + math.min(bay - 3, 5) + Lib.noise(n, part),
							gy,
							gy + tall,
							-0.023,
							0.55 + part % 2 * 0.3 + j,
							({ Lib.LEAF, Lib.LEAF2, Lib.LEAF3 })[part % 3 + 1],
							{ material = "Grass", solid = false, shadow = false }
						)
						gy += tall
					end
				end
			end
			if recess[f.name] > 0 and played then
				-- Shops: piers at the building line, windows set back between them, awnings and signs above.
				local shops = math.max(1, math.floor(length / 24 + 0.5))
				local each = length / shops
				for p = 0, shops do
					local a = f.from + p * each
					local t0 = if p == 0 then 0 else -1.1
					local t1 = if p == shops then 0 else 1.1
					local px, pz = f.point(a + (t0 + t1) / 2, 1)
					if not covered(px, pz, b) then
						f.box(
							"UpperShops",
							"shop pier",
							a + t0,
							a + t1,
							UP - 0.13 - j,
							UP + ground - 2.2 - j,
							-1.6,
							0,
							wall,
							{}
						)
					end
				end
				for p = 0, shops - 1 do
					local a0, a1 = f.from + p * each + 1.1, f.from + (p + 1) * each - 1.1
					local mx, mz = f.point((a0 + a1) / 2, 1)
					local seed = index * 13 + n * 5 + p
					if covered(mx, mz, b) or a1 - a0 < 5 then
						continue
					end
					local kind = seed % 4
					local goods = GOODS[seed % #GOODS + 1]
					local d = -1.6
					local function pane(name, p0, p1, y0, y1, depth, rgb, o: Kit.Options?): any
						return f.box("UpperShops", name, p0, p1, y0, y1, d, d + depth, rgb, o or Lib.DECOR)
					end
					-- One lit window with a door in it, and one thing that says what is sold.
					local away = math.abs(mx) > 300 and Layout.court(mx, mz) > 70 or math.abs(mz) > 390
					local door = a0 + (a1 - a0) * (if seed % 2 == 0 then 0.22 else 0.72)
					local window = pane(
						"window",
						a0 + 0.3,
						a1 - 0.3,
						UP + 1.2 + j + n * 0.023,
						UP + ground - 3 - j - n * 0.019,
						0.12,
						goods,
						{ material = "SmoothPlastic", solid = false, shadow = false }
					)
					glaze(window, f, seed)
					pane(
						"door",
						door - 1.8,
						door + 1.8,
						UP + 0.1,
						UP + 8,
						0.3,
						{ 56, 66, 80 },
						{ material = "Glass", solid = false, shadow = false }
					)
					if away then
						continue
					end
					local from = if seed % 2 == 0 then a0 + (a1 - a0) * 0.45 else a0 + 0.8
					local wide = (a1 - a0) * 0.45
					if kind == 0 then
						pane(
							"counter",
							from,
							from + wide,
							UP,
							UP + 3.4,
							1.3,
							Lib.TIMBER,
							{ material = "WoodPlanks", solid = false }
						)
					elseif kind == 1 then
						pane("shelf", from, from + wide, UP + 4, UP + 4.4, 0.8, Lib.STEEL, Lib.METAL)
						pane(
							"goods",
							from + 0.5,
							from + wide * 0.55,
							UP + 4.4,
							UP + 6.2,
							0.6,
							AWNINGS[seed % #AWNINGS + 1]
						)
					else
						pane(
							"display",
							from,
							from + wide * 0.4,
							UP + 1.36 + j,
							UP + 3 + Lib.noise(seed) * 3,
							0.7,
							AWNINGS[seed % #AWNINGS + 1]
						)
					end
					if kind ~= 2 then
						local colour = AWNINGS[(i + p // 2) % #AWNINGS + 1]
						local ax, az = f.point((a0 + a1) / 2, 0.2)
						local yaw = math.atan2(f.way[1], f.way[2])
						if
							Lib.clear(ax - a1 + a0, UP + 9, az - a1 + a0, ax + a1 - a0, UP + 11, az + a1 - a0)
						then
							-- The pivot's Z runs along the wall, so that sway lifts and drops the outer edge.
							local still = math.abs(ax) > 250 or math.abs(az) > 340
							local group = if still
								then "UpperShops"
								else k.mover(
									"awning",
									k.CF.new(ax, UP + 10.4, az) * k.CF.Angles(0, yaw + math.pi / 2, 0),
									{ { "sway", Degrees = 2.2, Seconds = 4.5 + seed % 5 * 0.4 } },
									{ range = 170, phase = seed * 0.9 }
								)
							local at = k.CF.new(
								V.new(ax, UP + 10, az),
								V.new(ax + f.way[1], UP + 9.4, az + f.way[2])
							)
							k.part(
								group,
								"awning",
								{ a1 - a0 - 0.4, 0.3, 2.8 },
								at * k.CF.new(0, 0, -1.3),
								colour,
								{ material = "SmoothPlastic", solid = false }
							)
						end
					end
					if seed % 3 == 0 then
						sign(f, (a0 + a1) / 2, UP + ground - 2, seed)
					end
				end
			elseif played and recess[f.name] == 0 and not Layout.busy[f.name .. "/" .. f.at] then
				-- No room to set this front back: flush windows with a thin head over them.
				local each = length / math.max(1, math.floor(length / 30 + 0.5))
				for p = 0, math.floor(length / each + 0.5) - 1 do
					local a0, a1 = f.from + p * each + 2.5, f.from + (p + 1) * each - 2.5
					local mx, mz = f.point((a0 + a1) / 2, 1)
					if not covered(mx, mz, b) and nearPlay(mx, mz) then
						local window = f.box(
							"UpperShops",
							"window",
							a0,
							a1,
							UP + 1.4 + j,
							UP + ground - 3.4 - j,
							0,
							0.16 + j / 8,
							GOODS[(index + p) % #GOODS + 1],
							{ material = "SmoothPlastic", solid = false, shadow = false }
						)
						glaze(window, f, index + p)
						f.box(
							"UpperShops",
							"head",
							a0 - 0.6,
							a1 + 0.6,
							UP + ground - 3.4 - j,
							UP + ground - 2.8 - j,
							0,
							0.9,
							Lib.STEEL,
							Lib.METAL
						)
					end
				end
			elseif Layout.busy[f.name .. "/" .. f.at] then
				-- A clean wall with fine joints, above the run.
				f.box(
					"UpperBlocks",
					"joint",
					f.from + 2,
					f.to - 2,
					UP + ground - 2.6,
					UP + ground - 2.35,
					0,
					0.15,
					Lib.PLINTH,
					Lib.DECOR
				)
			end
		end

		-- The roof.
		box(
			"UpperRoofs",
			"roof deck",
			x0 + 1.2 + j,
			roof + 1.6,
			z0 + 1.2 + j,
			x1 - 1.2 - j,
			roof + 1.85 + j,
			z1 - 1.2 - j,
			({ { 112, 116, 122 }, { 140, 130, 118 }, { 96, 108, 116 } })[i % 3 + 1],
			{ solid = false, shadow = false }
		)
		-- Flush where a low roof would put it into the band of a wall run or a gate.
		local function eave(face: string, at: number): number
			return if roof < UP + 18 and Layout.busy[face .. "/" .. at] then 0 else 1 + i % 3 * 0.25 + j
		end
		box(
			"UpperBlocks",
			"cornice",
			x0 - eave("-x", x0),
			roof,
			z0 - eave("-z", z0),
			x1 + eave("+x", x1),
			roof + 1.6,
			z1 + eave("+z", z1),
			family.trim,
			{ shadow = true }
		)
		if math.abs((x0 + x1) / 2) < 440 then
			local w, d = x1 - x0, z1 - z0
			local deck = roof + 1.6
			local kind = (i + twin) % 4
			local inset = math.min(w, d) * 0.18 + 2
			if kind == 0 then
				box(
					"UpperRoofs",
					"penthouse",
					x0 + inset,
					deck,
					z0 + inset,
					x1 - inset,
					deck + 6,
					z1 - inset,
					family.glass,
					{ material = "Glass" }
				)
				box(
					"UpperRoofs",
					"penthouse roof",
					x0 + inset - 1.5,
					deck + 6,
					z0 + inset - 1.5,
					x1 - inset + 1.5,
					deck + 7.2,
					z1 - inset + 1.5,
					({ { 92, 100, 112 }, { 146, 118, 100 }, { 84, 112, 112 } })[i % 3 + 1]
				)
			elseif kind == 1 then
				-- Roof garden.
				for g = 0, 2 do
					local gx = x0 + 3 + g * (w - 10) / 2
					box(
						"UpperRoofs",
						"roof bed",
						gx,
						deck,
						z0 + 3,
						gx + 4,
						deck + 1.2,
						z1 - 3 - g * 3,
						Lib.PLINTH,
						Lib.SOFT
					)
					box(
						"UpperGreen",
						"roof shrubs",
						gx + 0.4,
						deck + 1.2,
						z0 + 3.4,
						gx + 3.6,
						deck + 2.8 + g * 0.6,
						z1 - 3.4 - g * 3,
						if g == 1 then Lib.LEAF2 else Lib.LEAF,
						{ material = "Grass", solid = false }
					)
				end
			elseif kind == 2 then
				box("UpperRoofs", "step", x0 + 2, deck, z0 + 2, x0 + w * 0.6, deck + 8, z1 - 2, wall)
				box(
					"UpperRoofs",
					"step cap",
					x0 + 1,
					deck + 8,
					z0 + 1,
					x0 + w * 0.6 + 1,
					deck + 9,
					z1 - 1,
					family.trim
				)
				box(
					"UpperRoofs",
					"step glass",
					x0 + 1.7,
					deck + 3,
					z0 + 4,
					x0 + 2,
					deck + 5.5,
					z1 - 4,
					family.glass,
					{ material = "Glass", solid = false }
				)
			else
				box(
					"UpperRoofs",
					"solar rail",
					x0 + 4,
					deck,
					(z0 + z1) / 2 - 0.6,
					x1 - 4,
					deck + 1.9,
					(z0 + z1) / 2 + 0.6,
					Lib.STEEL,
					Lib.METAL
				)
				for s = 0, 4 do
					local sx = x0 + 4 + s * (w - 8) / 5
					k.part(
						"UpperRoofs",
						"solar leaf",
						{ math.max(2, (w - 8) / 5 - 2), 0.4, d * 0.6 },
						k.CF.new(sx + 2, deck + 2.2, (z0 + z1) / 2) * k.CF.Angles(0, 0, math.rad(24)),
						{ 44, 66, 108 },
						{ material = "Metal", solid = false }
					)
				end
			end
			-- Machines in one corner, an aerial in the other.
			local mx, mz = x1 - math.min(9, w * 0.3), z1 - math.min(9, d * 0.3)
			local lift = if kind == 0 then 7.2 else 0
			if kind ~= 0 then
				box(
					"UpperRoofs",
					"machine",
					mx,
					deck,
					mz,
					mx + 5,
					deck + 3.2,
					mz + 4,
					{ 150, 154, 160 },
					{ material = "Metal" }
				)
				if vents < 10 and math.abs(mx) < 300 and math.abs(mz) < 340 then
					vents += 1
					local mouth = box(
						"UpperRoofs",
						"vent",
						mx + 1.5,
						deck + 3.2,
						mz + 1,
						mx + 3.5,
						deck + 4,
						mz + 3,
						Lib.STEEL,
						Lib.METAL
					)
					k.effect(mouth, "ParticleEmitter", {
						Rate = 3,
						Lifetime = k.r.NumberRange.new(4, 6),
						Speed = k.r.NumberRange.new(2, 3),
						SpreadAngle = k.r.Vector2.new(10, 10),
						Size = k.r.NumberSequence.new(2, 7),
						Transparency = k.r.NumberSequence.new(0.6, 1),
						Color = k.r.ColorSequence.new(k.C.fromRGB(236, 238, 240)),
						LightInfluence = 1,
					})
				end
				box(
					"UpperRoofs",
					"duct",
					mx - 3.1 - j,
					deck,
					mz + 1.4,
					mx,
					deck + 1.4,
					mz + 2.8,
					{ 120, 126, 134 },
					Lib.METAL
				)
			end
			if i % 2 == 0 then
				local tall = 8 + i % 5 * 3
				box(
					"UpperRoofs",
					"aerial",
					x0 + inset + 1,
					deck + lift,
					z0 + inset + 1,
					x0 + inset + 1.5,
					deck + lift + tall,
					z0 + inset + 1.5,
					Lib.STEEL,
					Lib.METAL
				)
				box(
					"UpperRoofs",
					"aerial lamp",
					x0 + inset + 0.8,
					deck + lift + tall,
					z0 + inset + 0.8,
					x0 + inset + 1.7,
					deck + lift + tall + 0.9,
					z0 + inset + 1.7,
					{ 190, 80, 40 },
					Lib.GLOW
				)
			end
		end

		-- Big screens on the faces that look at the middle, on a few buildings.
		if
			(
				b.name == "Office south"
				or b.name == "Exchange"
				or b.name == "West row south"
				or b.name == "Court hall"
			) and high > 26
		then
			local f = faces[if (x0 + x1) > 0 then 2 else 1]
			if b.name == "Exchange" then
				f = faces[if (z0 + z1) > 0 then 4 else 3]
			end
			if open[f.name] then
				local wide = math.min(24, f.to - f.from - 8)
				screen(
					f,
					(f.from + f.to - wide) / 2,
					UP + ground + 3,
					wide,
					math.min(14, high - ground - 8),
					index
				)
			end
		end

		-- A glass lift outside two buildings on each side.
		if b.name == "Office north" or b.name == "Hotel" then
			local f = faces[if (x0 + x1) > 0 then 2 else 1]
			local a = f.from + 8 + i % 3
			if open[f.name] then
				for _, side in { -3, 2.6 } do
					f.box(
						"UpperBlocks",
						"lift guide",
						a + side,
						a + side + 0.4,
						UP + 18,
						roof,
						0,
						2.6,
						Lib.STEEL,
						Lib.METAL
					)
				end
				local px, pz = f.point(a, 1.6)
				local group = k.mover(
					"glass lift",
					k.CF.new(px, UP + 19, pz),
					{ { "lift", Studs = roof - UP - 26, Seconds = 9 + index % 3, Wait = 3 } },
					{ range = 450, phase = index * 3 }
				)
				local alongZ = f.way[1] ~= 0
				local function cab(name, up, h, deep, wide, rgb, o)
					local cf = k.CF.new(px, UP + 19 + up + h / 2, pz)
					k.part(group, name, if alongZ then { deep, h, wide } else { wide, h, deep }, cf, rgb, o)
				end
				cab("lift floor", 0, 0.6, 2.6, 5.2, Lib.EDGE, { solid = false })
				cab(
					"lift glass",
					0.6,
					5,
					2.4,
					5,
					{ 160, 210, 220 },
					{ material = "Glass", clear = 0.45, solid = false, shadow = false }
				)
				cab("lift roof", 5.6, 0.6, 2.6, 5.2, Lib.EDGE, { solid = false })
				cab("lift light", 5.3, 0.3, 1, 3, { 200, 170, 120 }, Lib.GLOW)
			end
		end
	end

	-- The front of each base: a canopy over the doors and two hanging banners.
	for _, s in { -1, 1 } do
		local z = s * 372
		local function b(name, x0, y0, z0, x1, y1, z1, rgb, o: Kit.Options?)
			box(
				"UpperBlocks",
				name,
				x0,
				y0,
				math.min(z - s * z0, z - s * z1),
				x1,
				y1,
				math.max(z - s * z0, z - s * z1),
				rgb,
				o
			)
		end
		for _, q in { -1, 1 } do
			local mid = q * 54
			b("base canopy", mid - 11, UP + 14.6, 0, mid + 11, UP + 15.6, 7, Lib.EDGE, Lib.SOFT)
			b("base canopy light", mid - 9, UP + 14.45, 5.6, mid + 9, UP + 14.6, 6, Lib.WARM_LINE, Lib.GLOW)
			for _, t in { -10, 9.4 } do
				b("canopy tie", mid + t, UP + 15.6, 0, mid + t + 0.6, UP + 19, 0.6, Lib.STEEL, Lib.METAL)
				k.part(
					"UpperBlocks",
					"canopy rod",
					{ 0.3, 0.3, 7.2 },
					k.CF.lookAt(
						V.new(mid + t + 0.3, UP + 18.6, z - s * 0.3),
						V.new(mid + t + 0.3, UP + 15.6, z - s * 6.4)
					),
					Lib.STEEL,
					Lib.METAL
				)
			end
		end
		for _, x in { -30, -10, 10, 30 } do
			b("base fin", x - 1, UP, 0, x + 1, UP + 21, 1, Lib.STEEL, Lib.SOFT)
		end
		for _, x in { -20, 20 } do
			b(
				"banner",
				x - 5,
				UP + 6,
				0,
				x + 5,
				UP + 19,
				0.3,
				{ 232, 226, 208 },
				{ material = "Fabric", solid = false }
			)
			b("banner mark", x - 2.5, UP + 12, 0.3, x + 2.5, UP + 17, 0.5, { 66, 92, 108 }, Lib.DECOR)
			b("banner mark", x - 0.8, UP + 13.7, 0.5, x + 0.8, UP + 15.3, 0.65, { 216, 160, 80 }, Lib.DECOR)
			b("banner bar", x - 2.5, UP + 9, 0.3, x + 2.5, UP + 10.2, 0.5, { 66, 92, 108 }, Lib.DECOR)
		end
	end
end
