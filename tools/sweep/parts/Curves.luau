--!strict
-- GREYBOX (from branch world/curved-centre). Curved pieces from straight flat segments. A segment is a plain box in its own space: x runs along
-- the curve (towards smaller angles), z away from the centre. Its width is the chord of the OUTER front, so on both
-- fronts neighbouring faces meet exactly in one upright line: no gap and no step. What overlaps lies inside the wall.
local roblox = require("@lune/roblox")

local Draw = require("./SketchDraw")

local V, CF = roblox.Vector3, roblox.CFrame
export type Head = { w: number, wide: string } -- a solid triangular end, `w` along the front that is "in" or "out"
export type Arc = {
	c: { number }?, -- centre x, z
	r0: number,
	r1: number,
	a0: number, -- degrees, 0 = east, 90 = south
	step: number, -- degrees a segment turns, 10 at most
	n: number,
	floors: { number }?, -- none: a closed mass from the ground
	top: number?,
	hole: { number }?, -- radii of the atrium; the first and last segment keep whole floors
	lobby: string?, -- "in" or "out": the entrance hall, open to the roof, on that front
	doors: { number }?, -- segments with a door on the other front
	pad: { any }?, -- segment, "in" or "out": a portal place on that front
	head0: Head?,
	head1: Head?,
	up: any?,
	twin: any?,
}
export type Deck = {
	c: { number }?,
	r0: number,
	r1: number,
	a0: number,
	step: number,
	n: number,
	y0: number,
	y1: number,
}

local Curves = {}
local FLUSH_TOP = 70
local PAD = { 235, 92, 186 }

function Curves.frame(c: { number }?, degrees: number): any
	local at = c or { 0, 0 }
	return CF.new(at[1], 0, at[2]) * CF.Angles(0, math.rad(90 - degrees), 0)
end

local function chord(r: number, step: number): number
	return 2 * r * math.tan(math.rad(step) / 2)
end
Curves.chord = chord

-- A solid triangle on one end of a segment, so that a street can leave a curve at a slant.
local function head(d: any, name: string, x: number, side: number, h: Head, r0, r1, y0, y1, rgb)
	local out = if h.wide == "out" then 1 else -1
	-- The wedge's right angle lies between the segment and the wide front; its long axis stands upright.
	local ry, rz = V.new(side, 0, 0), V.new(0, 0, out)
	local at = CF.fromMatrix(V.new(x + side * h.w / 2, (y0 + y1) / 2, (r0 + r1) / 2), ry:Cross(rz), ry, rz)
	d.part(name, V.new(y1 - y0, h.w, r1 - r0), at, rgb, { wedge = true })
end

local function heads(d: any, a: Arc, i: number, name, r0, r1, y0, y1, rgb)
	local x = chord(a.r1, a.step) / 2
	if i == 1 and a.head0 then
		head(d, name, x, 1, a.head0, r0, r1, y0, y1, rgb)
	end
	if i == a.n and a.head1 then
		head(d, name, -x, -1, a.head1, r0, r1, y0, y1, rgb)
	end
end

