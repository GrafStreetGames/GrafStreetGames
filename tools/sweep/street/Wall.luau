--!strict
-- The flush street wall of one flat face, and what the other pieces of the street kit share.
-- A face's own frame (see frame.luau): x along the wall (+x is the viewer's left), y the world height, the street at
-- negative z. Here `d` is the distance from the face: plus is over the street, minus is into the building.
local r = require("@lune/roblox")

local Frame = require("../frame")

local V, CF = r.Vector3, r.CFrame

local Wall = {}

-- y 28 to 70 is the street zone. Below run height the wall is one plane; it meets the towers at TOP.
Wall.LOW, Wall.FOOT, Wall.RUN_TOP, Wall.COURSE_TOP, Wall.TOP = 28, 29.2, 46, 48, 70
Wall.THICK = 2
Wall.BAND = 35.6
Wall.ROOM = 6

export type Colour = { rgb: { number }, material: string, shine: number, clear: number? }

local function colour(rgb: { number }, material: string, shine: number, clear: number?): Colour
	return { rgb = rgb, material = material, shine = shine, clear = clear }
end

local SMOOTH = "SmoothPlastic"
Wall.colours = {
	-- The band behind a figure, up to BAND: a matte mid grey-blue, so that dark clothes stand out in sun, in cast
	-- shadow and in shade. In the sun only a matte weave does not glare white.
	run = colour({ 125, 190, 225 }, "Fabric", 0),
	-- The same band on a face the sun never reaches.
	runShade = colour({ 132, 164, 178 }, SMOOTH, 0),
	-- Above the seam at BAND the wall is dark: a whole pale wall reads as plaster.
	runHigh = colour({ 44, 68, 80 }, "Fabric", 0),
	runHighShade = colour({ 66, 96, 110 }, SMOOTH, 0.02),
	shutterShade = colour({ 88, 118, 132 }, "Metal", 0.02),
	fieldShade = colour({ 96, 128, 142 }, SMOOTH, 0),
	coal = colour({ 46, 68, 76 }, "Fabric", 0),
	-- Smooth in the shade: the weave reads as static there.
	coalShade = colour({ 40, 60, 70 }, SMOOTH, 0),
	shutter = colour({ 70, 104, 120 }, "Fabric", 0),
	field = colour({ 80, 118, 136 }, "Fabric", 0),
	slate = colour({ 98, 106, 118 }, SMOOTH, 0.05),
	steel = colour({ 120, 126, 136 }, "Metal", 0.08),
	deep = colour({ 40, 44, 54 }, SMOOTH, 0),
	stone = colour({ 168, 150, 124 }, SMOOTH, 0),
	ochre = colour({ 156, 122, 80 }, SMOOTH, 0),
	copper = colour({ 150, 104, 78 }, "Metal", 0.08),
	bone = colour({ 186, 182, 172 }, SMOOTH, 0),
	clear = colour({ 170, 196, 210 }, "Glass", 0.05, 0.75),
	board = colour({ 16, 18, 24 }, SMOOTH, 0),
	warm = colour({ 146, 112, 78 }, SMOOTH, 0),
	cool = colour({ 104, 110, 118 }, SMOOTH, 0),
	lamp = colour({ 255, 214, 160 }, "Neon", 0),
	line = colour({ 255, 226, 178 }, "Neon", 0),
	slot = colour({ 34, 40, 52 }, "Glass", 0.1),
}

export type Rect = { x0: number, x1: number, y0: number, y1: number }
export type Paint = { x0: number, x1: number, y0: number, y1: number, tone: Colour }

export type Ctx = {
	k: any,
	frame: any,
	group: string,
	seed: number,
	width: number,
	parts: number,
	taken: { Rect }, -- what a sign, box or blade may not cover
	lit: boolean, -- the face looks west, into the sun
}

-- The sun is due west (-x), low: a face that looks that way is washed pale, any other one stands in shade.
function Wall.lit(frame: any): boolean
	return frame.LookVector.X < -0.3
