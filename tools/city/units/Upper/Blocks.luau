--!strict
-- The buildings above the promenade, in three families. Each has a set-back ground floor with shops behind piers,
-- storeys with a glass core behind stone, and a roof of its own. Faces with a wall run or a portal gate stay flush
-- and bare at the ground.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Rooms = require("../Shops/Rooms")
local Shop = require("./Shop")
local Smooth = require("../../smooth")
local Tech = require("../../tech")

type Rgb = Lib.Rgb

local UP, UNDER = Layout.UP, Layout.UNDER
local DOOR_HIGH = 8.6 -- the top of a shop doorway above the pavement
local PLINTH: Rgb = { 96, 94, 100 }

type Family = {
	walls: { Rgb },
	glass: Rgb,
	trim: Rgb,
	storey: number,
	spandrel: number, -- height of the floor band
	pier: number, -- distance between piers
	thick: number, -- width of a pier
}

local FAMILY: { [string]: Family } = {
	pale = {
		walls = { { 220, 214, 200 }, { 204, 206, 204 }, { 226, 218, 198 } },
		glass = { 92, 134, 156 },
		trim = { 240, 236, 228 },
		storey = 9,
		spandrel = 3,
		pier = 14,
		thick = 2.2,
	},
	warm = {
		walls = { { 190, 128, 94 }, { 202, 156, 110 }, { 172, 108, 88 } },
		glass = { 112, 132, 142 },
		trim = { 232, 214, 188 },
		storey = 10,
		spandrel = 4,
		pier = 18,
		thick = 3.6,
	},
	glass = {
		walls = { { 176, 190, 198 }, { 154, 180, 186 }, { 192, 196, 206 } },
		glass = { 100, 158, 180 },
		trim = { 64, 72, 84 },
		storey = 8,
		spandrel = 1.2,
		pier = 10.5,
		thick = 0.6,
	},
}

