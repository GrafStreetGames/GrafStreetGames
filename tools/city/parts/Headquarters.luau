--!strict
-- The insides of a company headquarters: a tall entrance hall (`lobby`) and a plain floor to fight on above it
-- (`floor`). Everything is built in the building's own frame, so a building may stand at any angle:
--   origin: the middle of the front, at floor level; x runs along the front, z goes into the building, y is up.
-- The street is at negative z. `bow` bends the front into flat bays on an arc: positive stands out, negative in.
--
-- Parts carry a `Strength` attribute (weak, normal, reinforced, unbreakable: the classes of the destruction work).
-- It is only a mark here: nothing is grouped into destructible pieces yet.
local Kit = require("../kit")

type Rgb = { number }
type Rect = { number } -- a0, b0, a1, b1

export type Style = {
	wall: Rgb, -- the lower storey
	upper: Rgb, -- above the gallery, and the floors above
	floor: Rgb,
	inlay: Rgb,
	stone: Rgb, -- columns, lift core, desks
	metal: Rgb,
	wood: Rgb,
	accent: Rgb, -- thin neon lines only
	light: Rgb,
	bright: number, -- how strong the lamps are: dark stone takes more
	ceiling: Rgb,
	ceilingMaterial: string,
	wallMaterial: string,
	upperMaterial: string,
	floorMaterial: string,
	stoneMaterial: string,
}

export type Options = {
	width: number?, -- at least 72
	depth: number?, -- at least 60
	storeys: number?, -- height of the hall: 2 or 3
	bow: number?,
	style: Style,
	mark: { string }?, -- the company's pixel mark
	centrepiece: string?, -- "ring", "stack" or "blade"
	pad: number?, -- side of the outer portal pad: 1 or -1, 0 for none
	slab: boolean?, -- `floor` only: its own floor; off when it stands on a lobby
}

export type Way = { name: string, at: any } -- world position, chest high
export type Room = { ways: { Way }, parts: number, lights: number }

local Headquarters = {}

local STOREY = 14
local WALL = 2
local GLASS = { 150, 186, 200 }
local PAD = { 196, 104, 168 } -- hue 318: portal pads are pink
local CARPET = 0.15

Headquarters.SHAFT = 11 -- clear inside the lift shaft, both ways; the doors are 8 wide and 9 high

Headquarters.styles = {
	ORVANE = {
		wall = { 196, 196, 194 },
		upper = { 226, 228, 228 },
		floor = { 168, 170, 174 },
		inlay = { 74, 92, 108 },
		stone = { 228, 226, 220 },
		metal = { 92, 108, 122 },
		wood = { 190, 160, 122 },
		accent = { 120, 206, 226 },
		light = { 255, 238, 216 },
		bright = 1,
		ceiling = { 196, 170, 138 },
		ceilingMaterial = "WoodPlanks",
		wallMaterial = "Limestone",
		upperMaterial = "SmoothPlastic",
		floorMaterial = "Marble",
		stoneMaterial = "Marble",
	},
	TESSUM = {
		wall = { 148, 136, 124 },
		upper = { 164, 118, 82 },
		floor = { 128, 116, 108 },
		inlay = { 160, 116, 62 },
		stone = { 88, 82, 82 },
		metal = { 164, 118, 62 },
		wood = { 128, 86, 56 },
		accent = { 226, 160, 60 },
		light = { 255, 206, 148 },
		bright = 1.8,
		ceiling = { 150, 102, 68 },
		ceilingMaterial = "WoodPlanks",
		wallMaterial = "Slate",
		upperMaterial = "WoodPlanks",
		floorMaterial = "Granite",
		stoneMaterial = "Granite",
	},
} :: { [string]: Style }

-- What is left of `rect` after the holes are cut out of it.
local function rest(rect: Rect, holes: { Rect }): { Rect }
	local out = { rect }
	for _, h in holes do
		local after = {}
		for _, r in out do
			if h[1] >= r[3] or h[3] <= r[1] or h[2] >= r[4] or h[4] <= r[2] then
				table.insert(after, r)
				continue
			end
			local low, high = math.max(r[2], h[2]), math.min(r[4], h[4])
			if h[2] > r[2] then
				table.insert(after, { r[1], r[2], r[3], h[2] })
			end
			if h[4] < r[4] then
				table.insert(after, { r[1], h[4], r[3], r[4] })
			end
			if h[1] > r[1] then
				table.insert(after, { r[1], low, h[1], high })
			end
			if h[3] < r[3] then
				table.insert(after, { h[3], low, r[3], high })
			end
		end
		out = after
	end
	return out
