--!strict
-- Clipping faults of the baked map: shared planes, stuck props, floating parts, slots in decks, moving things that pass
-- through solids. Pure functions over plain numbers, so that `lune run test-clip` can feed them made-up cases.
local Allow = require("./ClipAllow")
local CityMotion = require("../../../src/shared/Config/CityMotion")
local Path = require("../../../src/client/Ambient/Path")
local Shuttles = require("../../../src/shared/Config/Shuttles")
local Timetable = require("../../../src/shared/ShuttleTimetable")

export type P = {
	x: number,
	y: number,
	z: number, -- middle
	hx: number,
	hy: number,
	hz: number, -- half sizes
	r: { number },
	u: { number },
	b: { number }, -- local x, y, z in the world
	ex: number,
	ey: number,
	ez: number, -- half size of the box along the world axes
	wedge: boolean,
	round: boolean,
	solid: boolean,
	clear: number,
	look: string, -- colour and material
	name: string,
	unit: string,
	owner: any, -- the moving group or person it belongs to, else nil
}
export type Finding = {
	unit: string,
	name: string,
	other: string,
	area: number,
	at: { number },
	out: { number }, -- where to look from
}

local Clip = {}

local floor, abs, max, min, sqrt = math.floor, math.abs, math.max, math.min, math.sqrt

function Clip.make(o: {
	at: { number },
	size: { number },
	r: { number }?,
	u: { number }?,
	b: { number }?,
	wedge: boolean?,
	round: boolean?,
	solid: boolean?,
	clear: number?,
	look: string?,
	name: string?,
	unit: string?,
	owner: any?,
}): P
	local r, u, b = o.r or { 1, 0, 0 }, o.u or { 0, 1, 0 }, o.b or { 0, 0, 1 }
	local hx, hy, hz = o.size[1] / 2, o.size[2] / 2, o.size[3] / 2
	return {
		x = o.at[1],
		y = o.at[2],
		z = o.at[3],
		hx = hx,
		hy = hy,
		hz = hz,
		r = r,
		u = u,
		b = b,
		ex = abs(r[1]) * hx + abs(u[1]) * hy + abs(b[1]) * hz,
		ey = abs(r[2]) * hx + abs(u[2]) * hy + abs(b[2]) * hz,
		ez = abs(r[3]) * hx + abs(u[3]) * hy + abs(b[3]) * hz,
		wedge = o.wedge == true,
		round = o.round == true,
		solid = o.solid ~= false,
		clear = o.clear or 0,
		look = o.look or "a",
		name = o.name or "part",
		unit = o.unit or "test",
		owner = o.owner,
	}
end

-- Is the point inside, at least `deep` from every face?
local function inside(p: P, x: number, y: number, z: number, deep: number): boolean
	local dx, dy, dz = x - p.x, y - p.y, z - p.z
	if abs(dx) > p.ex or abs(dy) > p.ey or abs(dz) > p.ez then
		return false
	end
	local r, u, b = p.r, p.u, p.b
	local lx = dx * r[1] + dy * r[2] + dz * r[3]
	local ly = dx * u[1] + dy * u[2] + dz * u[3]
	local lz = dx * b[1] + dy * b[2] + dz * b[3]
	if abs(lx) > p.hx - deep or abs(ly) > p.hy - deep or abs(lz) > p.hz - deep then
		return false
	end
	-- A wedge is high at the back (+z local).
	return not p.wedge or ly <= -p.hy + p.hy * (lz + p.hz) / p.hz - deep
end

---------------------------------------------------------------------------------------------------------------- grid
type Grid = { cell: number, at: { [number]: { P } } }
local function key(i: number, j: number, k: number): number
	return (i + 1000) * 4000000 + (j + 1000) * 2000 + (k + 1000)
end
local function grid(parts: { P }, cell: number): Grid
	local at: { [number]: { P } } = {}
	for _, p in parts do
		for i = floor((p.x - p.ex) / cell), floor((p.x + p.ex) / cell) do
			for j = floor((p.y - p.ey) / cell), floor((p.y + p.ey) / cell) do
				for k = floor((p.z - p.ez) / cell), floor((p.z + p.ez) / cell) do
					local id = key(i, j, k)
					local list = at[id]
					if not list then
						list = {}
						at[id] = list
					end
					table.insert(list, p)
				end
			end
		end
	end
	return { cell = cell, at = at }
end
local NONE: { P } = {}
local function around(g: Grid, x: number, y: number, z: number): { P }
	return g.at[key(floor(x / g.cell), floor(y / g.cell), floor(z / g.cell))] or NONE
