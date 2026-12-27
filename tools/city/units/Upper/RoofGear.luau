--!strict
-- Gear on every roof under y 130 around what stands there already: air-conditioner boxes, a tank, a dish, pipe runs
-- and a mast. Nothing collides, and the two halves are alike, since blocks come in turned pairs.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local SkyTraffic = require("../../../../src/shared/Config/SkyTraffic")

local TOP = 130
local CASE, SHADE, PIPE = { 118, 120, 122 }, { 46, 50, 58 }, { 96, 82, 72 }
local TANK, DISH, MAST = { 126, 92, 70 }, { 168, 166, 158 }, { 56, 60, 70 }
local METAL = { material = "Metal", solid = false, shadow = false }
local CAST = { material = "Metal", solid = false }

return function(k: Kit.Kit)
	local box, part, CF = k.box, k.part, k.CF
	local taken: { { number } } = {} -- x0, z0, x1, z1, y0, y1 of what stands on roofs already
	-- Every unit built before this one too: towers' bridges and lower roofs reach over some blocks.
	for _, p in (k.unit.Parent or k.unit):GetDescendants() do
		if p:IsA("BasePart") and p.CFrame.Position.Y > Layout.UP + 8 then
			local cf, s = p.CFrame, p.Size / 2
			local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
			local ex = math.abs(rx.X) * s.X + math.abs(ry.X) * s.Y + math.abs(rz.X) * s.Z
			local ey = math.abs(rx.Y) * s.X + math.abs(ry.Y) * s.Y + math.abs(rz.Y) * s.Z
			local ez = math.abs(rx.Z) * s.X + math.abs(ry.Z) * s.Y + math.abs(rz.Z) * s.Z
			local q = cf.Position
			table.insert(taken, { q.X - ex, q.Z - ez, q.X + ex, q.Z + ez, q.Y - ey, q.Y + ey })
		end
	end

	for index, b in Layout.blocks do
		local deck = b.top - 3 + 1.85
		if b.top <= Layout.UP or deck > TOP then
			continue
		end
		local twin = (index - 1) % 2 == 1
		local i = (index + 1) // 2
		-- Worked out on the north block and turned half round for the south one.
		local s = if twin then -1 else 1
		local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
		if twin then
			x0, z0, x1, z1 = -b.box[3], -b.box[4], -b.box[1], -b.box[2]
		end
		local placed = 0
		local function free(ax: number, az: number, bx: number, bz: number, high: number): boolean
			local wx0, wx1 = math.min(s * ax, s * bx), math.max(s * ax, s * bx)
			local wz0, wz1 = math.min(s * az, s * bz), math.max(s * az, s * bz)
			if not Lib.clear(wx0, deck, wz0, wx1, deck + high, wz1) then
				return false
			end
			-- The steam vents of the sky layer stand on open spots of these roofs.
			for _, v in SkyTraffic.vents do
				if wx0 < v[1] + 3 and wx1 > v[1] - 3 and wz0 < v[3] + 3 and wz1 > v[3] - 3 then
					return false
				end
			end
			for _, t in taken do
				if
					wx0 < t[3] + 0.3
					and wx1 > t[1] - 0.3
					and wz0 < t[4] + 0.3
					and wz1 > t[2] - 0.3
					and deck + 0.2 < t[6]
					and deck + high > t[5]
				then
					return false
				end
			end
			return true
		end
		-- The first free place for a footprint, searched from a point that differs from roof to roof.
		local function place(w: number, d: number, high: number): (number?, number?)
			local nx, nz = math.floor((x1 - x0 - 5 - w) / 2.5), math.floor((z1 - z0 - 5 - d) / 2.5)
			if nx < 0 or nz < 0 then
				return nil, nil
			end
			local cells = (nx + 1) * (nz + 1)
			local from = math.floor(Lib.noise(i, placed) * cells)
			for n = 0, cells - 1 do
				local c = (from + n) % cells
				local x, z = x0 + 2.5 + c % (nx + 1) * 2.5, z0 + 2.5 + c // (nx + 1) * 2.5
				if free(x, z, x + w, z + d, high) then
					placed += 1
					local wx0, wx1 = math.min(s * x, s * (x + w)), math.max(s * x, s * (x + w))
					local wz0, wz1 = math.min(s * z, s * (z + d)), math.max(s * z, s * (z + d))
					table.insert(taken, { wx0, wz0, wx1, wz1, deck, deck + high })
					return x, z
				end
			end
			return nil, nil
		end
		local function b3(
			name: string,
			ax: number,
			y0: number,
			az: number,
			bx: number,
			y1: number,
			bz: number,
			rgb: { number },
			o: Kit.Options?
		)
			box(
				"UpperRoofs",
				name,
				math.min(s * ax, s * bx),
				deck + y0,
				math.min(s * az, s * bz),
				math.max(s * ax, s * bx),
				deck + y1,
				math.max(s * az, s * bz),
				rgb,
				o or METAL
			)
		end

		-- A mast 20 to 40 high, with two cross arms and a lamp.
		local tall = 20 + (i * 7) % 21
		local x, z = place(1.6, 1.6, tall)
		if x and z then
			b3("mast", x + 0.55, 0, z + 0.55, x + 1.05, tall, z + 1.05, MAST, CAST)
			b3("mast foot", x, 0, z, x + 1.6, 0.8, z + 1.6, SHADE)
			b3("mast arm", x - 0.8, tall - 4, z + 0.65, x + 2.4, tall - 3.6, z + 0.95, MAST)
			b3("mast arm", x + 0.65, tall - 8, z - 0.6, x + 0.95, tall - 7.6, z + 2.2, MAST)
			b3("mast lamp", x + 0.4, tall, z + 0.4, x + 1.2, tall + 0.8, z + 1.2, { 190, 80, 40 }, Lib.GLOW)
		end
		-- One tank on a stand.
		x, z = place(5, 5, 8)
		if x and z then
			for _, u in { 0.6, 3.9 } do
				b3("gear stand", x + u, 0, z + 0.6, x + u + 0.5, 2, z + 4.4, SHADE)
			end
			b3("gear tank", x + 0.4, 2, z + 0.4, x + 4.6, 6.6, z + 4.6, TANK, CAST)
			b3("gear tank cap", x + 0.1, 6.6, z + 0.1, x + 4.9, 7.1, z + 4.9, SHADE)
		end
		-- A dish on a post, tipped towards the low sun.
		x, z = place(4, 4, 6)
		if x and z then
			b3("dish post", x + 1.8, 0, z + 1.8, x + 2.2, 3, z + 2.2, MAST)
			part(
				"UpperRoofs",
				"gear dish",
				{ 0.35, 4, 4 },
				CF.new(s * (x + 2), deck + 3.8, s * (z + 2)) * CF.Angles(0, 0, math.rad(-35)),
				DISH,
				{ material = "Metal", shape = "Cylinder", solid = false, shadow = false }
			)
		end
		-- Air-conditioner boxes, each with a dark fan and its own short pipe.
		for n = 1, 3 + (i % 4) do
			x, z = place(3.6, 3, 3)
			if x and z then
				local high = 1.9 + (n + i) % 3 * 0.35
				b3("ac box", x, 0, z, x + 3, high, z + 3, CASE, CAST)
				b3("ac fan", x + 0.45, high, z + 0.45, x + 2.55, high + 0.25, z + 2.55, SHADE)
				b3("ac pipe", x + 3, 0.5, z + 1.2, x + 3.6, 1, z + 1.7, PIPE)
			end
		end
		-- Two pipe runs along the roof.
		for n = 1, 2 do
			local long = math.min(14, x1 - x0 - 6)
			x, z = place(long, 0.8, 1.2)
			if x and z then
				b3("roof pipe", x, 0.35 + n * 0.02, z, x + long, 1 + n * 0.02, z + 0.65, PIPE)
				for _, u in { 0.8, long - 1.3 } do
					b3("pipe shoe", x + u, 0, z - 0.1, x + u + 0.5, 0.35, z + 0.75, SHADE)
				end
			end
		end
	end
end