end

-- The builders that both rooms share.
local function tools(k: Kit.Kit, frame: any, s: Style)
	local V, CF = k.V, k.CF

	local function part(
		group: string,
		name: string,
		size: { number },
		cf: any,
		rgb: Rgb,
		strength: string?,
		options: Kit.Options?
	): any
		local p = k.part(group, name, size, frame * cf, rgb, options)
		if strength then
			p:SetAttribute("Strength", strength)
		end
		return p
	end
	local function box(
		group: string,
		name: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number,
		rgb: Rgb,
		strength: string?,
		options: Kit.Options?
	): any
		local at = CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		return part(group, name, { x1 - x0, y1 - y0, z1 - z0 }, at, rgb, strength, options)
	end

	local wallOpt = { material = s.wallMaterial } :: Kit.Options
	local upperOpt = { material = s.upperMaterial } :: Kit.Options
	local floorOpt = { material = s.floorMaterial, shine = 0.08 } :: Kit.Options
	local stoneOpt = { material = s.stoneMaterial } :: Kit.Options
	local metalOpt = { material = "Metal" } :: Kit.Options
	local woodOpt = { material = "WoodPlanks" } :: Kit.Options
	local glassOpt = { material = "Glass", clear = 0.82, shadow = false } :: Kit.Options
	local neon = { material = "Neon", solid = false, shadow = false } :: Kit.Options
	local decor = { material = "Metal", solid = false, shadow = false } :: Kit.Options

	-- A lamp in the ceiling: a dark tray, a small warm face, and the light itself.
	local function lamp(
		x: number,
		y: number,
		z: number,
		size: number,
		range: number,
		bright: number,
		cast: boolean?,
		drop: number?
	)
		if drop then
			box("Lamps", "lamp rod", x - 0.15, x + 0.15, y - drop, y, z - 0.15, z + 0.15, s.metal, nil, decor)
			y -= drop
		end
		box(
			"Lamps",
			"lamp tray",
			x - size / 2 - 0.6,
			x + size / 2 + 0.6,
			y - 0.5,
			y,
			z - size / 2 - 0.6,
			z + size / 2 + 0.6,
			s.metal,
			nil,
			decor
		)
		local face = box(
			"Lamps",
			"lamp",
			x - size / 2,
			x + size / 2,
			y - 0.7,
			y - 0.5,
			z - size / 2,
			z + size / 2,
			s.light,
			nil,
			neon
		)
		k.light(face, s.light, range, bright * s.bright, cast)
	end

	-- A stair from height y0 at `low` going `way` (a unit step in x or z): a smooth unseen slope carries players.
	local function stair(
		low: { number },
		way: { number },
		y0: number,
		rise: number,
		run: number,
		wide: number
	)
		local d = V.new(way[1], 0, way[2])
		local base = V.new(low[1], y0, low[2])
		local steps = rise / 1
		local tread = run / steps
		for i = 1, steps do
			local bottom = math.max(0, i - 2.5)
			local mid = base + d * ((i - 0.5) * tread) + V.new(0, (bottom + i - 0.5) / 2, 0)
			part(
				"Stairs",
				"step",
				{ wide - 1.6, i - 0.5 - bottom, tread },
				CF.lookAt(mid, mid + d),
				s.stone,
				"reinforced",
				{ material = s.stoneMaterial, solid = false }
			)
		end
		local mid = base + d * (run / 2) + V.new(0, rise / 2, 0)
		part(
			"Stairs",
			"stair slope",
			{ wide - 1.6, rise, run },
			CF.lookAt(mid, mid - d),
			s.stone,
			"reinforced",
			{ class = "WedgePart", clear = 1, shadow = false }
		)
		local a, b = base, base + d * run + V.new(0, rise, 0)
		local side = V.new(d.Z, 0, d.X)
		for _, e in { -1, 1 } do
			local cf = CF.lookAt((a + b) / 2, b) + side * (e * (wide / 2 - 0.4))
			part(
				"Stairs",
				"stair side",
				{ 0.8, 2.6, (b - a).Magnitude },
				cf * CF.new(0, 0.2, 0),
				s.metal,
				"reinforced",
				metalOpt
			)
		end
	end

	-- A wall standing on the line x = at (along z) or z = at (along x), `d0` to `d1` across it.
	local function wall(
		group: string,
		axis: string,
		d0: number,
		d1: number,
		a0: number,
		a1: number,
		y0: number,
		y1: number,
		holes: { Rect },
		rgb: Rgb,
		strength: string,
		options: Kit.Options
	)
		for _, r in rest({ a0, y0, a1, y1 }, holes) do
			if axis == "x" then
				box(group, "wall", d0, d1, r[2], r[4], r[1], r[3], rgb, strength, options)
			else
				box(group, "wall", r[1], r[3], r[2], r[4], d0, d1, rgb, strength, options)
			end
		end
	end

	-- A floor or ceiling slab with holes, 1 thick, its top at y.
	local function slab(
		name: string,
		rect: Rect,
		y: number,
		holes: { Rect },
		rgb: Rgb,
		strength: string,
		options: Kit.Options
	)
		for _, r in rest(rect, holes) do
			box("Slabs", name, r[1], r[3], y - 1, y, r[2], r[4], rgb, strength, options)
		end
	end

	-- The front: bays of glass on an arc, a post at every joint. Returns the middle of each door.
	local function front(hw: number, bow: number, height: number, doors: { number }, bays: number): { any }
		local ways = {}
		local function at(i: number): (number, number)
			local x = -hw + i * (2 * hw / bays)
			return x, -bow * (1 - (x / hw) ^ 2)
		end
		for i = 0, bays - 1 do
			local x0, z0 = at(i)
			local x1, z1 = at(i + 1)
			local long = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			local bay = CF.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
				* CF.Angles(0, -math.atan2(z1 - z0, x1 - x0), 0)
			local door = table.find(doors, i) ~= nil
			local function pane(
				name: string,
				u0: number,
				u1: number,
				y0: number,
				y1: number,
				rgb: Rgb,
				strength: string,
				o: Kit.Options,
				thick: number
			)
				part(
					"Front",
					name,
					{ u1 - u0, y1 - y0, thick },
					bay * CF.new((u0 + u1) / 2, (y0 + y1) / 2, if thick > 0.3 then thick / 2 - 0.1 else 0.3),
					rgb,
					strength,
					o
				)
			end
			local half = long / 2 - 0.45
			local y = 0
			while y < height - 1 do
				local top = math.min(height - 1, y + STOREY)
				if door and y == 0 then
					local dw = math.min(5, half - 0.2)
					pane("glass", -half, -dw, 0, 10, GLASS, "weak", glassOpt, 0.3)
					pane("glass", dw, half, 0, 10, GLASS, "weak", glassOpt, 0.3)
					pane("door head", -half, half, 10, 11, s.metal, "normal", metalOpt, 0.6)
					pane("glass", -half, half, 11, top, GLASS, "weak", glassOpt, 0.3)
					table.insert(
						ways,
						{ name = `front door {#ways + 1}`, at = frame * (bay * V.new(0, 4.5, 0.4)) }
					)
				else
					pane("glass", -half, half, y, top, GLASS, "weak", glassOpt, 0.3)
				end
				if top < height - 1 then
					pane("transom", -half, half, top - 0.35, top + 0.35, s.metal, "normal", decor, 0.6)
				end
				y = top
			end
		end
		for i = 0, bays do
			local x, z = at(i)
			x = math.clamp(x, -hw + 0.3, hw - 0.3)
			box(
				"Front",
				"mullion",
				x - 0.45,
				x + 0.45,
				0,
				height - 1,
				z - 0.3,
				z + 1,
				s.metal,
				"normal",
				metalOpt
			)
		end
		return ways
	end

	return {
		part = part,
		box = box,
		wall = wall,
		slab = slab,
		lamp = lamp,
		stair = stair,
		front = front,
		opt = {
			wall = wallOpt,
			upper = upperOpt,
			floor = floorOpt,
			stone = stoneOpt,
			metal = metalOpt,
			wood = woodOpt,
			glass = glassOpt,
			neon = neon,
			decor = decor,
		},
	}