local AWNINGS: { Rgb } =
	{ { 188, 86, 74 }, { 240, 232, 210 }, { 62, 128, 112 }, { 214, 166, 60 }, { 122, 146, 92 } }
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
			0,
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
		local kind = seed % 4
		-- Shade under the head and on the floor inside.
		frame(0, 0, 1, 0.16, { 90, 70, 56 }, 0.45)
		frame(0, 0.86, 1, 0.14, { 90, 70, 56 }, 0.3)
		local function colour(n: number): Rgb
			return AWNINGS[(seed + n) % #AWNINGS + 1]
		end
		if kind == 0 then
			-- Shelves with goods.
			for row = 0, 1 do
				local y = 0.46 + row * 0.24
				frame(0.04, y, 0.92, 0.022, dark, 0.2)
				for n = 0, 6 do
					local roll = Lib.noise(seed + n * 3, row)
					if roll > 0.3 then
						local h = 0.05 + roll * 0.13
						frame(0.07 + n * 0.13, y - h, 0.055 + roll * 0.035, h, colour(n + row))
					end
				end
			end
		elseif kind == 1 then
			-- Clothes on a rail.
			frame(0.06, 0.3, 0.88, 0.022, dark)
			for n = 0, 7 do
				local x = 0.08 + n * 0.11
				frame(x + 0.028, 0.32, 0.015, 0.06, dark)
				frame(x, 0.37, 0.07, 0.24 + Lib.noise(seed, n) * 0.26, colour(n))
			end
			frame(0.1, 0.8, 0.8, 0.06, { 236, 228, 214 })
		elseif kind == 2 then
			-- A counter under hanging lamps.
			for n = 0, 3 do
				local x = 0.14 + n * 0.23
				frame(x + 0.025, 0.04, 0.008, 0.2, dark)
				frame(x, 0.24, 0.06, 0.09, { 255, 208, 132 })
			end
			frame(0.05, 0.62, 0.9, 0.05, { 236, 228, 210 })
			frame(0.07, 0.67, 0.86, 0.22, { 122, 78, 56 })
			for n = 0, 4 do
				frame(0.13 + n * 0.17, 0.52, 0.04, 0.1, colour(n))
			end
		else
			-- A wall of screens.
			local panels: { Rgb } = { { 52, 138, 162 }, { 66, 100, 170 }, { 70, 148, 120 } }
			for n = 0, 5 do
				local x, y = 0.07 + n % 3 * 0.3, 0.26 + n // 3 * 0.29
				frame(x, y, 0.26, 0.24, dark)
				frame(x + 0.014, y + 0.02, 0.232, 0.2, panels[(seed + n) % 3 + 1])
				frame(x + 0.04, y + 0.15, 0.12, 0.025, { 214, 238, 244 }, 0.2)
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

	local function paint(body: any, face: Lib.Face, high: number)
		local wide = face.to - face.from
		local tall = UP + high - UNDER
		local gui = k.effect(body, "SurfaceGui", {
			Face = k.r.Enum.NormalId[Layout.FACE[face.name]],
			CanvasSize = k.r.Vector2.new(math.floor(wide * 8), math.floor(tall * 8)),
			LightInfluence = 1,
			MaxDistance = 400,
		})
		-- y is counted up from the promenade floor.
		local function band(a: number, y: number, w: number, h: number, rgb: Rgb)
			k.effect(gui, "Frame", {
				Position = k.r.UDim2.fromScale(a / wide, (high - y - h) / tall),
				Size = k.r.UDim2.fromScale(w / wide, h / tall),
				BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
				BorderSizePixel = 0,
			})
		end
		band(0, 0, wide, 5.4, { 164, 152, 136 })
		band(0, 0, wide, 1.2, { 108, 100, 92 })
		band(0, 3, wide, 0.2, { 134, 124, 110 })
		band(0, 5.4, wide, 0.35, { 236, 228, 210 })
		local bays = math.max(1, math.floor(wide / 12 + 0.5))
		local bay = wide / bays
		for n = 0, bays - 1 do
			band(n * bay + 1.4, 6.6, bay - 2.8, high - 7.6, { 70, 108, 128 })
			band(n * bay + 1.4, 6.6 + (high - 7.6) * 0.62, bay - 2.8, 0.3, { 52, 58, 70 })
			band(n * bay + bay / 2 - 0.15, 6.6, 0.3, high - 7.6, { 52, 58, 70 })
			band(n * bay + 2, 7.2, bay - 4, 0.9, { 246, 208, 140 })
			band(n * bay, 0, 0.3, 5.4, { 120, 110, 98 })
		end
	end

	-- What each building is, and which of its ground-floor shops get a room. Every room of the level is decided before
	-- any body is made: the boxes of neighbours may overlap, and each body has to leave all the rooms open.
	type Segment = { face: any, a0: number, a1: number, seed: number, turn: number, room: Rooms.Room? }
	type Plan = {
		open: { [string]: boolean }, -- seen from outside
		recess: { [string]: number },
		remote: boolean,
		ground: number,
		faces: any,
		site: Rooms.Site,
		segments: { Segment },
	}
	-- The pillar on each corner of a building: how far it reaches in along both walls.
	local function corner(b: any, index: number): number
		return (if b.look == "glass" then 1.4 else 2.6) + (index * 0.0277) % 0.37
	end
	local plans: { [number]: Plan } = {}
	local taken: { Rooms.Room } = {}
	local avoid: { Rooms.Rect } = {}
	for _, w in Layout.wells do
		table.insert(avoid, w)
	end
	for _, t in Layout.towers do
		table.insert(avoid, t.box)
	end
	-- No room reaches past the edge of the map.
	for _, x in { -1, 1 } do
		table.insert(avoid, { math.min(x * 437, x * 600), -600, math.max(x * 437, x * 600), 600 })
		table.insert(avoid, { -600, math.min(x * 477, x * 600), 600, math.max(x * 477, x * 600) })
	end
	-- Rooms and passages keep clear of the pillars, of every building.
	for index, b in Layout.blocks do
		if b.top > UP then
			local s, q = corner(b, index), b.box
			for _, x in { q[1], q[3] - s } do
				for _, z in { q[2], q[4] - s } do
					table.insert(avoid, { x, z, x + s, z + s })
				end
			end
		end
	end
	local turn = 0
	for index, b in Layout.blocks do
		if b.top <= UP then
			continue
		end
		local i = (index + 1) // 2
		local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
		local high = b.top - UP
		local ground = math.min(13.4 + i % 3 * 0.3, high - 4)
		local nearX = math.clamp(if (x0 + x1) > 0 then 384 else -384, x0, x1)
		local remote = (
			math.min(math.abs(x0), math.abs(x1)) >= 334 or math.min(math.abs(z0), math.abs(z1)) >= 440
		) and not nearPlay(nearX, math.clamp(0, z0, z1))
		local faces = Lib.faces(k, b.box)

		local open: { [string]: boolean } = {}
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

		local site: Rooms.Site = {
			box = b.box,
			rooms = {},
			free = function(x: number, z: number): boolean
				local kind = Layout.floorKind(x, z)
				return kind ~= nil
					and kind ~= "grate"
					and not covered(x, z, b)
					and not Layout.hit(Layout.wells, x, z, 1)
			end,
		}
		local segments: { Segment } = {}
		for n, f in faces do
			if not open[f.name] or recess[f.name] == 0 then
				continue
			end
			local length = f.to - f.from
			local shops = math.max(1, math.floor(length / 26 + 0.5))
			local each = length / shops
			for p = 0, shops - 1 do
				local edge = corner(b, index) + 0.3
				local a0 = f.from + p * each + (if p == 0 then edge else 1.1)
				local a1 = f.from + (p + 1) * each - (if p == shops - 1 then edge else 1.1)
				local mx, mz = f.point((a0 + a1) / 2, 1)
				if not covered(mx, mz, b) and a1 - a0 >= 6 then
					turn += 1
					-- The doorway needs its height under the fascia.
					local room = if ground - 2.2 >= DOOR_HIGH + 0.6
						then Rooms.fit(site, { face = f.name, at = f.at }, a0, a1, taken, avoid)
						else nil
					table.insert(segments, {
						face = f,
						a0 = a0,
						a1 = a1,
						seed = index * 13 + n * 5 + p,
						turn = turn,
						room = room,
					})
				end
			end
		end
		-- No back door comes out through what stands on a wall: a window on a flat face, a shutter, a pier's foot.
		local dressed = table.clone(avoid)
		for _, f in faces do
			local front = { face = f.name, at = f.at }
			if open[f.name] and recess[f.name] == 0 then
				table.insert(dressed, Rooms.rect(front, f.from, f.to, -1, 0))
			elseif open[f.name] then
				local length = f.to - f.from
				local shops = math.max(1, math.floor(length / 26 + 0.5))
				for p = 0, shops do
					local a = f.from + p * length / shops
					table.insert(dressed, Rooms.rect(front, a - 1.3, a + 1.3, -1, 0))
				end
			end
		end
		for _, segment in segments do
			local front = { face = segment.face.name, at = segment.face.at }
			local room = segment.room
			if not room then
				table.insert(dressed, Rooms.rect(front, segment.a0 - 0.3, segment.a1 + 0.3, -1, 0))
			else
				for _, rest in { { segment.a0, room.a0 - 0.4 }, { room.a1 + 0.4, segment.a1 } } do
					if rest[2] - rest[1] >= 3 then
						table.insert(dressed, Rooms.rect(front, rest[1] - 0.3, rest[2] + 0.3, -1, 0))
					end
				end
			end
		end
		Rooms.connect(site, taken, dressed)
		-- A room with only its own front would be a trap: it stays shut.
		for _, segment in segments do
			local room = segment.room
			if room and not room.exit then
				table.remove(site.rooms, table.find(site.rooms, room) :: number)
				table.remove(taken, table.find(taken, room) :: number)
				segment.room = nil
			end
		end
		plans[index] = {
			open = open,
			recess = recess,
			remote = remote,
			ground = ground,
			faces = faces,
			site = site,
			segments = segments,
		}
	end
	local holes: { Rooms.Rect } = {}
	for _, room in taken do
		table.insert(holes, room.rect)
		for _, p in room.passages do
			table.insert(holes, p)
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
		local plan = plans[index]
		local open, recess, remote, ground, faces =
			plan.open, plan.recess, plan.remote, plan.ground, plan.faces
		local high = b.top - UP
		local roof = b.top - 3
		-- A few hundredths per building, so that neighbours never share a plane.
		local j = (index * 0.0277) % 0.37

		-- The solid body, then a glass core behind the storeys. Where rooms reach in, the body is split at the pavement:
		-- whole below, and round the rooms above. A wall that carries paint stays one part.
		local top = UP + ground - 2.2 - j
		local function solid(r: Rooms.Rect, y0: number, y1: number): any
			return box("UpperBlocks", b.name, r[1], y0, r[2], r[3], y1, r[4], wall, {})
		end
		local mine: { Rooms.Rect } = {}
		for _, h in holes do
			if h[1] < x1 and h[3] > x0 and h[2] < z1 and h[4] > z0 then
				table.insert(mine, h)
			end
		end
		local painted: { any } = {}
		for _, f in faces do
			if open[f.name] and not remote and Layout.busy[f.name .. "/" .. f.at] then
				table.insert(painted, f)
			end
		end
		if #mine == 0 then
			local body = solid(b.box, UNDER, top)
			for _, f in painted do
				paint(body, f, ground - 2.2 - j)
			end
		else
			solid(b.box, UNDER, UP - 0.2)
			-- Faces with a wall run or a gate stay flat: their relief is painted on.
			local whole: { Rooms.Rect } = {}
			for _, f in painted do
				local r = { x0, z0, x1, z1 }
				if f.name == "-x" then
					r[3] = x0 + 2
				elseif f.name == "+x" then
					r[1] = x1 - 2
				elseif f.name == "-z" then
					r[4] = z0 + 2
				else
					r[2] = z1 - 2
				end
				local parts = Rooms.carve(r, whole)
				for _, part in parts do
					paint(solid(part, UP - 0.2, top), f, ground - 2.2 - j)
				end
				table.insert(whole, r)
			end
			for _, h in mine do
				table.insert(whole, h)
			end
			for _, r in Rooms.carve(b.box, whole) do
				solid(r, UP - 0.2, top)
			end
		end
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
			return if Layout.busy[face .. "/" .. at] or Smooth.face(face, at) then 0 else 0.3
		end
		box(
			"UpperBlocks",
			"fascia",
			x0 - lip("-x", x0),
			UP + ground - 2.2 - j,
			z0 - lip("-z", z0),
			x1 + lip("+x", x1),
			-- West edge and the West row south of it overlap by their lips; 0.01 apart is still one plane.
			UP + ground + 0.4 + j + (if b.name == "West edge" then 0.04 else 0),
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
			local s = corner(b, index)
			local sx, sz = if c[1] == x0 then 1 else -1, if c[2] == z0 then 1 else -1
			-- On a smooth side the pillar lies a hair inside the wall.
			local outX = if Smooth.face(if sx > 0 then "-x" else "+x", c[1]) then -0.02 else 0.55 + j
			local outZ = if Smooth.face(if sz > 0 then "-z" else "+z", c[2]) then -0.02 else 0.55 + j
			local cx0, cz0 = c[1] - sx * outX, c[2] - sz * outZ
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
			local smooth = Smooth.face(f.name, f.at)
			-- Piers and, on some bays, a deeper frame: two calm bays for each busy one.
			for p = 1, bays - 1 do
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
						if smooth then -0.035 else 0.45,
						if b.look == "warm" then wall else family.trim,
						{ shadow = not remote }
					)
				end
			end
			if remote then
				continue
			end
			-- Relief: a sill line under every storey and slim mullions on the glass, behind the floor bands.
			for s, sy in storeys do
				if sy + family.storey <= roof + 0.5 then
					f.box(
						"UpperBlocks",
						"sill",
						f.from + 0.6,
						f.to - 0.6,
						sy + 0.02 + n * 0.011,
						sy + 0.42 + n * 0.011,
						-0.5,
						if smooth then -0.07 else 0.24 + j / 9,
						if b.look == "glass" then { 206, 214, 218 } else family.trim,
						Lib.DECOR
					)
				end
			end
			if #storeys > 0 then
				for p = 0, bays - 1 do
					local a0 = f.from + p * bay + family.thick / 2
					local each = bay - family.thick
					local count = if each > 15 then 2 else 1
					for m = 1, count do
						local a = a0 + each * m / (count + 1)
						local mx, mz = f.point(a, 1)
						if not covered(mx, mz, b) then
							f.box(
								"UpperBlocks",
								"mullion",
								a - 0.2,
								a + 0.2,
								UP + ground + 0.2,
								roof - 0.15 - j,
								-0.82,
								-0.42 + j / 9,
								Lib.STEEL,
								Lib.DECOR
							)
						end
					end
				end
			end
			-- One bay that stands out over two storeys, where the face is wide enough.
			local oriel = -1
			if (i + n) % 2 == 0 and bays >= 3 and #storeys >= 3 and b.look ~= "glass" then
				local a0 = f.from + bay * (1 + (i + n) % (bays - 2)) + family.thick / 2 + 0.3
				local a1 = a0 + bay - family.thick - 0.6
				local y0, y1 = storeys[2] - 0.6, math.min(storeys[2] + family.storey * 2, roof - 1)
				local mx, mz = f.point((a0 + a1) / 2, 1)
				if not covered(mx, mz, b) and y1 > y0 + 6 then
					oriel = 1 + (i + n) % (bays - 2)
					f.box("UpperBlocks", "oriel floor", a0, a1, y0, y0 + 0.9, 0, 1.9, family.trim, Lib.SOFT)
					f.box("UpperBlocks", "oriel cap", a0, a1, y1 - 0.8, y1, 0, 1.9, family.trim, Lib.SOFT)
					f.box(
						"UpperBlocks",
						"oriel glass",
						a0 + 0.5,
						a1 - 0.5,
						y0 + 0.9,
						y1 - 0.8,
						0,
						1.45,
						{ 140, 196, 210 },
						{ material = "Glass", solid = false }
					)
					f.box(
						"UpperBlocks",
						"oriel rib",
						a0 + 0.1,
						a0 + 0.5,
						y0 + 0.9,
						y1 - 0.8,
						0,
						1.7,
						wall,
						Lib.SOFT
					)
					f.box(
						"UpperBlocks",
						"oriel rib",
						a1 - 0.5,
						a1 - 0.1,
						y0 + 0.9,
						y1 - 0.8,
						0,
						1.7,
						wall,
						Lib.SOFT
					)
				end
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
					if roll < 0.085 then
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
					elseif
						b.look == "warm"
						and s % 2 == 1
						and p % 3 == 1
						and not (smooth and sy < UP + Smooth.RUN)
					then
						-- A balcony with an air unit, a washing line or a small screen.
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
							local what, u = (s + p + n) % 3, a0 + 0.8 + roll * 6
							if what == 0 then
								f.box(
									"UpperGreen",
									"air unit",
									u,
									u + 1.8,
									sy + 0.3,
									sy + 1.9,
									0.3,
									1.3,
									Tech.CONCRETE,
									Lib.METAL
								)
								f.box(
									"UpperGreen",
									"air slot",
									u + 0.3,
									u + 1.5,
									sy + 0.6,
									sy + 1.6,
									1.3,
									1.5,
									Tech.DARK,
									Lib.DECOR
								)
							elseif what == 1 then
								-- The line hangs between two posts.
								for _, post in { a0 + 0.7, a1 - 0.85 } do
									f.box(
										"UpperGreen",
										"line post",
										post,
										post + 0.15,
										sy + 0.3,
										sy + 4.2,
										1.2,
										1.35,
										Lib.STEEL,
										Lib.DECOR
									)
								end
								f.box(
									"UpperGreen",
									"washing line",
									a0 + 0.6,
									a1 - 0.6,
									sy + 4,
									sy + 4.15,
									1.2,
									1.35,
									Lib.STEEL,
									Lib.DECOR
								)
								for c = 0, 1 do
									f.box(
										"UpperGreen",
										"washing",
										u + c * 1.7,
										u + c * 1.7 + 1.2,
										sy + 2.6 + c * 0.3,
										sy + 4,
										1.22,
										1.33,
										({ { 186, 102, 76 }, { 88, 134, 146 }, { 204, 196, 178 } })[(s + p + c) % 3 + 1],
										Lib.DECOR
									)
								end
							elseif not (oriel == p and s >= 2) then
								-- On a post from the balcony floor, and no wider than the bay.
								local at = math.max(a0 + 0.7, math.min(u, a1 - 2.9))
								f.box(
									"UpperGreen",
									"screen post",
									at + 1.03,
									at + 1.17,
									sy + 0.3,
									sy + 1.2,
									0.08,
									0.21,
									Lib.STEEL,
									Lib.DECOR
								)
								f.box(
									"UpperGreen",
									"small screen",
									at,
									at + 2.2,
									sy + 1.2,
									sy + 2.6,
									-0.05,
									0.3,
									Tech.DARK,
									Lib.DECOR
								)
								f.box(
									"UpperGreen",
									"screen picture",
									at + 0.2,
									at + 2,
									sy + 1.4,
									sy + 2.4,
									0.3,
									0.45,
									Tech.TEAL,
									Lib.GLOW
								)
							end
						end
					elseif b.look == "pale" and roll > 0.9 and not (smooth and sy < UP + Smooth.RUN) then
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
			-- Services climb one bay of every third face: pipes with junction boxes.
			if
				not smooth
				and (i + n) % 3 == 0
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
					local top = roof - 4
					for q = 0, 1 do
						f.box(
							"UpperGreen",
							"service pipe",
							a0 + 0.635 + q * 1.1 + j, -- off the end faces of the bays
							a0 + 1.135 + q * 1.1 + j,
							UP + ground + 0.4 + q,
							top - q * 2,
							-0.023,
							0.6 + q * 0.15,
							if q == 0 then Tech.RUST else Tech.STEEL,
							Lib.METAL
						)
					end
					local gy, part = UP + ground + 2, 0
					while gy < top - 3 do
						part += 1
						f.box(
							"UpperGreen",
							"service box",
							a0 + 0.2 + j,
							a0 + 2.4 + Lib.noise(part, n),
							gy,
							gy + 1.6,
							-0.06,
							1.2,
							Tech.WORN,
							Lib.METAL
						)
						gy += 9
					end
				end
			end
			if recess[f.name] > 0 then
				-- Shops: a dark foot on the wall between their fronts.
				local shops = math.max(1, math.floor(length / 26 + 0.5))
				local each = length / shops
				for p = 0, shops do
					local a = f.from + p * each
					local t0 = if p == 0 then 0 else -1.1
					local t1 = if p == shops then 0 else 1.1
					local px, pz = f.point(a + (t0 + t1) / 2, 1)
					if not covered(px, pz, b) then
						f.box(
							"UpperShops",
							"pier plinth",
							a + t0 + (if p == 0 then 0.03 else -0.15),
							a + t1 + (if p == shops then -0.03 else 0.15),
							UP - 0.11,
							UP + 5.3 + j,
							-0.3,
							if smooth then -0.05 else 0.22 + j / 9,
							PLINTH,
							Lib.DECOR
						)
					end
				end
				-- Raised blocks step out at the edge of the pavement: cable banks along the street and cover to fight from.
				-- The strip between them and the shop fronts stays free for walking.
				for p = 0, shops - 1 do
					local a = f.from + (p + 0.5) * each
					if p % 2 == (i + n) % 2 and each >= 16 then
						local ok = true
						for _, at in { { a - 5.5, 8 }, { a + 5.5, 8 }, { a, 8 }, { a, 15 } } do
							local x, z = f.point(at[1], at[2])
							ok = ok
								and Layout.floorKind(x, z) == "paving"
								and not covered(x, z, b)
								and not Layout.hit(Layout.wells, x, z, 8)
								and not Layout.gateZone(x, z, 4)
								and Layout.court(x, z) > 40
						end
						if ok then
							f.box(
								"UpperGreen",
								"front bed",
								a - 5,
								a + 5,
								UP - 0.09,
								UP + 2.4 + j,
								6.2,
								9,
								Lib.STONE,
								{}
							)
							f.box(
								"UpperGreen",
								"bed foot",
								a - 5.2,
								a + 5.2,
								UP - 0.03,
								UP + 0.9 + j,
								6,
								9.2,
								PLINTH,
								Lib.SOFT
							)
							f.box(
								"UpperGreen",
								"bank grille",
								a - 4.6,
								a + 4.6,
								UP + 2.4 + j,
								UP + 2.75 + j,
								6.6,
								8.6,
								Tech.DARK,
								Tech.GRATE
							)
							f.box(
								"UpperGreen",
								"bank box",
								a - 3.8 + p % 3,
								a - 1.4 + p % 3,
								UP + 2.75 + j,
								UP + 3.9,
								6.9,
								8.3,
								Tech.WORN,
								Tech.METAL
							)
						end
					end
				end
				for _, segment in plan.segments do
					if segment.face.name ~= f.name then
						continue
					end
					local room, seed = segment.room, segment.seed
					local front = { face = f.name, at = f.at }
					local look = Shop.look(segment.turn)
					local from, to = segment.a0, segment.a1
					if room then
						from, to = room.a0, room.a1
						Rooms.build(k, room, {
							group = "UpperShops",
							floor = UP,
							ceiling = top,
							door = DOOR_HIGH,
							kind = look.kind,
							trim = Shop.FRAME,
						}, seed)
						-- What the room leaves of its front is a closed bay, not bare wall.
						for n2, rest in { { segment.a0, from - 0.4 }, { to + 0.4, segment.a1 } } do
							if rest[2] - rest[1] >= 3 then
								Rooms.shutter(
									k,
									"UpperShops",
									front,
									rest[1],
									rest[2],
									UP,
									DOOR_HIGH - 0.6,
									look.shutter,
									seed + n2
								)
							end
						end
					else
						Rooms.shutter(
							k,
							"UpperShops",
							front,
							from,
							to,
							UP,
							DOOR_HIGH - 0.6,
							look.shutter,
							seed
						)
					end
					Shop.front(k, f, from, to, ground, seed, segment.turn, room ~= nil)
				end
			elseif not Layout.busy[f.name .. "/" .. f.at] then
				-- No room to set this front back: windows in frames on the wall, over a dark plinth.
				local bayCount = math.max(1, math.floor(length / 14 + 0.5))
				local each = length / bayCount
				for p = 0, bayCount - 1 do
					local a0, a1 = f.from + p * each + 1.6, f.from + (p + 1) * each - 1.6
					local mx, mz = f.point((a0 + a1) / 2, 1)
					if not covered(mx, mz, b) and a1 - a0 > 3 then
						f.box(
							"UpperShops",
							"plinth",
							a0 - 1.6,
							a1 + 1.6,
							UP - 0.07 - j,
							UP + 2.4 + j,
							0,
							0.3,
							PLINTH,
							Lib.DECOR
						)
						local window = f.box(
							"UpperShops",
							"window",
							a0,
							a1,
							UP + 2.4 + j,
							UP + ground - 3.4 - j,
							0,
							0.16 + j / 8,
							GOODS[(index + p) % #GOODS + 1],
							{ material = "SmoothPlastic", solid = false, shadow = false }
						)
						glaze(window, f, index + p)
						f.box(
							"UpperShops",
							"frame",
							a0 - 0.5,
							a0,
							UP + 2.4,
							UP + ground - 3.4,
							0,
							0.55,
							Lib.STEEL,
							Lib.DECOR
						)
						f.box(
							"UpperShops",
							"frame",
							a1,
							a1 + 0.5,
							UP + 2.4,
							UP + ground - 3.4,
							0,
							0.55,
							Lib.STEEL,
							Lib.DECOR
						)
						f.box(
							"UpperShops",
							"head",
							a0 - 0.8,
							a1 + 0.8,
							UP + ground - 3.4 - j,
							UP + ground - 2.7 - j,
							0,
							1.15,
							Lib.STEEL,
							Lib.METAL
						)
					end
				end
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
				-- Roof plant.
				Tech.roof(k, x0, deck, z0, x1, z1, i)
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

		-- A billboard on steel legs above the block that looks straight down the plaza from each side.
		if b.name == "Office south" then
			local f = Lib.faces(k, { x0, z0 + 2.5, x1, z1 - 2.5 })[if (z0 + z1) > 0 then 4 else 3]
			local wide = 32
			local a = (f.from + f.to - wide) / 2
			screen(f, a, roof + 11, wide, 15, index + 1)
			for _, at in { a + 2, a + wide - 3 } do
				f.box(
					"UpperRoofs",
					"billboard leg",
					at + 0.07,
					at + 1.07,
					roof + 1.6,
					roof + 11,
					-0.4,
					0.6,
					Lib.STEEL,
					Lib.METAL
				)
			end
			f.box(
				"Glow",
				"billboard rim",
				a - 1,
				a + wide + 1,
				roof + 26.8,
				roof + 27.2,
				0.3,
				1.1,
				{ 48, 170, 190 },
				Lib.GLOW
			)
		end

		-- A glass lift outside two buildings on each side.
		if b.name == "Office north" or b.name == "Hotel" then
			local f = faces[if (x0 + x1) > 0 then 2 else 1]
			local a = f.from + 8 + i % 3
			-- At the north-west one a lower wing stands against the foot of the lift: it starts above that roof.
			local low = if x0 + x1 < 0 and z0 + z1 < 0 then 33 else 19
			if open[f.name] then
				for _, side in { -3, 2.6 } do
					f.box(
						"UpperBlocks",
						"lift guide",
						a + side,
						a + side + 0.4,
						UP + low - 1,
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
					k.CF.new(px, UP + low, pz),
					{ { "lift", Studs = roof - UP - 7 - low, Seconds = 9 + index % 3, Wait = 3 } },
					{ range = 450, phase = index * 3 }
				)
				local alongZ = f.way[1] ~= 0
				local function cab(name, up, h, deep, wide, rgb, o)
					local cf = k.CF.new(px, UP + low + up + h / 2, pz)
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
		-- The front is glazed in its middle (units/Play/Bases): fins and banners stand at the sides of the window.
		for _, x in { -43, -37, 37, 43 } do
			b("base fin", x - 0.6, UP, 0, x + 0.6, UP + 21, 1, Lib.STEEL, Lib.SOFT)
		end
		for _, x in { -40, 40 } do
			b(
				"banner",
				x - 2.2,
				UP + 6,
				0,
				x + 2.2,
				UP + 19,
				0.3,
				{ 232, 226, 208 },
				{ material = "Fabric", solid = false }
			)
			b("banner mark", x - 1.6, UP + 12, 0.3, x + 1.6, UP + 16, 0.5, { 66, 92, 108 }, Lib.DECOR)
			b("banner mark", x - 0.6, UP + 13.4, 0.5, x + 0.6, UP + 14.6, 0.65, { 216, 160, 80 }, Lib.DECOR)
			b("banner bar", x - 1.6, UP + 9, 0.3, x + 1.6, UP + 10.2, 0.5, { 66, 92, 108 }, Lib.DECOR)
		end

		-- Inside the departure hall: two changing boards and a slow fan on the back wall.
		local inside = Lib.faces(k, { -70, math.min(s * 474, s * 480), 70, math.max(s * 474, s * 480) })
		local wall = inside[if s < 0 then 3 else 4]
		for n, a in { -40, 18 } do
			screen(wall, a, UP + 8, 22, 9, n + (s + 1))
		end
		-- And two beside the window of the lobby wall, facing the spawns.
		local lobby = Lib.faces(k, { -52, math.min(s * 404, s * 407), 52, math.max(s * 404, s * 407) })
		for n, a in { -49, 37 } do
			screen(lobby[if s < 0 then 4 else 3], a, UP + 9, 12, 8, n + 1 + (s + 1))
		end
		local hub = k.CF.new(0, UP + 14, s * 473)
		local fan = k.mover(
			"base fan",
			hub * k.CF.Angles(math.pi / 2, 0, 0),
			{ { "spin", Seconds = 7 } },
			{ range = 220, phase = s }
		)
		local blade = { material = "Metal", solid = false, shadow = false }
		for n = 0, 2 do
			k.part(
				fan,
				"blade",
				{ 11, 1.5, 0.3 },
				hub * k.CF.Angles(0, 0, n * math.pi / 3) * k.CF.new(0, 0, -s * n * 0.04),
				Lib.PAVE_DARK,
				blade
			)
		end
		k.part(fan, "hub", { 2, 2, 0.7 }, hub * k.CF.new(0, 0, -s * 0.35), Lib.STEEL, blade)
		for _, side in { -1, 1 } do
			box(
				"UpperBlocks",
				"fan frame",
				-7,
				UP + 14 + side * 6.6,
				s * 474,
				7,
				UP + 15 + side * 6.6,
				s * 472.8,
				Lib.STEEL,
				Lib.DECOR
			)
			box(
				"UpperBlocks",
				"fan frame",
				side * 6.2,
				UP + 8.4,
				s * 474,
				side * 7,
				UP + 20.6,
				s * 473.2,
				Lib.STEEL,
				Lib.DECOR
			)
		end
	end
end
