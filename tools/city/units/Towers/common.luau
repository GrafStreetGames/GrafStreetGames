--!strict
-- What the four towers share: wall frames, the foot light line, emblems and light strips on screens.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

type Rgb = Palette.Rgb
export type Put = (
	group: string,
	name: string,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	d0: number,
	d1: number,
	rgb: Rgb,
	options: Kit.Options?
) -> any

local Common = {}

Common.FOOT = 54
Common.SEEN = { range = 1600, far = true }
-- Large outline parts are always loaded: they are what tells the towers apart from across the map.
Common.FAR_METAL = { material = "Metal", far = true } :: Kit.Options
Common.FAR_STONE = { material = "Concrete", far = true } :: Kit.Options
Common.FAR_LINE = { material = "Neon", solid = false, shadow = false, far = true } :: Kit.Options
Common.METAL = { material = "Metal", solid = false } :: Kit.Options
Common.STONE = { material = "Concrete", solid = false } :: Kit.Options
Common.SMOOTH = { material = "SmoothPlastic", solid = false, shadow = false } :: Kit.Options
Common.LINE = { material = "Neon", solid = false, shadow = false } :: Kit.Options

local WHERE = { ["+z"] = 0, ["+x"] = 90, ["-z"] = 180, ["-x"] = 270 }

-- The yaw that turns +Z to the given side.
function Common.yaw(k: Kit.Kit, side: string): any
	return k.CF.Angles(0, math.rad(WHERE[side]), 0)
end

-- Builds against a wall: u runs along it, y is the world height, d sticks out of it (negative goes in).
function Common.put(k: Kit.Kit, frame: any): Put
	return function(group, name, u0, u1, y0, y1, d0, d1, rgb, options)
		local cf = frame * k.CF.new((u0 + u1) / 2, (y0 + y1) / 2, (d0 + d1) / 2)
		return k.part(group, name, { u1 - u0, y1 - y0, d1 - d0 }, cf, rgb, options)
	end
end

-- One side of a rectangle x0, z0, x1, z1: the frame in the middle of that wall, and half its length.
function Common.face(k: Kit.Kit, rect: { number }, side: string): (any, number)
	local cx, cz = (rect[1] + rect[3]) / 2, (rect[2] + rect[4]) / 2
	local hx, hz = (rect[3] - rect[1]) / 2, (rect[4] - rect[2]) / 2
	local alongX = side == "+z" or side == "-z"
	local frame = k.CF.new(cx, 0, cz) * Common.yaw(k, side) * k.CF.new(0, 0, if alongX then hz else hx)
	return frame, if alongX then hx else hz
end

-- The same number every bake: which windows burn, where a stone sticks out.
function Common.dice(a: number, b: number, c: number?): number
	local n = math.sin(a * 12.9898 + b * 78.233 + (c or 0) * 37.719) * 43758.5453
	return n - math.floor(n)
end

