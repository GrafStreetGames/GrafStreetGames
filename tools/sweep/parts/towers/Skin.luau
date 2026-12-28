--!strict
-- The masses of a tower. A lot is cut into columns (the pieces of an arc, or strips of a straight lot); a mass is a
-- stretch of height on one column with its face `din` proud of the lot's front and `dout` proud of its back.
-- A column's frame: +z goes into the building from the "in" street, +x is to the left of someone who faces it.
local r = require("@lune/roblox")

local Frame = require("../../frame")
local Look = require("../../look")

local Skin = {}

export type Column = {
	i: number,
	frame: any,
	front: number, -- z of the lot's front and back
	back: number,
	span: (z: number) -> (number, number),
	first: boolean, -- its +x side is the lot's end
	last: boolean, -- its -x side is the lot's end
}

-- The colour and material of a name in look.luau, with anything else laid over it.
function Skin.paint(name: string, more: any?): ({ number }, any)
	local c = Look.colours[name]
	local options: any = { material = c.material, shine = c.shine, clear = c.clear }
	if more then
		for key, value in more do
			options[key] = value
		end
	end
	return c.rgb, options
end

function Skin.columns(lot: any): { Column }
	local list: { Column } = {}
	if lot.kind == "arc" then
		local w1 = Frame.chord(lot.r1, lot.step) / 2
		for i = 1, lot.n do
			table.insert(list, {
				i = i,
				frame = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step),
				front = lot.r0,
				back = lot.r1,
				first = i == 1,
				last = i == lot.n,
				span = function(z: number): (number, number)
					local w = Frame.chord(z, lot.step) / 2
					return if i == lot.n then -math.max(w, w1) else -w, if i == 1 then math.max(w, w1) else w
				end,
			})
		end
	else
		local n = if lot.w >= 90 then 5 else 3
		local wide = lot.w / n
		for i = 1, n do
			table.insert(list, {
				i = i,
				frame = Frame.at(lot.c, lot.a) * r.CFrame.new(lot.w / 2 - (i - 0.5) * wide, 0, 0),
				front = lot.r0,
				back = lot.r0 + lot.l,
				first = i == 1,
				last = i == n,
				span = function(_: number): (number, number)
					return -wide / 2, wide / 2
				end,
			})
		end
	end
	return list
end

export type Put = (
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	colour: string,
	more: any?
) -> any

-- Boxes in one column's frame, counted.
function Skin.put(k: any, lot: any, col: Column, count: { n: number }): Put
	local put = Frame.put(k, col.frame, `{lot.id}/{col.i}`)
	return function(name, x0, y0, z0, x1, y1, z1, colour, more)
		if x1 - x0 < 0.05 or y1 - y0 < 0.05 or math.abs(z1 - z0) < 0.05 then
			return nil
		end
		count.n += 1
		local rgb, options = Skin.paint(colour, more)
		if options.rgb then
			rgb, options.rgb = options.rgb, nil
		end
		return put(name, x0, y0, z0, x1, y1, z1, rgb, options)
	end
end

export type Room = { y: number, high: number, side: string, warm: boolean, real: boolean? }
export type Groove = { edge: number, y0: number, y1: number, rgb: { number } } -- edge: 1 = the +x side
export type Mass = {
	col: Column,
	y0: number,
	y1: number,
	din: number,
	dout: number,
	colour: string,
	slots: { step: number, high: number }?,
	bays: boolean?, -- tall upright strips of glass instead of slot rows
	tint: { number }?, -- the company's colour, for the line under an overhang
	sides: { number }?, -- sides that show their own face: slots go there too
	under: number?, -- how far out the mass below comes: the overhang gets a dark underside and a light line
	underOut: number?,
	rooms: { Room }?,
	groove: Groove?,
}

-- The heights of a mass's slot rows.
function Skin.rows(m: Mass): { number }
	local list = {}
	local s = m.slots
	if s and not m.bays then
		local y = m.y0 + 3
		while y + s.high <= m.y1 - 2 do
			table.insert(list, y)
			y += s.step
		end
	end
	return list
end

