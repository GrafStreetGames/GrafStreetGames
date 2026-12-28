--!strict
-- One frame for everything on the curved city: origin = middle of a front at its foot; z goes into the building, the
-- street is at negative z, y up, +x is to the LEFT of someone who faces the front. See docs/MAP_SWEEP.md.
-- Never use kit.box, kit.stair, kit.cells or kit.look for turned things; use this.
local r = require("@lune/roblox")

local V, CF = r.Vector3, r.CFrame

local Frame = {}

-- The frame at the centre of a lot's circle whose +z points out at `degrees`.
function Frame.at(c: { number }?, degrees: number): any
	local x = if c then c[1] else 0
	local z = if c then c[2] else 0
	return CF.new(x, 0, z) * CF.Angles(0, math.rad(90 - degrees), 0)
end

-- How wide a piece turned by `step` degrees is at radius r.
function Frame.chord(radius: number, step: number): number
	return 2 * radius * math.tan(math.rad(step) / 2)
end

-- The front of piece i of an arc, "in" (facing the circle's centre) or "out".
function Frame.piece(lot: any, i: number, side: string, y: number): any
	local frame = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step)
	if side == "out" then
		return frame * CF.new(0, y, lot.r1) * CF.Angles(0, math.pi, 0)
	end
	return frame * CF.new(0, y, lot.r0)
end

-- A straight lot's front; on an arc the middle piece.
function Frame.front(lot: any, side: string, y: number): any
	if lot.kind == "arc" then
		return Frame.piece(lot, math.ceil(lot.n / 2), side, y)
	end
	local frame = Frame.at(lot.c, lot.a)
	if side == "out" then
		return frame * CF.new(0, y, lot.r0 + lot.l) * CF.Angles(0, math.pi, 0)
	end
	return frame * CF.new(0, y, lot.r0)
end

-- A group with a "/" (`<lot>/<i>`) is one Model of its own, with its frame and kind, ready for destruction later.
local models: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any
local function home(k: any, part: any, group: string, origin: any, kind: string?)
	if not group:find("/") then
		return
	end
	local list = models[k]
	if not list then
		list = {}
		models[k] = list
	end
	local model = list[group]
	if not model then
		model = k.I.new("Model")
		model.Name = group
		model:SetAttribute("Origin", origin)
		model:SetAttribute("Kind", kind or "building")
		model.Parent = k.unit
		list[group] = model
	end
	part.Parent = model
end

-- One part at a world CFrame.
function Frame.part(
	k: any,
	group: string,
	name: string,
	size: any,
	at: any,
	rgb: { number },
	options: any?,
	origin: any?,
	kind: string?
): any
	local where = if group:find("/") then "pieces" else group
	local part = k.part(where, name, { size.X, size.Y, size.Z }, at, rgb, options)
	home(k, part, group, origin or at, kind)
	return part
end

-- put(name, x0, y0, z0, x1, y1, z1, rgb, options?): a box in the frame's own space.
function Frame.put(k: any, frame: any, group: string)
	return function(name: string, x0, y0, z0, x1, y1, z1, rgb: { number }, options: any?): any
		local size = V.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
		local at = frame * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		return Frame.part(k, group, name, size, at, rgb, options, frame)
	end
end

-- A solid slanted end. `at` is in the frame.
function Frame.wedge(
	k: any,
	frame: any,
	group: string,
	name: string,
	size: any,
	at: any,
	rgb: { number },
	options: any?
): any
	local o = if options then table.clone(options) else {}
	o.class = "WedgePart"
	return Frame.part(k, group, name, size, frame * at, rgb, o, frame)
end

-- Stairs from the frame at their low end, climbing towards +z: an invisible slope carries, the steps lie below it.
function Frame.stair(
	k: any,
	frame: any,
	group: string,
	rise: number,
	run: number,
	wide: number,
	rgb: { number }
)
	local tread = run / rise
	local put = Frame.put(k, frame, group)
	for i = 1, rise do
		put("stair", -wide / 2, 0, (i - 1) * tread, wide / 2, i - 0.5, i * tread, rgb, { solid = false })
	end
	Frame.wedge(
		k,
		frame,
		group,
		"stair slope",
		V.new(wide, rise, run),
		CF.new(0, rise / 2, run / 2),
		rgb,
		{ clear = 1, shadow = false }
	)
end

-- Curved ground, roads and ramps: n slabs, 3 thick, their tops going from y0 to y1.
function Frame.deck(
	k: any,
	c: { number }?,
	r0: number,
	r1: number,
	a0: number,
	step: number,
	n: number,
	y0: number,
	y1: number,
	group: string,
	rgb: { number }
): { any }
	local parts = {}
	local rise = (y1 - y0) / n
	local tilt = -math.atan2(rise, Frame.chord((r0 + r1) / 2, step)) -- x runs towards smaller angles
	local long = Frame.chord(r1, step) / math.cos(tilt)
	for i = 1, n do
		local frame = Frame.at(c, a0 + (i - 0.5) * step)
			* CF.new(0, y0 + (i - 0.5) * rise, 0)
			* CF.Angles(0, 0, tilt)
		table.insert(parts, Frame.put(k, frame, group)("deck", -long / 2, -3, r0, long / 2, 0, r1, rgb))
	end
	return parts
end

return Frame