-- The closed mass over (or in place of) the floors to fight on.
function Curves.mass(d: any, a: Arc, y0: number, up: any, seed: number)
	local t = Draw.TONES[up.tone]
	local y1, r0, r1 = up.top, a.r0, a.r1
	-- `d.flush` (play test): a closed building is one plane from the street to the top of the run height.
	local plinth = if d.flush and y0 == 28 then FLUSH_TOP else nil
	y0 = plinth or y0
	for i = 1, a.n do
		d.frame = Curves.frame(a.c, a.a0 + (i - 0.5) * a.step)
		local w0, w1 = chord(r0, a.step) / 2, chord(r1, a.step) / 2
		local first, last = i == 1, i == a.n
		d.group = `{(a :: any).id}/{i}`
		-- Two halves, each as wide as its own front: a box as wide as the outer front would stand out of the inner one.
		local function ring(name, inset: number, from, to, rgb)
			local mid = (r0 + r1) / 2
			for side, w in { w0, w1 } do
				-- The open ends step back as far as the fronts do.
				local x0 = if last then -w1 + inset else -w
				local x1 = if first then w1 - inset else w
				local z0 = if side == 1 then r0 + inset else mid
				local z1 = if side == 1 then mid else r1 - inset
				d.box(name, x0, from, z0, x1, to, z1, rgb)
			end
		end
		if plinth then
			ring("block", 0, 28, plinth, t.wall)
			heads(d, a, i, "block", r0, r1, 28, plinth, t.wall)
		end
		if up.style == "step" then
			local low, mid = y0 + (y1 - y0) * 0.45, y0 + (y1 - y0) * 0.75
			ring("block", 0, y0, low, t.wall)
			heads(d, a, i, "block", r0, r1, y0, low, t.wall)
			ring("block", 14, low, mid, t.wall)
			if not first and not last then
				ring("block", 24, mid, y1, t.wall)
			end
			for _, y in { y0 + 24, y0 + 66, y0 + 108, y0 + 150 } do
				if y + 24 < low then
					d.box("recess", -w0 * 0.7, y, r0 - 0.2, w0 * 0.7, y + 24, r0 + 1, t.deep)
					d.box("recess", -w1 * 0.7, y, r1 - 1, w1 * 0.7, y + 24, r1 + 0.2, t.deep)
				end
			end
			d.windows({ -w0, r0, w0, r1 }, y0 + 10, low - 8, seed + i, 0.5, true)
		elseif up.style == "band" then
			ring("core", 5, y0, y1 - 1, t.deep)
			local y = y0
			while y < y1 - 6 do
				ring("band", 0, y, y + 15, t.wall)
				y += 28
			end
			ring("band", 0, y1 - 8, y1, t.wall)
			heads(d, a, i, "block", r0, r1, y0, y1, t.wall)
			d.windows({ -w0, r0 + 5, w0, r1 - 5 }, y0 + 12, y1 - 10, seed + i, 0.6, true)
		elseif up.style == "slab" then
			ring("core", 6, y0, y1 - 6, t.deep)
			ring("foot", 0, y0, y0 + 12, t.trim)
			for side, r in { r0, r1 - 9 } do
				local w = if side == 1 then w0 else w1
				d.box("fin", -w * 0.62, y0 + 12, r, w * 0.62, y1, r + 9, t.wall)
			end
			ring("crown", 14, y1 - 6, y1 + 16, t.wall)
			heads(d, a, i, "block", r0, r1, y0, y1 - 20, t.wall)
			d.windows({ -w0, r0 + 6, w0, r1 - 6 }, y0 + 12, y1 - 14, seed + i, 0.7, true)
		else
			ring("core", 7, y0, y1 - 2, t.deep)
			local y = y0
			while y < y1 - 4 do
				ring("beam", 1, y, y + 9, t.trim)
				y += 42
			end
			ring("beam", 1, y1 - 8, y1, t.trim)
			for side, r in { r0, r1 - 8 } do
				local w = if side == 1 then w0 else w1
				d.box("post", w - 4, y0, r, w, y1, r + 8, t.wall)
				d.box("post", -w, y0, r, -w + 4, y1, r + 8, t.wall)
			end
			heads(d, a, i, "block", r0, r1, y0, y1, t.wall)
			d.windows({ -w0, r0 + 7, w0, r1 - 7 }, y0 + 8, y1 - 8, seed + i, 0.7, true)
		end
	end
	d.frame = CF.new(0, 0, 0)
end