-- One half of a mass, from the face on one side to the middle of the lot, with its lit rooms and groove cut out.
local function half(k: any, put: Put, m: Mass, side: string, rooms: { Room })
	local col = m.col
	local s = if side == "in" then 1 else -1 -- the way into the building
	local face = if side == "in" then col.front - m.din else col.back + m.dout
	local mid = (col.front + col.back) / 2
	local x0, x1 = col.span(face)
	local function box(name, a, y0, z0, b, y1, z1, colour, more): any
		return put(name, a, y0, math.min(z0, z1), b, y1, math.max(z0, z1), colour, more)
	end
	local groove = if side == "in" then m.groove else nil
	local cuts = {}
	for _, room in rooms do
		table.insert(cuts, { y0 = room.y, y1 = room.y + room.high, room = room })
	end
	if groove then
		table.insert(cuts, { y0 = groove.y0, y1 = groove.y1, groove = groove })
	end
	table.sort(cuts, function(a, b)
		return a.y0 < b.y0
	end)
	local y = m.y0
	for _, cut in cuts :: { any } do
		if cut.y0 < y then
			continue
		end
		box("mass", x0, y, face, x1, cut.y0, mid, m.colour)
		if cut.room then
			local a, b = x0 + 2.5, x1 - 2.5
			box("mass", x0, cut.y0, face, a, cut.y1, mid, m.colour)
			box("mass", b, cut.y0, face, x1, cut.y1, mid, m.colour)
			local warm = if cut.room.warm then "room" else "roomCool"
			box("room back", a, cut.y0, face + s * 3, b, cut.y1, mid, warm, { shadow = false })
			local at = (a + b) / 2
			local wide = (b - a) * 0.22
			local lamp = box(
				"room lamp",
				at - wide,
				cut.y1 - 0.35,
				face + s * 1,
				at + wide,
				cut.y1 - 0.1,
				face + s * 2.4,
				"lamp",
				{
					solid = false,
					shadow = false,
				}
			)
			if cut.room.real then
				k.light(lamp, Look.colours.lamp.rgb, 24, 0.8)
			end
			box("window", a, cut.y0, face + s * 0.1, b, cut.y1, face + s * 0.3, "clear", { shadow = false })
			for _, f in { 0.3, 0.68 } do
				local u = a + (b - a) * f
				box("mullion", u, cut.y0, face, u + 0.35, cut.y1, face + s * 0.4, "deep", { shadow = false })
			end
		else
			local g: Groove = cut.groove
			local ga = if g.edge > 0 then x1 - 2 else x0
			box(
				"mass",
				if g.edge > 0 then x0 else x0 + 2,
				cut.y0,
				face,
				if g.edge > 0 then x1 - 2 else x1,
				cut.y1,
				mid,
				m.colour
			)
			box("groove", ga, cut.y0, face + s * 2, ga + 2, cut.y1, mid, "deep")
		end
		y = cut.y1
	end
	box("mass", x0, y, face, x1, m.y1, mid, m.colour)
end

-- Builds a mass: both halves, slot rows on every face that shows, the underside of an overhang.
function Skin.mass(k: any, lot: any, count: { n: number }, m: Mass)
	if m.y1 - m.y0 < 0.05 then
		return
	end
	local col = m.col
	local put = Skin.put(k, lot, col, count)
	local rooms = m.rooms or {}
	local mid = (col.front + col.back) / 2
	for _, side in { "in", "out" } do
		local here = {}
		for _, room in rooms do
			if room.side == side then
				table.insert(here, room)
			end
		end
		half(k, put, m, side, here)
		local s = if side == "in" then 1 else -1
		local face = if side == "in" then col.front - m.din else col.back + m.dout
		local x0, x1 = col.span(face)
		local slots = m.slots
		if slots then
			for _, y in Skin.rows(m) do
				local lit = false
				for _, room in here do
					lit = lit or math.abs(room.y - y) < 0.1
				end
				if not lit then
					local a, b = face - s * 0.15, face + s * 0.3
					put("slot", x0 + 2, y, math.min(a, b), x1 - 2, y + slots.high, math.max(a, b), "glass", {
						shadow = false,
					})
				end
			end
		end
		if m.bays then
			local n = math.floor((x1 - x0 - 4) / 9)
			local wide = (x1 - x0) / math.max(n, 1)
			for i = 1, n do
				local u = x0 + (i - 0.5) * wide
				local a, b = face - s * 0.15, face + s * 0.3
				put("bay", u - 1.6, m.y0 + 4, math.min(a, b), u + 1.6, m.y1 - 4, math.max(a, b), "glass", {
					shadow = false,
				})
			end
		end
		local d = if side == "in" then m.din else m.dout
		local below = if side == "in" then m.under else m.underOut
		if below and d > below then
			local back = if side == "in" then col.front - below else col.back + below
			local function plate(name, y0, y1, za, zb, inset, colour, more)
				put(name, x0 + inset, y0, math.min(za, zb), x1 - inset, y1, math.max(za, zb), colour, more)
			end
			plate("underside", m.y0 - 0.5, m.y0, face, back, 0, "deep", { shadow = false })
			plate("under line", m.y0 - 0.95, m.y0 - 0.5, face + s * 2, face + s * 2.45, 0, "line", {
				rgb = m.tint,
				solid = false,
				shadow = false,
			})
		end
	end
	local slots = m.slots
	if slots and m.sides then
		for _, edge in m.sides do
			local zin, zout = col.front - m.din, col.back + m.dout
			for _, part in { { zin, mid }, { zout, mid } } do
				local a0, a1 = col.span(part[1])
				local x = if edge > 0 then a1 else a0
				local z0, z1 = math.min(part[1], part[2]), math.max(part[1], part[2])
				for _, y in Skin.rows(m) do
					put("side slot", x - 0.15, y, z0 + 4, x + 0.15, y + slots.high, z1 - 3, "glass", {
						shadow = false,
					})
				end
			end
		end
	end
	local g = m.groove
	if g then
		local face = col.front - m.din
		local x0, x1 = col.span(face)
		local x = if g.edge > 0 then x1 - 1 else x0 + 1
		count.n += 1
		Frame.put(k, col.frame, `{lot.id}/{col.i}`)(
			"light line",
			x - 0.22,
			g.y0 + 1,
			face + 1.5,
			x + 0.22,
			g.y1 - 1,
			face + 1.95,
			g.rgb,
			{ material = "Neon", solid = false, shadow = false }
		)
	end
end

return Skin