end

-- The tone as it is used on a face in the sun or in the shade.
function Wall.sided(lit: boolean, tone: Colour): Colour
	local colours = Wall.colours
	if lit then
		return tone
	elseif tone == colours.run then
		return colours.runShade
	elseif tone == colours.runHigh then
		return colours.runHighShade
	elseif tone == colours.shutter then
		return colours.shutterShade
	elseif tone == colours.field then
		return colours.fieldShade
	elseif tone == colours.coal then
		return colours.coalShade
	end
	return tone
end

function Wall.context(k: any, frame: any, group: string, width: number, seed: number): Ctx
	return {
		k = k,
		frame = frame,
		group = group,
		seed = seed,
		width = width,
		parts = 0,
		taken = {},
		lit = Wall.lit(frame),
	}
end

-- A part at a CFrame given in the face's frame.
function Wall.part(c: Ctx, name: string, size: any, at: any, tone: Colour, extra: any?, rgb: { number }?): any
	tone = Wall.sided(c.lit, tone)
	local options: any = {
		material = tone.material,
		shine = tone.shine,
		clear = tone.clear,
	}
	if tone.material == "Neon" then
		options.solid, options.shadow = false, false
	end
	if extra then
		for key, value in extra do
			options[key] = value
		end
	end
	c.parts += 1
	return Frame.part(c.k, c.group, name, size, c.frame * at, rgb or tone.rgb, options, c.frame)
end

-- A box from x0 to x1, y0 to y1, and from d0 to d1 out of the face.
function Wall.box(
	c: Ctx,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	d0: number,
	d1: number,
	tone: Colour,
	extra: any?,
	rgb: { number }?
): any
	local size = V.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(d1 - d0))
	local at = CF.new((x0 + x1) / 2, (y0 + y1) / 2, -(d0 + d1) / 2)
	return Wall.part(c, name, size, at, tone, extra, rgb)
end

-- The middle of the widest free stretch for something `w` wide between heights y0 and y1, or nil.
function Wall.room(c: Ctx, w: number, y0: number, y1: number, margin: number?): number?
	local m = margin or 0.5
	local half = c.width / 2
	local over: { Rect } = {}
	for _, t in c.taken do
		if t.y0 < y1 + 0.4 and t.y1 > y0 - 0.4 then
			table.insert(over, t)
		end
	end
	table.sort(over, function(a, b)
		return a.x0 < b.x0
	end)
	local best: number?, size = nil, 0
	local from = -half + m
	table.insert(over, { x0 = half - m, x1 = half, y0 = 0, y1 = 0 })
	for _, t in over do
		local free = math.min(t.x0, half - m) - from
		if free >= w and free > size then
			-- At the outer end of its stretch, so that what is left stays one calm piece.
			local left = from + free / 2 < 0
			best, size = if left then from + w / 2 else from + free - w / 2, free
		end
		from = math.max(from, t.x1)
	end
	return best
end

function Wall.take(c: Ctx, x0: number, x1: number, y0: number, y1: number)
	table.insert(c.taken, { x0 = x0, x1 = x1, y0 = y0, y1 = y1 })
end