end
-- Every part whose box comes within `pad` of p's box, once.
local function near(g: Grid, p: P, pad: number): { P }
	local found, seen = {}, {}
	for i = floor((p.x - p.ex - pad) / g.cell), floor((p.x + p.ex + pad) / g.cell) do
		for j = floor((p.y - p.ey - pad) / g.cell), floor((p.y + p.ey + pad) / g.cell) do
			for k = floor((p.z - p.ez - pad) / g.cell), floor((p.z + p.ez + pad) / g.cell) do
				for _, q in g.at[key(i, j, k)] or NONE do
					if
						q ~= p
						and not seen[q]
						and abs(q.x - p.x) <= p.ex + q.ex + pad
						and abs(q.y - p.y) <= p.ey + q.ey + pad
						and abs(q.z - p.z) <= p.ez + q.ez + pad
					then
						seen[q] = true
						table.insert(found, q)
					end
				end
			end
		end
	end
	return found
end

---------------------------------------------------------------------------------------------------------------- (a)
type Face = { p: P, n: { number }, d: number, pts: { { number } } }

local function faces(p: P): { Face }
	local r, u, b = p.r, p.u, p.b
	local function point(sx: number, sy: number, sz: number): { number }
		return {
			p.x + r[1] * sx * p.hx + u[1] * sy * p.hy + b[1] * sz * p.hz,
			p.y + r[2] * sx * p.hx + u[2] * sy * p.hy + b[2] * sz * p.hz,
			p.z + r[3] * sx * p.hx + u[3] * sy * p.hy + b[3] * sz * p.hz,
		}
	end
	local list: { Face } = {}
	local function add(nx: number, ny: number, nz: number, pts: { { number } })
		local len = sqrt(nx * nx + ny * ny + nz * nz)
		local n = { nx / len, ny / len, nz / len }
		local c = pts[1]
		table.insert(list, { p = p, n = n, d = n[1] * c[1] + n[2] * c[2] + n[3] * c[3], pts = pts })
	end
	local function side(v: { number }, s: number, pts: { { number } })
		add(v[1] * s, v[2] * s, v[3] * s, pts)
	end
	side(u, -1, { point(-1, -1, -1), point(1, -1, -1), point(1, -1, 1), point(-1, -1, 1) })
	side(b, 1, { point(-1, -1, 1), point(1, -1, 1), point(1, 1, 1), point(-1, 1, 1) })
	if p.wedge then
		for _, s in { -1, 1 } do
			side(r, s, { point(s, -1, -1), point(s, -1, 1), point(s, 1, 1) })
		end
		add(
			u[1] * p.hz - b[1] * p.hy,
			u[2] * p.hz - b[2] * p.hy,
			u[3] * p.hz - b[3] * p.hy,
			{ point(-1, -1, -1), point(1, -1, -1), point(1, 1, 1), point(-1, 1, 1) }
		)
	else
		for _, s in { -1, 1 } do
			side(r, s, { point(s, -1, -1), point(s, -1, 1), point(s, 1, 1), point(s, 1, -1) })
		end
		side(u, 1, { point(-1, 1, -1), point(1, 1, -1), point(1, 1, 1), point(-1, 1, 1) })
		side(b, -1, { point(-1, -1, -1), point(1, -1, -1), point(1, 1, -1), point(-1, 1, -1) })
	end
	return list
end

-- Convex polygons in two dimensions, as flat lists u, v.
local function signed(poly: { number }): number
	local sum, n = 0, #poly
	for i = 1, n, 2 do
		local j = if i + 2 > n then 1 else i + 2
		sum += poly[i] * poly[j + 1] - poly[j] * poly[i + 1]
	end
	return sum / 2
end
local function cut(subject: { number }, by: { number }): { number }
	local turn = if signed(by) >= 0 then 1 else -1
	local out = subject
	local n = #by
	for i = 1, n, 2 do
		local j = if i + 2 > n then 1 else i + 2
		local ax, ay, bx, byy = by[i], by[i + 1], by[j], by[j + 1]
		local ex, ey = bx - ax, byy - ay
		local from = out
		out = {}
		local m = #from
		for k = 1, m, 2 do
			local l = if k + 2 > m then 1 else k + 2
			local px, py, qx, qy = from[k], from[k + 1], from[l], from[l + 1]
			local sp = turn * (ex * (py - ay) - ey * (px - ax))
			local sq = turn * (ex * (qy - ay) - ey * (qx - ax))
			if sp >= 0 then
				table.insert(out, px)
				table.insert(out, py)
			end
			if (sp > 0 and sq < 0) or (sp < 0 and sq > 0) then
				local t = sp / (sp - sq)
				table.insert(out, px + (qx - px) * t)
				table.insert(out, py + (qy - py) * t)
			end
		end
		if #out < 6 then
			return {}
		end
	end
	return out
end

local NEAR = 0.02 -- planes closer than this flicker
local LEAST = 0.2 -- square studs that one sees