-- The one light line in the tower's own colour round the foot, along the outline of the lobby.
function Common.footLight(k: Kit.Kit, t: Layout.Tower, rgb: Rgb)
	local x0, z0, x1, z1 = t.box[1], t.box[2], t.box[3], t.box[4]
	local points = { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } }
	if t.notch then
		local n = t.notch
		for index, p in points do
			local onX = p[1] == n[1] or p[1] == n[3]
			local onZ = p[2] == n[2] or p[2] == n[4]
			if onX and onZ then
				local inX = if p[1] == n[1] then n[3] else n[1]
				local inZ = if p[2] == n[2] then n[4] else n[2]
				local before = points[(index - 2) % #points + 1]
				table.remove(points, index)
				local first = if before[1] == p[1] then { p[1], inZ } else { inX, p[2] }
				local last = if before[1] == p[1] then { inX, p[2] } else { p[1], inZ }
				table.insert(points, index, first)
				table.insert(points, index + 1, { inX, inZ })
				table.insert(points, index + 2, last)
				break
			end
		end
	end
	for index, a in points do
		local b = points[index % #points + 1]
		local from, to = k.V.new(a[1], Common.FOOT - 0.9, a[2]), k.V.new(b[1], Common.FOOT - 0.9, b[2])
		local long = (to - from).Magnitude
		k.part(
			"Towers",
			"foot light",
			{ 0.8, 1.3 + (index % 2) * 0.04, long + 0.8 },
			k.CF.lookAt((from + to) / 2, to),
			rgb,
			Common.FAR_LINE
		)
	end
end

-- The cells of a picture that hold `of`, as few rectangles that do not overlap: the largest one first. `emit` gets
-- the first column, the column after the last, the first row and the row after the last, all counted from 0.
function Common.blocks(rows: { string }, emit: (number, number, number, number) -> (), of: string?)
	local want = of or "#"
	local high, wide = #rows, #rows[1]
	local free: { boolean } = table.create(high * wide, false)
	for r = 0, high - 1 do
		for c = 0, wide - 1 do
			free[r * wide + c + 1] = string.sub(rows[r + 1], c + 1, c + 1) == want
		end
	end
	while true do
		local area, a, b, first, last = 0, 0, 0, 0, 0
		local tall = table.create(wide, 0)
		for r = 0, high - 1 do
			for c = 0, wide - 1 do
				tall[c + 1] = if free[r * wide + c + 1] then tall[c + 1] + 1 else 0
			end
			for c = 0, wide - 1 do
				local least = tall[c + 1]
				local to = c
				while least > 0 do
					local size = least * (to - c + 1)
					if size > area then
						area, a, b, first, last = size, c, to + 1, r - least + 1, r + 1
					end
					to += 1
					if to >= wide then
						break
					end
					least = math.min(least, tall[to + 1])
				end
			end
		end
		if area == 0 then
			return
		end
		for r = first, last - 1 do
			for c = a, b - 1 do
				free[r * wide + c + 1] = false
			end
		end
		emit(a, b, first, last)
	end
end

-- A mark of voxels on a dark board, `cell` studs each. Every "#" glows.
function Common.emblem(
	k: Kit.Kit,
	frame: any,
	y: number,
	cell: number,
	rows: { string },
	rgb: Rgb,
	at: number?
)
	local put = Common.put(k, frame)
	local wide, high = #rows[1] * cell, #rows * cell
	local u = at or 0
	put(
		"Marks",
		"mark board",
		u - wide / 2 - cell,
		u + wide / 2 + cell,
		y - high / 2 - cell,
		y + high / 2 + cell,
		-0.4,
		0.4,
		{ 18, 20, 26 },
		Common.FAR_METAL
	)
	Common.blocks(rows, function(a, b, first, last)
		put(
			"Marks",
			"mark",
			u - wide / 2 + a * cell,
			u - wide / 2 + b * cell,
			y + high / 2 - last * cell,
			y + high / 2 - first * cell,
			0.4,
			1,
			rgb,
			Common.FAR_LINE
		)
	end)
end

-- A sheet of light strips that runs down (or up, with a positive speed): falling water, or a ticker screen.
function Common.sheet(
	k: Kit.Kit,
	name: string,
	frame: any,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	d: number,
	speed: number,
	back: Rgb,
	strips: { Rgb },
	clear: number
)
	local cf = frame * k.CF.new((u0 + u1) / 2, (y0 + y1) / 2, d)
	local group = k.mover(name, cf, { { "scroll", V = speed } }, { range = 420 })
	local sheet = k.part(group, name, { u1 - u0, y1 - y0, 0.2 }, cf, back, {
		material = "Glass",
		solid = false,
		shadow = false,
		clear = clear,
	})
	local r = k.r
	local gui = k.effect(sheet, "SurfaceGui", {
		Face = r.Enum.NormalId.Back,
		SizingMode = r.Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 8,
		LightInfluence = 0.25,
		ClipsDescendants = true,
	})
	local strip = k.effect(gui, "Frame", {
		Name = "Strip",
		BackgroundTransparency = 1,
		Size = r.UDim2.fromScale(1, 2),
	})
	-- Water runs down in many thin long streaks; a screen that runs up shows blocks.
	local water = speed < 0
	for i = 1, if water then 44 else 22 do
		local x, y = Common.dice(i, u1 - u0), Common.dice(i, y1 - y0, 3)
		local wide = if water then 0.012 + Common.dice(i, 5) * 0.022 else 0.04 + Common.dice(i, 5) * 0.1
		local high = if water then 0.14 + Common.dice(i, 9) * 0.3 else 0.05 + Common.dice(i, 9) * 0.12
		if water then
			x = (i - 0.5) / 44 + (x - 0.5) * 0.02
		end
		local rgb = strips[i % #strips + 1]
		for half = 0, 1 do
			k.effect(strip, "Frame", {
				BorderSizePixel = 0,
				BackgroundColor3 = k.C.fromRGB(rgb[1], rgb[2], rgb[3]),
				BackgroundTransparency = if water then 0.2 + Common.dice(i, 13) * 0.45 else 0.25,
				Position = r.UDim2.fromScale(x * (1 - wide), (y * (1 - high) + half) / 2),
				Size = r.UDim2.fromScale(wide, high / 2),
			})
		end
	end
end

-- A lamp that carries one of the few real lights.
function Common.lamp(
	k: Kit.Kit,
	frame: any,
	u: number,
	y: number,
	d: number,
	rgb: Rgb,
	light: Rgb,
	range: number,
	bright: number
)
	local part =
		Common.put(k, frame)("Lamps", "lamp", u - 2, u + 2, y - 0.5, y + 0.5, d, d + 0.5, rgb, Common.LINE)
	k.light(part, light, range, bright)
end

return Common