-- A curved building to fight in. Fronts are one plane from the street to the first ceiling except at doors.
function Curves.hall(d: any, a: Arc, tone: string)
	local t = Draw.TONES[tone]
	local floors, top = a.floors :: { number }, a.top or 70
	local low = floors[1]
	local levels = table.clone(floors)
	table.insert(levels, top)
	local r0, r1 = a.r0, a.r1
	local h0, h1 = r0 + (r1 - r0) * 0.3, r0 + (r1 - r0) * 0.7
	if a.hole then
		h0, h1 = a.hole[1], a.hole[2]
	end
	local w0, w1 = chord(r0, a.step) / 2, chord(r1, a.step) / 2
	for i = 1, a.n do
		d.frame = Curves.frame(a.c, a.a0 + (i - 0.5) * a.step)
		local first, last = i == 1, i == a.n
		local open = not first and not last
		local x0, x1 = -w1, w1
		d.group = `{(a :: any).id}/{i}`
		for f, y in floors do
			local rgb = if f == 1 then { 132, 130, 126 } else { 150, 146, 138 }
			if f == 1 or not open then
				d.box("floor", x0, y - 2, r0 + 0.8, x1, y, r1 - 0.8, rgb)
			else
				if a.lobby ~= "in" then
					d.box("floor", x0, y - 2, r0 + 0.8, x1, y, h0, rgb)
					local w = chord(h0, a.step) / 2
					d.box("parapet", -w, y, h0 - 1, w, y + 3.4, h0, t.trim)
				end
				if a.lobby ~= "out" then
					d.box("floor", x0, y - 2, h1, x1, y, r1 - 0.8, rgb)
					local w = chord(h1, a.step) / 2
					d.box("parapet", -w, y, h1, w, y + 3.4, h1 + 1, t.trim)
				end
				if f % 2 == 1 and i == math.ceil(a.n / 2) then
					d.box("bridge", -5, y - 2, h0, 5, y, h1, rgb)
				end
			end
		end
		d.box("hall roof", x0, top, r0, x1, top + 3, r1, t.wall)
		heads(d, a, i, "stair core", r0, r1, low, top + 3, t.wall)
		-- Stairs along the atrium, up to the whole floor at each end.
		for f = 1, #floors - 1 do
			local y, y2 = floors[f], floors[f + 1]
			if i == 2 and f % 2 == 1 then
				d.ramp(w1 - 28, h1 - 10, w1, h1, y, y2, "+x")
			elseif i == a.n - 1 and f % 2 == 0 then
				d.ramp(-w1, h1 - 10, -w1 + 28, h1, y, y2, "-x")
			end
		end
		if open and i % 2 == 0 then
			d.box("column", -2.5, low, h1, 2.5, top, h1 + 5, t.wall)
		end
		for side, r in { r0, r1 } do
			local s = if side == 1 then 1 else -1 -- into the building
			local w = if side == 1 then w0 else w1
			local function put(name, u0, u1, y0, y1, d0, d1, rgb, o)
				d.box(
					name,
					u0,
					y0,
					math.min(r + s * d0, r + s * d1),
					u1,
					y1,
					math.max(r + s * d0, r + s * d1),
					rgb,
					o
				)
			end
			local lobby = open and a.lobby == (if side == 1 then "in" else "out")
			put("pier", w - 2.5, w, low, top, 0, 4, t.wall)
			put("pier", -w, -w + 2.5, low, top, 0, 4, t.wall)
			if lobby then
				put("beam", -w + 2.5, w - 2.5, top - 5, top, 0, 4, t.trim)
				put(
					"breakable glass",
					-w + 2.5,
					w - 2.5,
					low + 14,
					top - 5,
					if d.flush then 0 else 1,
					if d.flush then 0.4 else 1.4,
					{ 150, 180, 190 },
					{ clear = 0.8 }
				)
				continue
			end
			for f = 2, #levels do
				local y0, y = levels[f - 1], levels[f]
				-- A portal pad is the wall piece itself: flush, one thick part, floor to floor.
				local pad = d.flush
					and f == 2
					and a.pad ~= nil
					and a.pad[1] == i
					and a.pad[2] == (if side == 1 then "in" else "out")
				if pad then
					put("portal pad", -w + 2.5, w - 2.5, y0, y, 0, 3, PAD)
					continue
				end
				put("beam", -w + 2.5, w - 2.5, y - 5, y, 0, 4, t.trim)
				if f == 2 then
					local door = if a.doors then table.find(a.doors, i) ~= nil else (i + side) % 2 == 0
					if not door then
						put("wall", -w + 2.5, w - 2.5, y0, y - 5, 0, 3, t.wall)
					end
				else
					local kind = (i + f + side) % 3
					if kind == 0 then
						put(
							"breakable wall",
							-w + 2.5,
							w - 2.5,
							y0,
							y - 5,
							if d.flush then 0 else 0.6,
							2.6,
							{ 150, 88, 66 }
						)
					else
						put("sill", -w + 2.5, w - 2.5, y0, y0 + 3, 0, 3, t.trim)
						if kind == 2 then
							put(
								"breakable glass",
								-w + 2.5,
								w - 2.5,
								y0 + 3,
								y - 5,
								if d.flush then 0 else 1,
								if d.flush then 0.4 else 1.4,
								{ 150, 180, 190 },
								{ clear = 0.7 }
							)
						end
					end
				end
			end
		end
		for _, side in { 1, -1 } do
			if (side == 1 and first and not a.head0) or (side == -1 and last and not a.head1) then
				-- An end front: flat, one plane, a clean wall to run on, open above.
				local x = side * w1
				local u0, u1 = math.min(x, x - side * 2), math.max(x, x - side * 2)
				d.box("wall", u0, low, r0, u1, 42, r1, t.wall)
				for f = 3, #levels do
					d.box("beam", u0, levels[f] - 5, r0, u1, levels[f], r1, t.trim)
				end
			end
		end
	end
	if a.pad and not d.flush then
		d.frame = Curves.frame(a.c, a.a0 + (a.pad[1] - 0.5) * a.step)
		if a.pad[2] == "out" then
			d.portalPlace(0, low, r1, "+z")
		else
			d.portalPlace(0, low, r0, "-z")
		end
	end
	d.frame = CF.new(0, 0, 0)
