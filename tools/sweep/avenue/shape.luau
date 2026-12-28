--!strict
-- Shapes the avenue is made of: lots seen as pieces and faces, and the flat ground of a turned trapezoid.
local r = require("@lune/roblox")

local Frame = require("../frame")

local V, CF = r.Vector3, r.CFrame
local UP = V.new(0, 1, 0)

local Shape = {}

export type Face = { f: any, w: number, side: string, i: number }

-- A frame at `at` whose +z is `into` (flat, unit): x along the front, z into the building.
function Shape.facing(at: any, into: any): any
	return CF.fromMatrix(at, UP:Cross(into), UP, into)
end

-- A box in a frame, the same as Frame.put but as one call. A `glass` part is breakable.
function Shape.box(k: any, f: any, group: string, name: string, x0, y0, z0, x1, y1, z1, rgb, o: any?): any
	return Frame.put(k, f, group)(name, x0, y0, z0, x1, y1, z1, rgb, o)
end

-- Flat glass between u0 and u1, cut into panes at most 14 wide.
function Shape.glass(k: any, f: any, group: string, u0: number, u1: number, y0: number, y1: number)
	local n = math.ceil((u1 - u0) / 14 - 1e-6)
	local each = (u1 - u0) / n
	for i = 1, n do
		local part = Shape.box(
			k,
			f,
			group,
			"breakable glass",
			u0 + (i - 1) * each,
			y0,
			0,
			u0 + i * each,
			y1,
			0.4,
			{ 150, 186, 200 },
			{ material = "Glass", clear = 0.75, shadow = false }
		)
		part:AddTag("BreakablePane")
		part:SetAttribute("Strength", "weak")
	end
end

-- A trapezoid lying flat: one straight side at x = `edge`, the other running from xa at z0 to xb at z1.
function Shape.trap(
	k: any,
	f: any,
	group: string,
	name: string,
	edge: number,
	xa: number,
	xb: number,
	z0: number,
	z1: number,
	y0: number,
	y1: number,
	rgb: { number },
	o: any?
)
	local side = if xa > edge then 1 else -1
	local near = if side == 1 then math.min(xa, xb) else math.max(xa, xb)
	local far = if side == 1 then math.max(xa, xb) else math.min(xa, xb)
	if math.abs(near - edge) > 0.05 then
		Shape.box(k, f, group, name, edge, y0, z0, near, y1, z1, rgb, o)
	end
	local wide = math.abs(far - near)
	if wide > 0.05 then
		local ry = V.new(side, 0, 0)
		local rz = V.new(0, 0, if math.abs(xb - far) < 1e-6 then 1 else -1)
		local at = CF.fromMatrix(V.new((near + far) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ry:Cross(rz), ry, rz)
		Frame.wedge(k, f, group, name, V.new(y1 - y0, wide, z1 - z0), at, rgb, o)
	end
end

-- The pieces of a lot: frame `f` at its circle, depth z0..z1, half widths w0 and w1 at those depths.
function Shape.pieces(lot: any): { any }
	local list = {}
	if lot.kind == "arc" then
		for i = 1, lot.n do
			table.insert(list, {
				f = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step),
				z0 = lot.r0,
				z1 = lot.r1,
				w0 = Frame.chord(lot.r0, lot.step) / 2,
				w1 = Frame.chord(lot.r1, lot.step) / 2,
			})
		end
	else
		table.insert(list, {
			f = Frame.at(lot.c, lot.a),
			z0 = lot.r0,
			z1 = lot.r0 + lot.l,
			w0 = lot.w / 2,
			w1 = lot.w / 2,
		})
	end
	return list
end

-- A slab over (part of) a piece, between depths za and zb.
function Shape.slab(k: any, p: any, group, name, za, zb, y0, y1, rgb, o: any?)
	local function half(z: number): number
		return p.w0 + (p.w1 - p.w0) * (z - p.z0) / (p.z1 - p.z0)
	end
	for _, side in { -1, 1 } do
		Shape.trap(k, p.f, group, name, 0, side * half(za), side * half(zb), za, zb, y0, y1, rgb, o)
	end
end

-- The two radial ends of an arc (or the two sides of a straight lot), from depth za to zb. z = 0 is the end face,
-- `x(r)` is the place along it of the depth r, and `out` is the direction of growing depth.
function Shape.ends(lot: any, za: number?, zb: number?): { any }
	local list = {}
	local z0 = za or lot.r0
	local z1 = zb or if lot.kind == "arc" then lot.r1 else lot.r0 + lot.l
	-- A radial end of an arc meets the fronts at their corners, which lie a little further out than the fronts' middle.
	if lot.kind == "arc" then
		local cos = math.cos(math.rad(lot.step / 2))
		z0, z1 = z0 / cos, z1 / cos - 0.25
	end
	-- A hair short of the fronts, so that the two walls of a corner never share a plane.
	z0, z1 = z0 + 0.06, z1 - 0.06
	for e = 0, 1 do
		local at: any, into: any, out: any
		if lot.kind == "arc" then
			local a = math.rad(lot.a0 + e * lot.n * lot.step)
			out = V.new(math.cos(a), 0, math.sin(a))
			into = V.new(-math.sin(a), 0, math.cos(a)) * (if e == 0 then 1 else -1)
			at = V.new(lot.c[1], 0, lot.c[2]) + out * (z0 + z1) / 2
		else
			local f = Frame.at(lot.c, lot.a)
			out = f:VectorToWorldSpace(V.new(0, 0, 1))
			local across = f:VectorToWorldSpace(V.new(1, 0, 0)) * (if e == 0 then 1 else -1)
			into = -across
			at = f:PointToWorldSpace(V.new(0, 0, (z0 + z1) / 2)) + across * lot.w / 2
		end
		local frame = Shape.facing(at, into)
		local sign = if frame.XVector:Dot(out) > 0 then 1 else -1
		table.insert(list, {
			f = frame,
			w = z1 - z0,
			side = "end",
			i = e,
			sign = sign,
			x = function(depth: number): number
				return sign * (depth - (z0 + z1) / 2)
			end,
		})
	end
	return list
end

-- Every face of a lot between depths za and zb (its own if left out).
function Shape.faces(lot: any, za: number?, zb: number?): { Face }
	local list: { any } = {}
	local z0 = za or lot.r0
	local z1 = zb or if lot.kind == "arc" then lot.r1 else lot.r0 + lot.l
	for i, p in Shape.pieces(lot) do
		local function half(z: number): number
			return p.w0 + (p.w1 - p.w0) * (z - p.z0) / (p.z1 - p.z0)
		end
		table.insert(list, { f = p.f * CF.new(0, 0, z0), w = half(z0) * 2, side = "in", i = i })
		table.insert(
			list,
			{ f = p.f * CF.new(0, 0, z1) * CF.Angles(0, math.pi, 0), w = half(z1) * 2, side = "out", i = i }
		)
	end
	for _, face in Shape.ends(lot, z0, z1) do
		table.insert(list, face)
	end
	return list
end

return Shape
