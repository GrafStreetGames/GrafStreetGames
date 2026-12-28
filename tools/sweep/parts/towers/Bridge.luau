--!strict
-- A bridge between two towers: closed (a block with a row of slots and lit rooms) or a foot bridge's two sides.
local r = require("@lune/roblox")

local Frame = require("../../frame")
local Skin = require("./Skin")

local CF, Angles = r.CFrame.new, r.CFrame.Angles

export type Spec =
	{ from: any, to: any, y0: number, y1: number, wide: number, kind: string, tint: { number }? }

-- `from` and `to` are the ends of the middle line, already inside the towers; only their x and z count.
return function(k: any, spec: Spec, count: { n: number })
	local a, b = spec.from.Position, spec.to.Position
	local dx, dz = b.X - a.X, b.Z - a.Z
	local long = math.sqrt(dx * dx + dz * dz)
	local frame = CF((a.X + b.X) / 2, 0, (a.Z + b.Z) / 2) * Angles(0, math.atan2(-dz, dx), 0)
	local put = Frame.put(k, frame, "bridges")
	local function box(name, x0, y0, z0, x1, y1, z1, colour, more)
		count.n += 1
		local rgb, options = Skin.paint(colour, more)
		if options.rgb then
			rgb, options.rgb = options.rgb, nil
		end
		put(name, x0, y0, math.min(z0, z1), x1, y1, math.max(z0, z1), rgb, options)
	end
	local h, w, y0, y1 = long / 2, spec.wide / 2, spec.y0, spec.y1
	local line = { rgb = spec.tint, solid = false, shadow = false }
	if spec.kind == "foot" then
		for _, s in { 1, -1 } do
			box("bridge side", -h, y0, s * w, h, y0 + 4, s * (w - 1), "deep")
			box("bridge line", -h + 1, y0 + 0.3, s * (w + 0.45), h - 1, y0 + 0.75, s * w, "line", line)
		end
		return
	end
	local mid = (y0 + y1) / 2
	local sill, head = mid - 1.6, mid + 1.6
	box("bridge", -h, y0, -w, h, sill, w, "steel")
	box("bridge", -h, head, -w, h, y1, w, "steel")
	box("bridge core", -h, sill, -w + 3, h, head, w - 3, "room")
	box("bridge under", -h, y0 - 0.6, -w, h, y0, w, "deep", { shadow = false })
	box("bridge cap", -h, y1, -w + 1, h, y1 + 1, w - 1, "deep", { shadow = false })
	local bays = math.max(3, math.floor(long / 10))
	local step = long / bays
	for _, s in { 1, -1 } do
		box("bridge line", -h + 1, y0 - 1.05, s * (w - 2), h - 1, y0 - 0.6, s * (w - 2.45), "line", line)
		for i = 1, bays do
			local u0, u1 = -h + (i - 1) * step, -h + i * step
			box("mullion", u0, sill, s * (w - 3), u0 + 1.2, head, s * w, "deep", { shadow = false })
			if (i + (if s > 0 then 0 else 1)) % 3 == 2 then
				box(
					"window",
					u0 + 1.2,
					sill,
					s * (w - 0.3),
					u1,
					head,
					s * (w - 0.1),
					"clear",
					{ shadow = false }
				)
				box(
					"room lamp",
					u0 + 3,
					head - 0.35,
					s * (w - 2.6),
					u1 - 2,
					head - 0.1,
					s * (w - 1.4),
					"lamp",
					line
				)
			else
				box(
					"window",
					u0 + 1.2,
					sill,
					s * (w - 3),
					u1,
					head,
					s * (w - 0.2),
					"glass",
					{ shadow = false }
				)
			end
		end
	end
end