end

-- A walkway or road along a curve, level or climbing. Every segment is one flat slab.
function Curves.deck(d: any, k: Deck, rgb: any?)
	local wide, rise = chord(k.r1, k.step), (k.y1 - k.y0) / k.n
	local mid = chord((k.r0 + k.r1) / 2, k.step)
	local tilt = -math.atan2(rise, mid) -- x runs towards smaller angles
	for i = 1, k.n do
		d.frame = Curves.frame(k.c, k.a0 + (i - 0.5) * k.step)
			* CF.new(0, k.y0 + (i - 0.5) * rise, 0)
			* CF.Angles(0, 0, tilt)
		local long = wide / math.cos(tilt)
		d.box("deck", -long / 2, -2.5, k.r0, long / 2, 0, k.r1, rgb or { 120, 120, 122 })
		local inner = chord(k.r0, k.step) / 2
		d.box("parapet", -inner, 0, k.r0, inner, 3.4, k.r0 + 1.2, { 150, 148, 142 })
		d.box("parapet", -long / 2, 0, k.r1 - 1.2, long / 2, 3.4, k.r1, { 150, 148, 142 })
	end
	d.frame = CF.new(0, 0, 0)
end

-- A round tower: boxes through the middle, each making two opposite fronts.
function Curves.round(d: any, c: { number }, radius: number, y0: number, y1: number, tone: string)
	local t = Draw.TONES[tone]
	local step = 10
	local function drum(name, r, from, to, rgb)
		local w = chord(r, step) / 2
		for i = 0, 180 / step - 1 do
			d.frame = Curves.frame(c, i * step)
			d.box(name, -w, from, -r, w, to, r, rgb)
		end
	end
	drum("foot", radius, y0, y0 + 42, t.wall)
	drum("core", radius - 4, y0 + 42, y1 - 30, t.deep)
	local y = y0 + 64
	while y < y1 - 60 do
		drum("band", radius, y, y + 24, t.wall)
		y += 46
	end
	drum("crown", radius - 10, y1 - 30, y1, t.trim)
	d.frame = CF.new(0, 0, 0)
end

return Curves