-- A baked part as plain numbers.
function Clip.of(item: any, unit: string, owner: any?): P
	local cf, size, colour = item.CFrame, item.Size, item.Color
	local p, r, u, l = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
	local shape = if item.ClassName == "Part" then item.Shape.Name else "Block"
	return Clip.make({
		at = { p.X, p.Y, p.Z },
		size = { size.X, size.Y, size.Z },
		r = { r.X, r.Y, r.Z },
		u = { u.X, u.Y, u.Z },
		b = { -l.X, -l.Y, -l.Z },
		wedge = item.ClassName == "WedgePart",
		round = shape == "Ball" or shape == "Cylinder",
		solid = item.CanCollide,
		clear = item.Transparency,
		look = `{floor(colour.R * 255 + 0.5)},{floor(colour.G * 255 + 0.5)},{floor(colour.B * 255 + 0.5)} {item.Material.Name}`,
		name = item.Name,
		unit = unit,
		owner = owner,
	})
end

-- `hit` hears of every pair found, with the two parts and the way their faces point.
function Clip.flicker(parts: { P }, hit: ((P, P, { number }) -> ())?): { Finding }
	local seen: { P } = {}
	for _, p in parts do
		if p.clear < 0.95 and not p.round then
			table.insert(seen, p)
		end
	end
	local cover: { P } = {}
	for _, p in seen do
		if p.clear < 0.05 then
			table.insert(cover, p)
		end
	end
	local covers = grid(cover, 8)
	-- Faces that point the same way and lie in one plane, in buckets; a plane near a bucket's edge is put in both.
	local buckets: { [string]: { Face } } = {}
	for _, p in seen do
		for _, f in faces(p) do
			local n = f.n
			local way = `{floor(n[1] * 500 + 0.5)} {floor(n[2] * 500 + 0.5)} {floor(n[3] * 500 + 0.5)}`
			local slot = f.d / 0.1
			local first, last = floor(slot - 0.2), floor(slot + 0.2)
			for s = first, last do
				local id = `{way} {s}`
				local list = buckets[id]
				if not list then
					list = {}
					buckets[id] = list
				end
				table.insert(list, f)
			end
		end
	end
	local found: { Finding } = {}
	local done: { [P]: { [P]: { [number]: boolean } } } = {}
	for _, list in buckets do
		if #list < 2 then
			continue
		end
		local n = list[1].n
		local ux, uy, uz
		if abs(n[2]) > 0.9 then
			ux, uy, uz = 1 - n[1] * n[1], -n[1] * n[2], -n[1] * n[3]
		else
			ux, uy, uz = -n[2] * n[1], 1 - n[2] * n[2], -n[2] * n[3]
		end
		local len = sqrt(ux * ux + uy * uy + uz * uz)
		ux, uy, uz = ux / len, uy / len, uz / len
		local vx, vy, vz = n[2] * uz - n[3] * uy, n[3] * ux - n[1] * uz, n[1] * uy - n[2] * ux
		local flat = table.create(#list)
		for _, f in list do
			local poly = {}
			local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
			for _, q in f.pts do
				local a = q[1] * ux + q[2] * uy + q[3] * uz
				local c = q[1] * vx + q[2] * vy + q[3] * vz
				table.insert(poly, a)
				table.insert(poly, c)
				u0, u1, v0, v1 = min(u0, a), max(u1, a), min(v0, c), max(v1, c)
			end
			table.insert(flat, { f = f, poly = poly, u0 = u0, u1 = u1, v0 = v0, v1 = v1 })
		end
		table.sort(flat, function(a, c)
			return a.u0 < c.u0
		end)
		for i, one in flat do
			for j = i + 1, #flat do
				local two = flat[j]
				if two.u0 >= one.u1 - 0.05 then
					break
				end
				local p, q = one.f.p, two.f.p
				if
					p == q
					or (p.look == q.look and abs(p.clear - q.clear) < 0.01)
					or p.owner ~= q.owner
					or min(one.v1, two.v1) - max(one.v0, two.v0) <= 0.05
					or abs(one.f.d - two.f.d) > NEAR
				then
					continue
				end
				local turn = floor(one.f.n[1] * 3 + 0.5) * 100
					+ floor(one.f.n[2] * 3 + 0.5) * 10
					+ floor(one.f.n[3] * 3 + 0.5)
				local byp = done[p] or {}
				done[p] = byp
				local byq = byp[q] or {}
				byp[q] = byq
				if byq[turn] then
					continue
				end
				local poly = cut(one.poly, two.poly)
				if #poly < 6 then
					continue
				end
				local area = abs(signed(poly))
				if area < LEAST then
					continue
				end
				-- The share of the shared patch that nothing covers from outside.
				local cu, cv = 0, 0
				for k = 1, #poly, 2 do
					cu += poly[k]
					cv += poly[k + 1]
				end
				cu, cv = cu / (#poly / 2), cv / (#poly / 2)
				local samples, open, ox, oy, oz = 0, 0, 0, 0, 0
				local function look(a: number, c: number)
					local d = one.f.d + 0.04
					local x = ux * a + vx * c + n[1] * d
					local y = uy * a + vy * c + n[2] * d
					local z = uz * a + vz * c + n[3] * d
					samples += 1
					for _, box in around(covers, x, y, z) do
						if inside(box, x, y, z, 0) then
							return
						end
					end
					open += 1
					ox, oy, oz = x, y, z
				end
				look(cu, cv)
				for k = 1, #poly, 2 do
					for _, t in { 0.4, 0.8, 0.97 } do
						look(cu + (poly[k] - cu) * t, cv + (poly[k + 1] - cv) * t)
					end
				end
				if open == 0 then
					continue
				end
				byq[turn] = true
				local show = area * open / samples
				local first, second = p, q
				if second.name < first.name then
					first, second = q, p
				end
				if hit then
					hit(p, q, n)
				end
				table.insert(found, {
					unit = first.unit,
					name = first.name,
					other = second.unit .. "/" .. second.name,
					area = show,
					at = { ox, oy, oz },
					out = { n[1], n[2], n[3] },
				})
			end
		end
	end
	return found
end

---------------------------------------------------------------------------------------------------------------- (b)
local function prop(p: P): string?
	for _, rule in Allow.props do
		for _, word in rule.words do
			if string.find(p.name, word) then
				return rule.kind
			end
		end
	end
	return nil
end

-- A prop is stuck when a good share of it, but not all of it, lies inside something that looks different.
function Clip.stuck(parts: { P }): { Finding }
	local static: { P } = {}
	for _, p in parts do
		if p.owner == nil and p.clear < 0.95 then
			table.insert(static, p)
		end
	end
	local g = grid(static, 8)
	local found: { Finding } = {}
	local STEPS = { -0.8, -0.4, 0, 0.4, 0.8 }
	for _, p in static do
		local kind = prop(p)
		if not kind then
			continue
		end
		local others = {}
		for _, q in near(g, p, 0) do
			if q.look ~= p.look and q.clear < 0.5 and not Allow.joint(kind, p, q, prop(q)) then
				table.insert(others, q)
			end
		end
		if #others == 0 then
			continue
		end
		local hit, hits, samples, worst = 0, {}, 0, others[1]
		local ax, ay, az = 0, 0, 0
		for _, i in STEPS do
			for _, j in STEPS do
				for _, k in STEPS do
					local x = p.x + p.r[1] * i * p.hx + p.u[1] * j * p.hy + p.b[1] * k * p.hz
					local y = p.y + p.r[2] * i * p.hx + p.u[2] * j * p.hy + p.b[2] * k * p.hz
					local z = p.z + p.r[3] * i * p.hx + p.u[3] * j * p.hy + p.b[3] * k * p.hz
					if p.wedge and not inside(p, x, y, z, 0) then
						continue
					end
					samples += 1
					for _, q in others do
						if inside(q, x, y, z, 0.12) then
							hit += 1
							ax, ay, az = ax + x, ay + y, az + z
							hits[q] = (hits[q] or 0) + 1
							if hits[q] > (hits[worst] or 0) then
								worst = q
							end
							break
						end
					end
				end
			end
		end
		local share = if samples > 0 then hit / samples else 0
		if share >= (if kind == "person" then 0.12 else 0.25) and share < 0.95 then
			table.insert(found, {
				unit = p.unit,
				name = p.name,
				other = worst.unit .. "/" .. worst.name,
				area = share * 8 * max(p.hx * p.hy, p.hy * p.hz, p.hx * p.hz) / 2,
				at = { ax / hit, ay / hit, az / hit },
				out = { 0.6, 0.5, 0.6 },
			})
		end
	end
	return found
end

---------------------------------------------------------------------------------------------------------------- (c)
local TOUCH = 0.2

-- Separating axes of two boxes, grown by TOUCH. A wedge counts as its box.
local function touches(a: P, b: P, grow: number): boolean
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local function apart(nx: number, ny: number, nz: number): boolean
		local len = sqrt(nx * nx + ny * ny + nz * nz)
		if len < 1e-4 then
			return false
		end
		local function span(p: P): number
			return abs(p.r[1] * nx + p.r[2] * ny + p.r[3] * nz) * p.hx
				+ abs(p.u[1] * nx + p.u[2] * ny + p.u[3] * nz) * p.hy
				+ abs(p.b[1] * nx + p.b[2] * ny + p.b[3] * nz) * p.hz
		end
		return abs(dx * nx + dy * ny + dz * nz) > span(a) + span(b) + grow * len
	end
	local one, two = { a.r, a.u, a.b }, { b.r, b.u, b.b }
	for i = 1, 3 do
		local v, w = one[i], two[i]
		if apart(v[1], v[2], v[3]) or apart(w[1], w[2], w[3]) then
			return false
		end
	end
	for _, v in one do
		for _, w in two do
			if apart(v[2] * w[3] - v[3] * w[2], v[3] * w[1] - v[1] * w[3], v[1] * w[2] - v[2] * w[1]) then
				return false
			end
		end
	end
	return true
end

-- Groups of touching parts that hang on nothing: every group but those with `least` parts or more.
function Clip.floating(parts: { P }, least: number?): { Finding }
	local list: { P } = {}
	for _, p in parts do
		if p.owner == nil and (p.clear < 0.95 or p.solid) then
			table.insert(list, p)
		end
	end
	local g = grid(list, 8)
	local group: { [P]: number } = {}
	local found: { Finding } = {}
	local count = 0
	for _, start in list do
		if group[start] then
			continue
		end
		count += 1
		group[start] = count
		local members, at = { start }, 1
		while at <= #members do
			local p = members[at]
			at += 1
			for _, q in near(g, p, TOUCH) do
				if not group[q] and touches(p, q, TOUCH) then
					group[q] = count
					table.insert(members, q)
				end
			end
		end
		if #members >= (least or 2000) then
			continue
		end
		local area, biggest, most, allowed = 0, start, -1, false
		for _, p in members do
			local own = 8 * max(p.hx * p.hy, p.hy * p.hz, p.hx * p.hz) / 2 * (if p.clear < 0.95 then 1 else 0)
			area += own
			if own > most then
				biggest, most = p, own
			end
			allowed = allowed or Allow.floats(p)
		end
		if allowed or area < 0.5 then
			continue
		end
		-- How far it is from holding on to something.
		local gap, to = 8, "nothing within 8"
		local mine: { [P]: boolean } = {}
		for _, p in members do
			mine[p] = true
		end
		for _, p in members do
			for _, q in near(g, p, gap) do
				if not mine[q] and touches(p, q, gap) then
					local low, high = TOUCH, gap
					for _ = 1, 8 do
						local half = (low + high) / 2
						if touches(p, q, half) then
							high = half
						else
							low = half
						end
					end
					if high < gap then
						gap, to = high, `{p.name} to {q.unit}/{q.name}`
					end
				end
			end
		end
		table.insert(found, {
			unit = biggest.unit,
			name = biggest.name,
			other = string.format("group of %d, %.2f: %s", #members, gap, to),
			area = area,
			at = { biggest.x, biggest.y, biggest.z },
			out = { 0.7, -0.15, 0.7 },
		})
	end
	return found
end

---------------------------------------------------------------------------------------------------------------- (d)
local STEP = 0.5 -- grid of the deck raster

-- Height of the top of a solid part over x, z.
local function top(p: P, x: number, z: number): number?
	local low, high = -math.huge, math.huge
	local dx, dz = x - p.x, z - p.z
	for i, a in { p.r, p.u, p.b } do
		local half = if i == 1 then p.hx elseif i == 2 then p.hy else p.hz
		local base = dx * a[1] + dz * a[3]
		if abs(a[2]) < 1e-6 then
			if abs(base) > half + 1e-4 then
				return nil
			end
		else
			local t0, t1 = (-half - base) / a[2], (half - base) / a[2]
			low, high = max(low, min(t0, t1)), min(high, max(t0, t1))
		end
	end
	if low > high then
		return nil
	end
	if p.wedge then
		local along = math.clamp((dx * p.b[1] + dz * p.b[3] + p.hz) / (2 * p.hz), 0, 1)
		high = min(high, -p.hy + 2 * p.hy * along)
	end
	return p.y + high
end

-- Slots one can see down through, between two walkable tops at deck height `level`: at most `wide` studs across.
function Clip.gaps(parts: { P }, level: number, wide: number?): { Finding }
	local most = floor((wide or 3) / STEP)
	local walk: { [number]: P } = {} -- a walkable top near the level
	local full: { [number]: boolean } = {} -- anything solid that closes the view near the level
	local function id(i: number, j: number): number
		return (i + 5000) * 20000 + j + 5000
	end
	for _, p in parts do
		if not p.solid or p.owner or p.y - p.ey > level + 4 or p.y + p.ey < level - 2.5 then
			continue
		end
		for i = math.ceil((p.x - p.ex) / STEP - 0.5), floor((p.x + p.ex) / STEP - 0.5) do
			for j = math.ceil((p.z - p.ez) / STEP - 0.5), floor((p.z + p.ez) / STEP - 0.5) do
				local high = top(p, (i + 0.5) * STEP, (j + 0.5) * STEP)
				if high and high >= level - 2.5 then
					local k = id(i, j)
					full[k] = true
					if high >= level - 0.6 and high <= level + 0.3 and p.clear < 0.95 then
						walk[k] = p
					end
				end
			end
		end
	end
	local slot: { [number]: { any } } = {}
	for k, p in walk do
		local i, j = floor(k / 20000) - 5000, k % 20000 - 5000
		for _, way in { { 1, 0 }, { 0, 1 } } do
			if full[id(i + way[1], j + way[2])] then
				continue
			end
			for n = 2, most + 1 do
				local far = id(i + way[1] * n, j + way[2] * n)
				if walk[far] then
					for m = 1, n - 1 do
						local c = id(i + way[1] * m, j + way[2] * m)
						slot[c] = slot[c] or { i + way[1] * m, j + way[2] * m, p, walk[far] }
					end
					break
				elseif full[far] then
					break
				end
			end
		end
	end
	local found: { Finding } = {}
	local used: { [number]: boolean } = {}
	for k, first in slot do
		if used[k] then
			continue
		end
		used[k] = true
		local queue, at = { first }, 1
		while at <= #queue do
			local c = queue[at]
			at += 1
			for di = -2, 2 do
				for dj = -2, 2 do
					local n = id(c[1] + di, c[2] + dj)
					if slot[n] and not used[n] then
						used[n] = true
						table.insert(queue, slot[n])
					end
				end
			end
		end
		local area = #queue * STEP * STEP
		local x, z = (first[1] + 0.5) * STEP, (first[2] + 0.5) * STEP
		local one, two = first[3] :: P, first[4] :: P
		-- One raster cell counts: the notches of a saw-tooth edge lie too far apart to join into one finding.
		if area >= STEP * STEP and not Allow.gap(x, level, z) then
			table.insert(found, {
				unit = one.unit,
				name = one.name,
				other = two.unit .. "/" .. two.name,
				area = area,
				at = { x, level, z },
				out = { 0.25, 0.9, 0.25 },
			})
		end
	end
	return found
end

-- Edges of a deck at `level` that nothing guards: a walkable top with more than 3 studs of open air beside it. A wall,
-- parapet or slope within 3 studs above or 4 below the deck closes the edge. `other` says how far one falls.
local EDGE = 1
function Clip.holes(parts: { P }, level: number): { Finding }
	local walk: { [number]: P } = {}
	local full: { [number]: boolean } = {}
	local covered: { [number]: boolean } = {} -- something stands on the deck here, so nobody walks on the cell
	local function id(i: number, j: number): number
		return (i + 5000) * 20000 + j + 5000
	end
	for _, p in parts do
		if not p.solid or p.owner or p.y - p.ey > level + 3 or p.y + p.ey < level - 4 then
			continue
		end
		for i = math.ceil((p.x - p.ex) / EDGE - 0.5), floor((p.x + p.ex) / EDGE - 0.5) do
			for j = math.ceil((p.z - p.ez) / EDGE - 0.5), floor((p.z + p.ez) / EDGE - 0.5) do
				local high = top(p, (i + 0.5) * EDGE, (j + 0.5) * EDGE)
				if high and high >= level - 4 then
					local k = id(i, j)
					full[k] = true
					if high >= level - 0.6 and high <= level + 1 then -- a curb is floor, no guard
						walk[k] = p
					elseif high > level + 1 then
						covered[k] = true
					end
				end
			end
		end
	end
	local edge: { [number]: { any } } = {}
	for k, p in walk do
		if covered[k] then
			continue
		end
		local i, j = floor(k / 20000) - 5000, k % 20000 - 5000
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local open = true
			for n = 1, floor(3 / EDGE) + 1 do
				if full[id(i + way[1] * n, j + way[2] * n)] then
					open = false
					break
				end
			end
			-- A strip behind a parapet that nobody can stand on is no floor.
			for n = 1, floor(1.5 / EDGE + 0.5) do
				local back = id(i - way[1] * n, j - way[2] * n)
				if not walk[back] or covered[back] then
					open = false
					break
				end
			end
			if open then
				edge[k] = { i, j, p, way }
				break
			end
		end
	end
	local found: { Finding } = {}
	local used: { [number]: boolean } = {}
	for k, first in edge do
		if used[k] then
			continue
		end
		used[k] = true
		local queue, at = { first }, 1
		while at <= #queue do
			local c = queue[at]
			at += 1
			for di = -2, 2 do
				for dj = -2, 2 do
					local n = id(c[1] + di, c[2] + dj)
					if edge[n] and not used[n] then
						used[n] = true
						table.insert(queue, edge[n])
					end
				end
			end
		end
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in queue do
			x0, x1 = min(x0, c[1]), max(x1, c[1])
			z0, z1 = min(z0, c[2]), max(z1, c[2])
		end
		local length = (max(x1 - x0, z1 - z0) + 1) * EDGE
		if length < 3 then
			continue
		end
		local c = queue[floor(#queue / 2) + 1]
		local p, way = c[3] :: P, c[4]
		local x, z = (c[1] + 0.5) * EDGE, (c[2] + 0.5) * EDGE
		local fx, fz = x + way[1] * 2, z + way[2] * 2
		local below = -math.huge
		for _, q in parts do
			if q.solid and not q.owner and abs(q.x - fx) <= q.ex and abs(q.z - fz) <= q.ez then
				local high = top(q, fx, fz)
				if high and high < level - 4 then
					below = max(below, high)
				end
			end
		end
		if not Allow.hole(p.name, level, below == -math.huge) then
			table.insert(found, {
				unit = p.unit,
				name = p.name,
				other = if below == -math.huge then "death" else `drop {floor(level - below + 0.5)}`,
				area = length,
				at = { x, level, z },
				out = { 0.25, 0.9, 0.25 },
			})
		end
	end
	return found
end

---------------------------------------------------------------------------------------------------------------- (e)
export type Group = { root: string, attributes: { [string]: any }, pivot: any, parts: { P } }

-- A part carried by a turn about an axis through `c` and then a shift.
local function moved(p: P, c: { number }, axis: { number }, angle: number, shift: { number }): P
	local cos, sin = math.cos(angle), math.sin(angle)
	local function turn(v: { number }): { number }
		local d = v[1] * axis[1] + v[2] * axis[2] + v[3] * axis[3]
		return {
			v[1] * cos + (axis[2] * v[3] - axis[3] * v[2]) * sin + axis[1] * d * (1 - cos),
			v[2] * cos + (axis[3] * v[1] - axis[1] * v[3]) * sin + axis[2] * d * (1 - cos),
			v[3] * cos + (axis[1] * v[2] - axis[2] * v[1]) * sin + axis[3] * d * (1 - cos),
		}
	end
	local o = turn({ p.x - c[1], p.y - c[2], p.z - c[3] })
	return Clip.make({
		at = { c[1] + o[1] + shift[1], c[2] + o[2] + shift[2], c[3] + o[3] + shift[3] },
		size = { p.hx * 2, p.hy * 2, p.hz * 2 },
		r = turn(p.r),
		u = turn(p.u),
		b = turn(p.b),
		wedge = p.wedge,
		clear = p.clear,
		look = p.look,
		name = p.name,
		unit = p.unit,
		solid = p.solid,
	})
end

local DEEP = -0.3 -- boxes must reach this far into each other

-- Poses of one moving group, as lists of parts. Returns nil and why when this kind of motion is not known.
local function poses(group: Group): ({ { P } }?, string?)
	local a = group.attributes
	local words = string.split(a.Motion or "", ",")
	local cf = group.pivot
	local c = { cf.Position.X, cf.Position.Y, cf.Position.Z }
	local right = { cf.RightVector.X, cf.RightVector.Y, cf.RightVector.Z }
	local up = { cf.UpVector.X, cf.UpVector.Y, cf.UpVector.Z }
	local back = { -cf.LookVector.X, -cf.LookVector.Y, -cf.LookVector.Z }
	local moving = {}
	for _, kind in words do
		if not CityMotion.kinds[kind] then
			return nil, `unknown motion {kind}`
		end
		if
			kind == "spin"
			or kind == "bob"
			or kind == "sway"
			or kind == "lift"
			or kind == "drop"
			or kind == "slide"
			or kind == "travel"
			or kind == "ripple"
		then
			table.insert(moving, kind)
		end
	end
	if #moving == 0 then
		return {}, nil
	end
	local function value(kind: string, name: string): any
		local given = a[kind .. name]
		return if given == nil then CityMotion.kinds[kind][name] else given
	end
	local out = {}
	for _, kind in moving do
		local samples = if kind == "travel" then 0 else 12
		if kind == "travel" then
			local lane = CityMotion.paths[value(kind, "Path")]
			if not lane then
				return nil, "travel without a path"
			end
			local path = Path.new(lane.points, lane.corner)
			local x0, z0, dx0, dz0 = Path.at(path, value(kind, "At"))
			for d = 0, path.length, 2 do
				local x, z, dx, dz = Path.at(path, d)
				local angle = math.atan2(dz0, dx0) - math.atan2(dz, dx)
				local list = {}
				for _, p in group.parts do
					table.insert(list, moved(p, { x0, c[2], z0 }, { 0, 1, 0 }, angle, { x - x0, 0, z - z0 }))
				end
				table.insert(out, list)
			end
		end
		for i = 0, samples - 1 do
			local t = i / samples
			local axis, angle, shift, scale = up, 0, { 0, 0, 0 }, 1
			local function along(v: { number }, d: number)
				shift = { v[1] * d, v[2] * d, v[3] * d }
			end
			if kind == "spin" then
				angle = t * 2 * math.pi
			elseif kind == "bob" then
				along(up, math.sin(t * 2 * math.pi) * value(kind, "Studs"))
			elseif kind == "sway" then
				axis, angle = back, math.rad(math.sin(t * 2 * math.pi) * value(kind, "Degrees"))
			elseif kind == "lift" then
				along(up, i / (samples - 1) * value(kind, "Studs"))
			elseif kind == "drop" then
				along(up, -(i / (samples - 1)) * value(kind, "Studs"))
			elseif kind == "slide" then
				along(right, i / (samples - 1) * value(kind, "Studs"))
			else
				scale = 1 + t * (value(kind, "Scale") - 1)
			end
			local list = {}
			for _, p in group.parts do
				local q = moved(p, c, axis, angle, shift)
				if scale ~= 1 then
					q.x, q.z = c[1] + (q.x - c[1]) * scale, c[3] + (q.z - c[3]) * scale
				end
				table.insert(list, q)
			end
			table.insert(out, list)
		end
	end
	return out, nil
end

local function walkerSpots(a: { [string]: any }): { { number } }
	local out = {}
	local middle, from, to, radius = a.Middle, a.From, a.To, a.Radius
	local half = (a.Width or 2) / 2
	if middle and radius and radius > 0 then
		for s = 0, (to - from) * radius, 1.5 do
			local angle = from + s / radius
			for _, side in { -half, half } do
				table.insert(out, {
					middle.X + math.cos(angle) * (radius + side),
					middle.Y,
					middle.Z + math.sin(angle) * (radius + side),
				})
			end
		end
	elseif a.A and a.B then
		local along = a.B - a.A
		local long = along.Magnitude
		local way = along.Unit
		local sx, sz = -way.Z, way.X
		for s = 0, long, 1.5 do
			for _, side in { -half, half } do
				table.insert(
					out,
					{ a.A.X + way.X * s + sx * side, a.A.Y + way.Y * s, a.A.Z + way.Z * s + sz * side }
				)
			end
		end
	end
	return out
end

-- What moves through what. `groups` holds moving groups, walkers and shuttles; `unknown` collects what is not checked.
function Clip.moving(static: { P }, groups: { Group }): ({ Finding }, { string })
	local hard: { P } = {}
	for _, p in static do
		if p.clear < 0.5 and p.owner == nil then
			table.insert(hard, p)
		end
	end
	local g = grid(hard, 8)
	local found: { Finding } = {}
	local unknown: { string } = {}
	local function report(part: P, q: P, what: string, at: { number })
		table.insert(found, {
			unit = part.unit,
			name = what,
			other = q.unit .. "/" .. q.name,
			area = 8 * max(part.hx * part.hy, part.hy * part.hz, part.hx * part.hz) / 2,
			at = at,
			out = { 0.6, 0.45, 0.6 },
		})
	end
	for _, group in groups do
		local a = group.attributes
		if a.Kind == "walker" then
			if (a.A == nil or a.B == nil) and a.Middle == nil then
				if a.Speed and a.Speed ~= 0 then
					table.insert(unknown, `walker without a lane in {group.root}`)
				end
				continue
			end
			local size = a.Size or 0.86
			local done: { [P]: boolean } = {}
			for _, spot in walkerSpots(a) do
				-- The body from the knees to the head.
				local body = Clip.make({
					at = { spot[1], spot[2] + 3.4 * size, spot[3] },
					size = { 1.6 * size, 3.6 * size, 1.6 * size },
					unit = group.root,
				})
				for _, q in near(g, body, 0) do
					if q.solid and not done[q] and touches(body, q, DEEP) then
						done[q] = true
						report(body, q, "walker", spot)
					end
				end
			end
		elseif a.Kind == "shuttle" then
			local entry = Shuttles.fleet[a.Shuttle]
			if not entry then
				table.insert(unknown, `shuttle {a.Shuttle}`)
				continue
			end
			local route = Shuttles.routes[entry.route] :: any
			local start = Timetable.pose(route, entry.mirror, 0)
			local done: { [string]: boolean } = {}
			for t = 0, Timetable.period(route), 0.25 do
				local now = Timetable.pose(route, entry.mirror, t)
				for _, p in group.parts do
					if p.clear >= 0.5 then
						continue
					end
					local at = { p.x + now.x - start.x, p.y, p.z + now.z - start.z }
					local probe = Clip.make({
						at = at,
						size = { p.hx * 2, p.hy * 2, p.hz * 2 },
						r = p.r,
						u = p.u,
						b = p.b,
						unit = p.unit,
					})
					for _, q in near(g, probe, 0) do
						if not done[q.name] and touches(probe, q, DEEP) then
							done[q.name] = true
							report(p, q, "shuttle " .. p.name, at)
						end
					end
				end
			end
		elseif a.Motion then
			local list, why = poses(group)
			if not list then
				table.insert(unknown, `{why} in {group.root}`)
				continue
			end
			-- What it already touches where it was baked is how it is built, unless it travels.
			local built: { [P]: boolean } = {}
			if not string.find(a.Motion, "travel") then
				for _, p in group.parts do
					for _, q in near(g, p, 0) do
						if touches(p, q, 0.05) then
							built[q] = true
						end
					end
				end
			end
			local done: { [P]: boolean } = {}
			for _, pose in list do
				for _, p in pose do
					if p.clear >= 0.5 then
						continue
					end
					for _, q in near(g, p, 0) do
						if
							not built[q]
							and not done[q]
							and q.look ~= p.look
							and touches(p, q, DEEP)
							and not Allow.sweep(q, group.root)
						then
							done[q] = true
							report(p, q, group.root, { p.x, p.y, p.z })
						end
					end
				end
			end
		else
			table.insert(unknown, `no motion attributes on {group.root}`)
		end
	end
	return found, unknown
end

Clip.inside, Clip.touches = inside, touches

return Clip