end

-- The one large company piece in the middle of the hall, about 18 wide. It is cover as well.
local function centrepiece(k: Kit.Kit, t: any, s: Style, kind: string, z: number)
	local CF = k.CF
	local box, part, o = t.box, t.part, t.opt
	if kind == "ring" then
		-- A great square ring of pale stone on a plinth, a dark block turned on its point inside it.
		box("Centre", "plinth", -11, 11, 0, 2, z - 5, z + 5, s.metal, "reinforced", o.metal)
		box("Centre", "ring foot", -9, 9, 2, 6, z - 2, z + 2, s.stone, "reinforced", o.stone)
		box("Centre", "ring head", -9, 9, 16, 20, z - 2, z + 2, s.stone, "normal", o.stone)
		for _, e in { -1, 1 } do
			box("Centre", "ring side", e * 7 - 2, e * 7 + 2, 6, 16, z - 2, z + 2, s.stone, "normal", o.stone)
			box(
				"Centre",
				"ring line",
				e * 4.95 - 0.1,
				e * 4.95 + 0.1,
				6.2,
				15.8,
				z - 0.1,
				z + 0.1,
				s.accent,
				nil,
				o.neon
			)
		end
		part(
			"Centre",
			"ring block",
			{ 4.6, 4.6, 2.4 },
			CF.new(0, 11, z) * CF.Angles(0, 0, math.rad(45)),
			s.metal,
			"normal",
			o.metal
		)
	elseif kind == "stack" then
		-- Four great blocks, each turned further than the one below, a line of light in every joint.
		box("Centre", "plinth", -10, 10, 0, 1.6, z - 10, z + 10, s.stone, "reinforced", o.stone)
		local y = 1.6
		for i, size in { 13, 11, 9, 7 } do
			local high = if i == 1 then 7 else 5
			local turn = CF.Angles(0, math.rad((i - 1) * 15), 0)
			local rgb = if i % 2 == 1 then s.stone else s.metal
			part(
				"Centre",
				"block",
				{ size, high, size },
				CF.new(0, y + high / 2, z) * turn,
				rgb,
				"reinforced",
				if i % 2 == 1 then o.stone else o.metal
			)
			y += high
			if i < 4 then
				part(
					"Centre",
					"joint light",
					{ size - 3, 0.3, size - 3 },
					CF.new(0, y + 0.15, z) * turn,
					s.accent,
					nil,
					o.neon
				)
				y += 0.3
			end
		end
	else
		-- One tall blade of stone with a slot of light through it, on a low step.
		box("Centre", "plinth", -10, 10, 0, 1.6, z - 4, z + 4, s.metal, "reinforced", o.metal)
		for _, e in { -1, 1 } do
			box(
				"Centre",
				"blade",
				if e < 0 then -8 else 0.6,
				if e < 0 then -0.6 else 8,
				1.6,
				if e < 0 then 24 else 20,
				z - 1.6,
				z + 1.6,
				s.stone,
				"reinforced",
				o.stone
			)
		end
		box("Centre", "slot light", -0.1, 0.1, 1.8, 19.8, z - 0.1, z + 0.1, s.accent, nil, o.neon)
	end