-- The flush wall itself, `THICK` into the building, with `holes` left open. `paints` change the colour of a stretch
-- without changing the plane; a later one wins.
function Wall.shell(c: Ctx, holes: { Rect }, paints: { Paint })
	local half = c.width / 2
	local colours = Wall.colours
	local bands = {
		{ Wall.LOW, Wall.FOOT, colours.coal },
		{ Wall.FOOT, Wall.BAND, colours.run },
		{ Wall.BAND, Wall.RUN_TOP, colours.runHigh },
		{ Wall.RUN_TOP, Wall.COURSE_TOP, colours.deep },
		{ Wall.COURSE_TOP, Wall.TOP, colours.coal },
	}
	for _, band in bands do
		local b0, b1, tone = band[1] :: number, band[2] :: number, band[3] :: Colour
		local cuts = { b0, b1 }
		for _, list in { holes, paints :: { any } } do
			for _, h in list do
				for _, y in { h.y0, h.y1 } do
					if y > b0 + 0.05 and y < b1 - 0.05 then
						table.insert(cuts, y)
					end
				end
			end
		end
		table.sort(cuts)
		for i = 1, #cuts - 1 do
			local y0, y1 = cuts[i], cuts[i + 1]
			if y1 - y0 < 0.05 then
				continue
			end
			local function over(list: { any }): { any }
				local found = {}
				for _, h in list do
					if h.y0 < y1 - 0.05 and h.y1 > y0 + 0.05 then
						table.insert(found, h)
					end
				end
				return found
			end
			local open, painted = over(holes), over(paints)
			local xs = { -half, half }
			for _, list in { open, painted } do
				for _, h in list do
					for _, x in { h.x0, h.x1 } do
						if x > -half + 0.05 and x < half - 0.05 then
							table.insert(xs, x)
						end
					end
				end
			end
			table.sort(xs)
			-- Join neighbours of one colour.
			local from: number?, paint: Colour? = nil, nil
			local function flush(to: number)
				if from and paint and to - from > 0.05 then
					Wall.box(c, "wall", from, to, y0, y1, -Wall.THICK, 0, paint)
				end
				from, paint = nil, nil
			end
			for j = 1, #xs - 1 do
				local a, b = xs[j], xs[j + 1]
				if b - a < 0.05 then
					continue
				end
				local mid = (a + b) / 2
				local hole = false
				for _, h in open do
					hole = hole or (mid > h.x0 and mid < h.x1)
				end
				local want: Colour = tone
				for _, h in painted do
					if mid > h.x0 and mid < h.x1 then
						want = h.tone
					end
				end
				if hole then
					flush(a)
				elseif paint ~= want then
					flush(a)
					from, paint = a, want
				end
			end
			flush(half)
		end
	end
end

-- Paint on the wall: a plate a hair thick that nothing touches, so that the wall stays one plane.
function Wall.print(
	c: Ctx,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	tone: Colour,
	rgb: { number }?,
	d: number?
)
	local out = d or 0.05
	Wall.box(c, "print", x0, x1, y0, y1, out - 0.05, out, tone, { solid = false, shadow = false }, rgb)
end

-- Glass level with the wall, so that a wall run crosses it.
function Wall.glass(c: Ctx, h: Rect)
	Wall.box(c, "glass", h.x0, h.x1, h.y0, h.y1, -0.3, 0, Wall.colours.clear, { shadow = false })
end