end

-- The pixel mark, merged into bars, flat on a wall that faces -z. `z` is the wall face.
local function inlay(
	t: any,
	rows: { string },
	x: number,
	y: number,
	z: number,
	cell: number,
	rgb: Rgb,
	group: string
)
	local left, top = x - #rows[1] * cell / 2, y + #rows * cell / 2
	for j, row in rows do
		for a, b in row:gmatch("()#+()") :: any do
			t.box(
				group,
				"mark",
				left + ((a :: number) - 1) * cell,
				left + ((b :: number) - 1) * cell,
				top - j * cell,
				top - (j - 1) * cell,
				z - 0.25,
				z,
				rgb,
				nil,
				t.opt.decor
			)
		end
	end
end

local function counted(k: Kit.Kit, build: () -> { Way }): Room
	local parts, lights = k.count.parts, k.count.lights
	local ways = build()
	return { ways = ways, parts = k.count.parts - parts, lights = k.count.lights - lights }
end

local function sizes(options: Options): (number, number)
	local width, depth = options.width or 96, options.depth or 72
	assert(width >= 72 and depth >= 60, "a headquarters needs 72 by 60")
	return width / 2, depth
end

function Headquarters.lobby(k: Kit.Kit, frame: any, options: Options): Room
	local s = options.style
	local t = tools(k, frame, s)
	local box, wall, slab, o = t.box, t.wall, t.slab, t.opt
	local hw, depth = sizes(options)
	local height = STOREY * (options.storeys or 2)
	local bow = options.bow or 0
	local back = depth - WALL -- inner face of the back wall
	local inner = hw - WALL
	local shaft = Headquarters.SHAFT / 2
	local coreFront = back - Headquarters.SHAFT - WALL
	local balcony = depth - 24 -- front edge of the back gallery
	local V = k.V

	return counted(k, function()
		local ways: { Way } = {}
		local function way(name: string, x: number, y: number, z: number)
			table.insert(ways, { name = name, at = frame * V.new(x, y, z) })
		end

		-- Floor: one slab, an inlaid field that marks the middle of the hall.
		slab("floor", { -hw, math.min(0, -bow), hw, depth }, 0, {}, s.floor, "unbreakable", o.floor)
		box(
			"Slabs",
			"inlay",
			-18,
			18,
			0,
			CARPET,
			8,
			balcony - 2,
			s.inlay,
			nil,
			{ material = s.floorMaterial, solid = false, shadow = false, shine = 0.08 }
		)

		-- Ceiling, with the stair well up to the next floor and the lift shaft.
		local well = { hw - 22, back - 9, inner, back }
		local hole = { -shaft, back - Headquarters.SHAFT, shaft, back }
		slab(
			"ceiling",
			{ -hw, math.min(0, -bow), hw, depth },
			height,
			{ well, hole },
			s.ceiling,
			"normal",
			{ material = s.ceilingMaterial }
		)
		-- Great timber beams across the hall.
		for i = 1, 3 do
			local z = i * balcony / 3.4
			box(
				"Slabs",
				"beam",
				-inner,
				inner,
				height - 2.4,
				height - 1,
				z - 1,
				z + 1,
				s.wood,
				"normal",
				o.wood
			)
		end

		-- The run wall: one flat face from the front to the back, nothing on it.
		local padSide = options.pad or 1
		for _, e in { -1, 1 } do
			local highHoles: { Rect } = {}
			if e < 0 then
				highHoles = { { balcony - 14, STOREY, balcony - 4, STOREY + 10 } }
				way("gallery door", -hw + 1, STOREY + 4.5, balcony - 9)
			end
			local d0, d1 = e * inner, e * hw
			d0, d1 = math.min(d0, d1), math.max(d0, d1)
			if e == padSide then
				-- The outer skin leaves a flat place for the portal pad; the inner face stays whole.
				local skin = e * (hw - 0.6)
				local z0 = depth - 20
				local i0, i1 = math.min(d0, skin), math.min(d1, math.max(skin, e * inner))
				if e < 0 then
					i0, i1 = skin, d1
				else
					i0, i1 = d0, skin
				end
				wall("Walls", "x", i0, i1, 0, depth, 0, STOREY, {}, s.wall, "normal", o.wall)
				local o0, o1 = math.min(skin, e * hw), math.max(skin, e * hw)
				wall(
					"Walls",
					"x",
					o0,
					o1,
					0,
					depth,
					0,
					STOREY,
					{ { z0, 0, z0 + 14, 12.5 } },
					s.wall,
					"normal",
					o.wall
				)
				local pad = box(
					"Walls",
					"Portal pad",
					o0,
					o1,
					0,
					12.5,
					z0,
					z0 + 14,
					PAD,
					"reinforced",
					{ material = "SmoothPlastic" }
				)
				pad:AddTag("PortalSurface")
				pad:AddTag("PortalWall")
				pad:SetAttribute("Width", 14)
				pad:SetAttribute("Height", 12.5)
				pad:SetAttribute("Front", frame:VectorToWorldSpace(V.new(e, 0, 0)))
				pad:SetAttribute("Moving", false)
			else
				wall("Walls", "x", d0, d1, 0, depth, 0, STOREY, {}, s.wall, "normal", o.wall)
			end
			wall("Walls", "x", d0, d1, 0, depth, STOREY, height - 1, highHoles, s.upper, "normal", o.upper)
		end
		-- The back wall: a door from the gallery.
		local rear = { -inner + 12, STOREY, -inner + 22, STOREY + 10 }
		way("rear gallery door", -inner + 17, STOREY + 4.5, depth - 1)
		way("back door", -shaft - WALL - 7, 4.5, depth - 1)
		local low = { -shaft - WALL - 10, 0, -shaft - WALL - 4, 10 }
		wall("Walls", "z", back, depth, -inner, inner, 0, STOREY, { low }, s.wall, "normal", o.wall)
		wall(
			"Walls",
			"z",
			back,
			depth,
			-inner,
			inner,
			STOREY,
			height - 1,
			{ rear },
			s.upper,
			"normal",
			o.upper
		)

		-- Lift core: a clear shaft, a door and a landing on both heights.
		for _, e in { -1, 1 } do
			local x0, x1 = e * shaft, e * (shaft + WALL)
			box(
				"Core",
				"core side",
				math.min(x0, x1),
				math.max(x0, x1),
				0,
				height - 1,
				coreFront,
				back,
				s.stone,
				"reinforced",
				o.stone
			)
		end
		wall(
			"Core",
			"z",
			coreFront,
			coreFront + WALL,
			-shaft,
			shaft,
			0,
			height - 1,
			{ { -4, 0, 4, 9 }, { -4, STOREY, 4, STOREY + 9 } },
			s.stone,
			"reinforced",
			o.stone
		)
		for _, y in { 0, STOREY } do
			box(
				"Core",
				"door head",
				-4.6,
				4.6,
				y + 9,
				y + 9.6,
				coreFront - 0.25,
				coreFront,
				s.metal,
				nil,
				o.decor
			)
			for _, e in { -1, 1 } do
				box(
					"Core",
					"door jamb",
					e * 4.3 - 0.3,
					e * 4.3 + 0.3,
					y,
					y + 9,
					coreFront - 0.25,
					coreFront,
					s.metal,
					nil,
					o.decor
				)
			end
			box(
				"Core",
				"door light",
				-3.6,
				3.6,
				y + 9.7,
				y + 9.9,
				coreFront - 0.3,
				coreFront - 0.15,
				s.accent,
				nil,
				o.neon
			)
		end

		-- Gallery: along the back and down one side, 14 up. The other side is the run wall.
		local side = -inner + 12
		slab("gallery", { -inner, balcony, -shaft - WALL, back }, STOREY, {}, s.wood, "reinforced", o.wood)
		slab("gallery", { shaft + WALL, balcony, inner, back }, STOREY, {}, s.wood, "reinforced", o.wood)
		slab(
			"gallery",
			{ -shaft - WALL, balcony, shaft + WALL, coreFront },
			STOREY,
			{},
			s.wood,
			"reinforced",
			o.wood
		)
		slab("gallery", { -inner, 10, side, balcony }, STOREY, {}, s.wood, "reinforced", o.wood)
		-- Stone fascia on the free edges, with one thin line that traces the edge from below.
		local right = hw - 18
		local left = -hw + 20
		for _, run in
			{
				{ left + 6, balcony - 0.6, right - 6, balcony },
				{ right + 6, balcony - 0.6, inner, balcony },
				{ side, 10, side + 0.6, balcony - 0.6 },
				{ -inner, 9.4, side + 0.6, 10 },
			}
		do
			box(
				"Gallery",
				"fascia",
				run[1],
				run[3],
				STOREY - 2,
				STOREY + 0.2,
				run[2],
				run[4],
				s.stone,
				"reinforced",
				o.stone
			)
		end
		for _, run in
			{
				{ left + 6, balcony - 0.75, right - 6, balcony - 0.6 },
				{ side + 0.6, 10.3, side + 0.75, balcony - 0.6 },
			}
		do
			box(
				"Gallery",
				"edge light",
				run[1],
				run[3],
				STOREY - 1.7,
				STOREY - 1.55,
				run[2],
				run[4],
				s.accent,
				nil,
				o.neon
			)
		end
		-- Parapets: a few long blocks with gaps, cover on the gallery.
		for _, run in
			{
				{ side + 2, balcony, left - 8, balcony + 1.2 },
				{ left + 8, balcony, -12, balcony + 1.2 },
				{ 12, balcony, right - 8, balcony + 1.2 },
				{ side - 0.6, 12, side + 0.6, 26 },
				{ side - 0.6, 34, side + 0.6, balcony - 6 },
			}
		do
			if run[3] - run[1] > 2 or run[4] - run[2] > 2 then
				box(
					"Gallery",
					"parapet",
					run[1],
					run[3],
					STOREY,
					STOREY + 3.6,
					run[2],
					run[4],
					s.stone,
					"normal",
					o.stone
				)
			end
		end

		-- Wide stairs: one up each side of the hall to the back gallery.
		t.stair({ left, balcony - 24 }, { 0, 1 }, 0, STOREY, 24, 12)
		t.stair({ right, balcony - 24 }, { 0, 1 }, 0, STOREY, 24, 12)
		-- And one on the gallery up to the floor above.
		t.stair({ hw - 26, back - 4.5 }, { 1, 0 }, STOREY, height - STOREY, 24, 9)
		way("stair from above", hw - 8, height + 1, back - 4.5)

		-- Four great columns: cover, and what holds the hall up.
		for _, x in { -hw + 16, hw - 14 } do
			for _, z in { 13, balcony + 3 } do
				box(
					"Columns",
					"column base",
					x - 2.4,
					x + 2.4,
					0,
					1.2,
					z - 2.4,
					z + 2.4,
					s.metal,
					"reinforced",
					o.metal
				)
				box(
					"Columns",
					"column",
					x - 2,
					x + 2,
					1.2,
					height - 1,
					z - 2,
					z + 2,
					s.stone,
					"reinforced",
					o.stone
				)
			end
		end

		-- Reception: a long desk before the lift, the company's mark on the wall beside the core.
		local desk = balcony - 3
		box("Reception", "desk", -10, 10, 0, 3.4, desk, desk + 2.4, s.wood, "normal", o.wood)
		box("Reception", "desk top", -10.6, 10.6, 3.4, 4, desk - 0.6, desk + 3, s.stone, "normal", o.stone)
		box("Reception", "desk light", -9.6, 9.6, 0.5, 0.7, desk - 0.15, desk, s.accent, nil, o.neon)
		if options.mark then
			local x = (shaft + WALL + inner) / 2
			box(
				"Reception",
				"mark board",
				x - 9,
				x + 9,
				STOREY + 2,
				STOREY + 11.6,
				back - 0.4,
				back,
				s.stone,
				nil,
				o.stone
			)
			inlay(t, options.mark, x, STOREY + 6.8, back - 0.4, 1.1, s.metal, "Reception")
			-- Over the glass, outside: the same mark, so the street knows whose house this is.
			box(
				"Front",
				"fascia",
				-hw - 0.2,
				hw + 0.2,
				height - 1.2,
				height + 5,
				-0.4 - math.max(bow, 0),
				0.8 - math.max(bow, 0),
				s.stone,
				"normal",
				o.stone
			)
			inlay(
				t,
				options.mark,
				0,
				height + 2,
				-0.4 - math.max(bow, 0),
				5.2 / #options.mark,
				s.metal,
				"Front"
			)
		end

		centrepiece(k, t, s, options.centrepiece or "ring", math.max(22, balcony - 24))

		-- Two doors in the glass.
		local bays = math.max(6, math.floor(hw / 6 + 0.5))
		for _, door in t.front(hw, bow, height, { 1, bays - 2 }, bays) do
			table.insert(ways, door)
		end

		-- Lamps: high ones over the front, which light the street too, low ones under the gallery.
		for i, x in { -hw / 2, hw / 2 } do
			t.lamp(x, height - 1, 12, 5, 56, 1.1, i == 1, 4)
			t.lamp(x, height - 1, balcony - 8, 5, 48, 0.9, false, 4)
		end
		t.lamp(0, STOREY - 1, coreFront - 4.5, 3, 26, 1)
		t.lamp(-inner + 6, STOREY - 1, balcony - 14, 3, 24, 0.9)
		t.lamp(0, height - 1, math.max(22, balcony - 24), 3, 34, 0.9, false, 3)
		return ways
	end)
end

-- A plain floor: one large room, big cover, windows, a way out on both sides.
function Headquarters.floor(k: Kit.Kit, frame: any, options: Options): Room
	local s = options.style
	local t = tools(k, frame, s)
	local box, wall, slab, o = t.box, t.wall, t.slab, t.opt
	local hw, depth = sizes(options)
	local bow = options.bow or 0
	local back = depth - WALL
	local inner = hw - WALL
	local shaft = Headquarters.SHAFT / 2
	local coreFront = back - Headquarters.SHAFT - WALL
	local V = k.V

	return counted(k, function()
		local ways: { Way } = {}
		local function way(name: string, x: number, y: number, z: number)
			table.insert(ways, { name = name, at = frame * V.new(x, y, z) })
		end
		local rect = { -hw, math.min(0, -bow), hw, depth }
		local well = { hw - 22, back - 9, inner, back }
		local hole = { -shaft, back - Headquarters.SHAFT, shaft, back }
		if options.slab then
			slab("floor", rect, 0, { well, hole }, s.wood, "reinforced", o.wood)
		end
		way("stair", hw - 12, 3, back - 4.5)
		-- Ceiling with a hatch to the roof.
		local hatch = { -hw + 14, 14, -hw + 26, 26 }
		slab("ceiling", rect, STOREY, { hatch, hole }, s.upper, "normal", { material = "Concrete" })
		way("roof hatch", -hw + 20, STOREY - 0.5, 20)

		-- Sides: two great windows and a door out to a ledge.
		for _, e in { -1, 1 } do
			local z0 = if e < 0 then depth / 2 - 5 else depth / 2 - 13
			local door = { z0, 0, z0 + 10, 10 }
			local holes = { door }
			for _, span in { { 6, z0 - 6 }, { z0 + 16, back - 14 } } do
				if span[2] - span[1] >= 8 then
					table.insert(holes, { span[1], 3.6, span[2], 11 })
					box(
						"Windows",
						"window",
						e * (hw - 0.6) - 0.15,
						e * (hw - 0.6) + 0.15,
						3.6,
						11,
						span[1],
						span[2],
						GLASS,
						"weak",
						o.glass
					)
				end
			end
			local d0, d1 = math.min(e * inner, e * hw), math.max(e * inner, e * hw)
			wall("Walls", "x", d0, d1, 0, depth, 0, STOREY - 1, holes, s.upper, "normal", o.upper)
			local out0, out1 = math.min(e * hw, e * (hw + 6)), math.max(e * hw, e * (hw + 6))
			box("Ledges", "ledge", out0, out1, -1, 0, z0 - 3, z0 + 13, s.stone, "normal", o.stone)
			way(if e < 0 then "west ledge" else "east ledge", e * (hw - 1), 4.5, z0 + 5)
		end
		wall("Walls", "z", back, depth, -inner, inner, 0, STOREY - 1, {}, s.upper, "normal", o.upper)
		t.front(hw, bow, STOREY, {}, math.max(5, math.floor(hw / 8 + 0.5)))

		-- Lift core.
		for _, e in { -1, 1 } do
			local x0, x1 = e * shaft, e * (shaft + WALL)
			box(
				"Core",
				"core side",
				math.min(x0, x1),
				math.max(x0, x1),
				0,
				STOREY - 1,
				coreFront,
				back,
				s.stone,
				"reinforced",
				o.stone
			)
		end
		wall(
			"Core",
			"z",
			coreFront,
			coreFront + WALL,
			-shaft,
			shaft,
			0,
			STOREY - 1,
			{ { -4, 0, 4, 9 } },
			s.stone,
			"reinforced",
			o.stone
		)
		box("Core", "door light", -3.6, 3.6, 9.4, 9.6, coreFront - 0.15, coreFront, s.accent, nil, o.neon)

		-- Cover: four columns, a screen wall across the middle in two halves, two long desks.
		local mid = depth * 0.42
		for _, x in { -hw / 2.4, hw / 2.4 } do
			for _, z in { mid - 13, mid + 13 } do
				box(
					"Cover",
					"column",
					x - 2,
					x + 2,
					0,
					STOREY - 1,
					z - 2,
					z + 2,
					s.stone,
					"reinforced",
					o.stone
				)
			end
			box("Cover", "half wall", x - 9, x + 9, 0, 3.6, mid - 1, mid + 1, s.wall, "normal", o.wall)
		end
		box("Cover", "screen wall", -5, 5, 0, 8, mid - 1.2, mid + 1.2, s.wood, "normal", o.wood)
		for _, e in { -1, 1 } do
			local x = e * (hw - 16)
			box(
				"Cover",
				"long desk",
				x - 2.5,
				x + 2.5,
				0,
				3.4,
				depth - 40,
				depth - 24,
				s.wood,
				"normal",
				o.wood
			)
			box(
				"Cover",
				"desk top",
				x - 3,
				x + 3,
				3.4,
				3.9,
				depth - 40.5,
				depth - 23.5,
				s.stone,
				"normal",
				o.stone
			)
		end

		for i, x in { -hw / 2.2, hw / 2.2 } do
			t.lamp(x, STOREY - 1, mid, 4, 40, 0.9, i == 1)
		end
		t.lamp(0, STOREY - 1, coreFront - 5, 3, 24, 0.8)
		return ways
	end)
end

return Headquarters