-- A real room behind an opening: floor, ceiling, sides, back, a lamp and two big things.
function Wall.interior(c: Ctx, h: Rect, turn: number, shop: boolean?, accent: { number }?)
	local colours = Wall.colours
	local tone = if turn % 3 == 0 then colours.cool else colours.warm
	local back, front = -Wall.THICK - Wall.ROOM, -Wall.THICK
	local quiet = { shadow = false }
	local x0, x1, y0, y1 = h.x0, h.x1, h.y0, h.y1
	Wall.box(c, "room back", x0 - 0.4, x1 + 0.4, y0 - 0.4, y1 + 0.4, back - 0.4, back, tone, quiet)
	Wall.box(c, "room floor", x0 - 0.4, x1 + 0.4, y0 - 0.4, y0, back, front, colours.deep, quiet)
	Wall.box(c, "room ceiling", x0 - 0.4, x1 + 0.4, y1, y1 + 0.4, back, front, tone, quiet)
	Wall.box(c, "room side", x0 - 0.4, x0, y0, y1, back, front, tone, quiet)
	Wall.box(c, "room side", x1, x1 + 0.4, y0, y1, back, front, tone, quiet)
	local wide = x1 - x0
	local lamp = Wall.box(
		c,
		"room lamp",
		x0 + wide * 0.2,
		x1 - wide * 0.2,
		y1 - 0.25,
		y1,
		back + 2,
		back + 3,
		colours.lamp
	)
	c.k.light(lamp, colours.lamp.rgb, 18, 1.7)
	if shop then
		-- A counter and two shelves of goods: few, big blocks.
		Wall.box(
			c,
			"counter",
			x0 + wide * 0.08,
			x0 + wide * 0.62,
			y0,
			y0 + 2.8,
			back + 2.6,
			back + 4,
			colours.steel,
			quiet
		)
		for row, y in { y0 + 4.2, y0 + 7 } do
			Wall.box(c, "shelf", x0 + 0.4, x1 - 0.4, y, y + 0.35, back, back + 1.4, colours.deep, quiet)
			for i = 1, 3 do
				local u = x0 + wide * (0.08 + (i - 1) * 0.3 + row * 0.04)
				local goods = if (i + row + turn) % 3 == 0
					then colours.bone
					elseif (i + row) % 2 == 0 then colours.ochre
					else colours.copper
				Wall.box(
					c,
					"goods",
					u,
					u + wide * 0.16,
					y + 0.35,
					y + 1.2 + (i + turn) % 3 * 0.45,
					back + 0.2,
					back + 1.2,
					goods,
					quiet
				)
			end
		end
		local glow = Wall.box(
			c,
			"shop glow",
			x0 + wide * 0.4,
			x0 + wide * 0.6,
			y1 - 0.3,
			y1 - 0.1,
			front - 0.7,
			front - 0.5,
			colours.lamp
		)
		c.k.light(glow, accent or colours.lamp.rgb, 20, 1.4)
		return
	end
	local a = x0 + wide * (0.12 + (turn % 3) * 0.08)
	Wall.box(
		c,
		"room shelf",
		a,
		a + wide * 0.22,
		y0,
		y0 + (y1 - y0) * 0.65,
		back,
		back + 1.6,
		colours.deep,
		quiet
	)
	Wall.box(
		c,
		"room table",
		x1 - wide * 0.4,
		x1 - wide * 0.1,
		y0,
		y0 + 2.6,
		back + 2,
		back + 4,
		colours.steel,
		quiet
	)
end

-- Dark sides and head of an opening, `deep` into the building.
function Wall.reveal(c: Ctx, h: Rect, deep: number)
	local tone = Wall.colours.deep
	Wall.box(c, "reveal", h.x0 - 0.5, h.x0, h.y0, h.y1, -deep, -Wall.THICK, tone)
	Wall.box(c, "reveal", h.x1, h.x1 + 0.5, h.y0, h.y1, -deep, -Wall.THICK, tone)
	Wall.box(c, "reveal", h.x0 - 0.5, h.x1 + 0.5, h.y1, h.y1 + 0.5, -deep, -Wall.THICK, tone)
end

-- A door 10 x 10, set back, lit at its head. `shut` puts a leaf in it.
function Wall.door(c: Ctx, h: Rect, shut: boolean, rgb: { number }?)
	local colours = Wall.colours
	Wall.reveal(c, h, 2.4)
	-- The jambs inside the wall's own thickness read dark too.
	Wall.box(c, "jamb", h.x0, h.x0 + 0.35, h.y0, h.y1, -2.4, -0.15, colours.deep)
	Wall.box(c, "jamb", h.x1 - 0.35, h.x1, h.y0, h.y1, -2.4, -0.15, colours.deep)
	Wall.box(
		c,
		"door light",
		h.x0 + 0.8,
		h.x1 - 0.8,
		h.y1 - 0.45,
		h.y1 - 0.2,
		-1.4,
		-1.15,
		colours.line,
		nil,
		rgb
	)
	if shut then
		Wall.box(c, "door", h.x0, h.x1, h.y0, h.y1, -3, -2.4, colours.steel)
		Wall.box(
			c,
			"door seam",
			-0.15 + (h.x0 + h.x1) / 2,
			0.15 + (h.x0 + h.x1) / 2,
			h.y0,
			h.y1 - 0.6,
			-2.4,
			-2.35,
			colours.deep
		)
	end
end

return Wall
