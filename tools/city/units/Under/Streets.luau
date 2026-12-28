--!strict
-- What makes the old streets dense: sign gantries across them, blade signs out of the walls, and depth on the walls
-- above head height (balconies, cooling boxes, pipes, awnings, rows of windows, cables). Below, only flat paint and
-- joints, so that nothing sticks into a route or a wall run. Nothing here collides. The west half is built and turned
-- by 180 degrees for the other team.
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Settle = require("./settle")
local Shared = require("./shared")
local Smooth = require("../../smooth")

local SPACING = 42 -- between two gantries along a street
-- The street lines. The first pair are the long streets, hung full; on the others every second place is taken.
local LONG = { 240 }
local OTHER = { 94, 300, 360, 402 }
local TOP = 19.6 -- the lower chord of a gantry; signs hang from it
local NEONS = { "amber", "pink", "mint", "white" }
local CLOTH = { { 176, 62, 52 }, { 46, 130, 134 }, { 188, 132, 52 }, { 96, 100, 112 } }
local UNIT = { { 150, 156, 168 }, { 116, 108, 100 }, { 96, 120, 128 } }
local LIT = { { 176, 128, 76 }, { 88, 140, 148 }, { 190, 160, 110 } }
local DARK = { 22, 26, 38 }
local PALE = { 168, 172, 186 }

return function(k: Kit.Kit)
	local WAY, FLIP, hash = Layout.WAY, Layout.FLIP, Shared.hash
	local UNDER = Layout.UNDER
	local metal: Kit.Options = { material = "Metal", solid = false, shadow = false }

	-- What stood before this piece, to tell its own parts from the others at the end.
	local before: { [any]: boolean } = {}
	for _, item in k.unit.Parent:GetDescendants() do
		if item:IsA("BasePart") then
			before[item] = true
		end
	end

	-- The walls and fronts that stand already, as boxes: flat work only goes where the wall is whole and bare, never
	-- across a doorway, a shop room or a front.
	local walls, fronts = {}, {}
	for _, item in k.unit:GetDescendants() do
		-- Doorways and back passages of the shop rooms stay clear: their unseen markers count as fronts, with a margin.
		local mouth = item:IsA("BasePart") and (item:HasTag("ShopRoom") or item.Name == "shop passage")
		if item:IsA("BasePart") and item.CFrame.Position.Y < 16 and (mouth or item.Transparency < 0.9) then
			local cf, size = item.CFrame, item.Size
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local hx = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2
			local hy = (math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z) / 2
			local hz = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2
			local p = cf.Position
			local box = { p.X - hx, p.Y - hy, p.Z - hz, p.X + hx, p.Y + hy, p.Z + hz }
			if mouth then
				local m = 1.6
				table.insert(fronts, { box[1] - m, box[2], box[3] - m, box[4] + m, box[5] + m, box[6] + m })
			elseif item.CanCollide then
				table.insert(walls, box)
			elseif item.Name ~= "cladding" then
				table.insert(fronts, box)
			end
		end
	end
	local function covered(list, x: number, y: number, z: number): boolean
		for _, q in list do
			if x > q[1] and x < q[4] and y > q[2] and y < q[5] and z > q[3] and z < q[6] then
				return true
			end
		end
		return false
	end
	local function bare(face: string, plane: number, a0: number, a1: number, y0: number, y1: number): boolean
		local n = WAY[face]
		for i = 0, math.ceil((a1 - a0) / 0.5) do
			local a = math.min(a0 + i * 0.5, a1)
			for _, y in { y0 + 0.05, (y0 + y1) / 2, y1 - 0.05 } do
				local function at(d: number): (number, number, number)
					if n[1] ~= 0 then
						return plane + n[1] * d, y, a
					end
					return a, y, plane + n[2] * d
				end
				local bx, by, bz = at(-0.2)
				local fx, fy, fz = at(0.12)
				if not covered(walls, bx, by, bz) or covered(fronts, fx, fy, fz) then
					return false
				end
			end
		end
		return true
	end

	-- Where signs already are: those of the plan and the blades.
	local taken: { { number } } = {}
	for _, s in Layout.signs do
		table.insert(taken, { s.at[1], s.at[2] })
	end
	local home = k.unit:FindFirstChild("LiveSigns")
	if home then
		for _, c in home:GetChildren() do
			local p = c:GetAttribute("Centre")
			table.insert(taken, { p.X, p.Z })
		end
	end
	local function clear(x: number, z: number, r: number): boolean
		for _, t in taken do
			if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then
				return false
			end
		end
		return true
	end

	-- The first wall from a point of the open street, going in steps of x.
	local function reach(x: number, z: number, way: number): number?
		for d = 0.5, 44, 0.5 do
			if Layout.hit(Layout.solidLow, x + way * d, z, 0) then
				return x + way * (d - 0.5)
			end
		end
		return nil
	end

	-- One place for a gantry, on the west half or at z 0; `turn` -1 builds its twin.
	local function gantry(x0: number, x1: number, z: number, seed: number, turn: number)
		local function beam(name, a: number, b: number, y0: number, y1: number, half: number, rgb)
			k.box(
				"UnderStreets",
				name,
				turn * a,
				y0,
				turn * z - half,
				turn * b,
				y1,
				turn * z + half,
				rgb,
				metal
			)
		end
		beam("chord", x0, x1, TOP, TOP + 0.4, 0.3, Shared.STEEL)
		beam("chord", x0, x1, 21.6, 22, 0.25, Shared.TRIM)
		local wide = x1 - x0
		local bays = math.max(2, math.floor(wide / 6))
		for i = 0, bays do
			local x = x0 + 0.2 + i * (wide - 0.4) / bays
			beam("strut", x - 0.15, x + 0.15, TOP + 0.4, 21.6, 0.15, Shared.STEEL)
			if i % 3 == 1 then
				beam("hanger", x - 0.12, x + 0.12, 22, UNDER, 0.12, Shared.TRIM)
			end
		end
		for _, e in { x0, x1 - 0.7 } do
			beam("shoe", e, e + 0.7, TOP - 0.7, 22.4, 0.5, Shared.TRIM)
		end
		-- Signs side by side, spread over the span.
		-- Few and large: each a picture that reads from far down the street.
		local count = math.clamp(math.floor(wide / 11), 1, 3)
		local slot = (wide - 2) / count
		for i = 1, count do
			local h = hash(seed + i * 7, z)
			local upright = h > 0.62
			local w = if upright then 4.5 + (i % 2) * 0.5 else 7.5 + math.floor(h * 6) * 0.5
			w = math.min(w, slot - 0.8)
			if w < 2.6 then
				continue
			end
			local high = if upright then 6.5 else 4.5 + math.floor(hash(i, seed) * 3) * 0.5
			local x = x0 + 1 + (i - 0.5) * slot + (hash(seed, i) - 0.5) * (slot - w - 0.6)
			LiveSigns.place(k, "panel", {
				face = if (seed + i) % 2 == 0 then "+z" else "-z",
				x = turn * x,
				y = TOP - 0.2 - high / 2,
				z = turn * z + (if i % 2 == 0 then 0.04 else -0.04),
			}, {
				colour = NEONS[(seed + i) % #NEONS + 1],
				wide = w,
				high = high,
				pattern = if (seed + i) % 11 == 0
					then "buzz"
					elseif (seed + i) % 5 == 0 then "chase"
					else "steady",
			})
		end
		-- A broken centre line from here to the next one.
		if wide >= 24 then
			for i = 0, 3 do
				local x, za = (x0 + x1) / 2, z + 11 + i * 7
				if Layout.floorKind(turn * x, turn * za) ~= nil and not Layout.dug(x, za) then
					k.box(
						"UnderStreets",
						"dash",
						turn * (x - 0.3),
						0.02,
						turn * za,
						turn * (x + 0.3),
						0.05,
						turn * (za + 3.4),
						PALE,
						Shared.DECOR
					)
				end
			end
		end
		-- Road paint under it: a crossing, which the eye reads as a street and not as a floor.
		for i = 0, math.floor((wide - 4) / 3.2) do
			local x = x0 + 2 + i * 3.2
			if Layout.floorKind(turn * x, turn * (z + 4)) ~= nil and not Layout.dug(x, z + 4) then
				k.box(
					"UnderStreets",
					"crossing",
					turn * x,
					0.02,
					turn * (z + 2),
					turn * (x + 1.6),
					0.05,
					turn * (z + 7),
					PALE,
					Shared.DECOR
				)
			end
		end
	end

	local function free(x0: number, x1: number, z: number): boolean
		if Layout.gateZone(x0 + 1, z, 9) or Layout.gateZone(x1 - 1, z, 9) then
			return false
		end
		for x = x0, x1, 2 do
			if Layout.hit(Layout.wells, x, z, 2) then
				return false
			end
		end
		return true
	end

	local seed = 0
	for rank, list in { LONG, OTHER } do
		for _, line in list do
			for _, side in { -1, 1 } do
				for n = 0, 10 do
					local z = -n * SPACING * rank
					if z < -440 or (n == 0 and side > 0) then
						continue
					end
					-- The open spot nearest to the line.
					local at: number? = nil
					for _, off in { 0, -4, 4, -8, 8, -12, 12, -18, 18 } do
						if not Layout.hit(Layout.solidLow, side * line + off, z, 1) then
							at = side * line + off
							break
						end
					end
					if not at then
						continue
					end
					local x0, x1 = reach(at, z, -1), reach(at, z, 1)
					if not x0 or not x1 or x1 - x0 < 14 or x1 - x0 > 64 or not free(x0, x1, z) then
						continue
					end
					-- Two lines may find the same street.
					if not clear((x0 + x1) / 2, z, 16) then
						continue
					end
					table.insert(taken, { (x0 + x1) / 2, z })
					seed += 1
					gantry(x0, x1, z, seed, 1)
					gantry(x0, x1, z, seed, -1)
				end
			end
		end
	end

	-- The walls. A bay of the west half, and its twin.
	local function long(run: Shared.Bay): boolean
		local x = math.abs(run.x)
		return (run.face == "+x" or run.face == "-x") and x > 188 and x < 290
	end
	local _, runs = Shared.walls()
	for index, run in runs do
		if not (run.z < 0 or (run.z == 0 and run.x < 0)) or Smooth.front(run) then
			continue
		end
		local main = long(run)
		local close = main or Layout.radius(run.x, run.z) < 215 or Layout.court(run.x, run.z) < 100
		local n = WAY[run.face]
		local a0, a1 = run.at - run.wide / 2, run.at + run.wide / 2
		local twins = {
			{ face = run.face, plane = run.plane, sign = 1 },
			{ face = FLIP[run.face], plane = -run.plane, sign = -1 },
		}
		local function on(name, from, to, y0, y1, d0, d1, rgb, options: Kit.Options?, where: string?)
			for _, t in twins do
				local p0, p1 = from * t.sign, to * t.sign
				Shared.slab(
					k,
					where or "UnderStreets",
					name,
					t,
					math.min(p0, p1),
					math.max(p0, p1),
					y0,
					y1,
					d0,
					d1,
					rgb,
					options or Shared.DECOR
				)
			end
		end
		-- Flat work below head height, only on bare wall.
		-- Each side is asked for itself: the shop rooms of the two halves are not all alike.
		local function flat(name, from, to, y0, y1, d0, d1, rgb)
			for _, t in twins do
				local p0, p1 = math.min(from * t.sign, to * t.sign), math.max(from * t.sign, to * t.sign)
				if bare(t.face, t.plane, p0, p1, y0, y1) then
					Shared.slab(k, "UnderStreets", name, t, p0, p1, y0, y1, d0, d1, rgb, Shared.DECOR)
				end
			end
		end
		local function at3(at: number, d: number): (number, number)
			if n[1] ~= 0 then
				return run.plane + n[1] * d, at
			end
			return at, run.plane + n[2] * d
		end
		-- A tower's wall stays nearly flat where it can be touched; high up it may carry a little.
		local deep = if run.tower then 0.7 else 1
		local step = if main then 10.5 elseif close then 14 else 22
		local m = 0
		for at = a0 + step / 2, a1 - step / 2 + 0.01, step do
			m += 1
			local h = hash(at + run.plane * 3, index)
			local x, z = at3(at, 1.5)
			if not clear(x, z, 4.5) or Layout.gateZone(x, z, 3) then
				continue
			end
			local kind = math.floor(h * 4)
			local rgb = UNIT[(m + index) % #UNIT + 1]
			if kind == 0 then
				-- A balcony with a rail and a door's light or a dark door behind it.
				on("balcony", at - 3.3, at + 3.3, 15, 15.5, 0, 2.6 * deep, Shared.CONCRETE)
				on("rail", at - 3.3, at + 3.3, 16.7, 16.95, 2.3 * deep, 2.55 * deep, Shared.STEEL, metal)
				for _, o in { -3.2, 3 } do
					on("post", at + o, at + o + 0.2, 15.5, 16.7, 2.35 * deep, 2.5 * deep, Shared.TRIM)
				end
				on(
					"balcony door",
					at - 1.3,
					at + 0.7,
					15.5,
					19,
					0.05,
					0.4,
					if h % 0.25 < 0.09 then LIT[m % 3 + 1] else DARK
				)
			elseif kind == 1 then
				-- Two cooling boxes with their fronts and a drain.
				for i, o in { -2.4, 1.1 } do
					local y = 14.2 + (i - 1) * 2.3 + h
					on("cooler", at + o - 1.4, at + o + 1.4, y, y + 2, 0, (1.2 + i * 0.3) * deep, rgb, metal)
					on(
						"cooler front",
						at + o - 0.9,
						at + o + 0.5,
						y + 0.4,
						y + 1.6,
						(1.2 + i * 0.3) * deep,
						(1.32 + i * 0.3) * deep,
						DARK
					)
					on("drain", at + o + 0.9, at + o + 1.1, 13.6, y, 0.3, 0.5, Shared.TRIM)
				end
			elseif kind == 2 then
				local cloth = CLOTH[(m + index) % #CLOTH + 1]
				on("awning", at - 3.6, at + 3.6, 15.6, 16, 0, 2.8 * deep, cloth)
				on("valance", at - 3.6, at + 3.6, 14.7, 15.6, 2.55 * deep, 2.75 * deep, cloth)
				on(
					"strip",
					at - 2.6,
					at + 2.6,
					15.35,
					15.55,
					0.4,
					0.7,
					LIT[(m + 1) % 3 + 1],
					Shared.GLOW,
					"Glow"
				)
			else
				-- Pipes up the wall, with clamps and a box.
				for i, o in { -2, -0.9, 1.7 } do
					local d = (0.5 + i * 0.25) * deep
					on(
						"pipe",
						at + o - 0.25,
						at + o + 0.25,
						13.6,
						UNDER - 0.2,
						d - 0.4,
						d,
						if i == 2 then Shared.PIPE else Shared.PIPE2,
						metal
					)
				end
				on("clamp", at - 2.5, at + 2.2, 17.4, 17.8, 0, 1.4 * deep, Shared.TRIM)
				on("junction", at - 0.3, at + 1.1, 14.4, 16.4, 0, 1.1 * deep, rgb, metal)
			end
			-- A pair of windows high up in one frame. About three in ten are lit.
			on("window frame", at - 3.2, at + 3.2, 19.3, 23, 0, 0.36, Shared.TRIM)
			for i, o in { -1.6, 1.6 } do
				local lit = hash(at + i * 11, run.plane + index) < 0.3
				on(
					"window",
					at + o - 1.2,
					at + o + 1.2,
					19.8,
					22.6,
					0.05,
					0.44,
					if lit then LIT[(m + i + index) % 3 + 1] else DARK,
					if lit then Shared.GLOW else { material = "Glass", solid = false, shadow = false },
					if lit then "Glow" else "UnderStreets"
				)
			end
			-- Flat work below: a pale framed plate, a dark hatch or a row of vent slots, never further out than 0.2.
			if close and not run.tower then
				local low = math.floor(hash(index, at) * 3)
				if low == 0 then
					flat("notice", at - 1.6, at + 0.4, 3.4, 6.6, 0, 0.14, PALE)
					for i = 0, 2, 2 do
						flat(
							"notice line",
							at - 1.3,
							at + 0.1 - (i % 2) * 0.5,
							4 + i * 0.6,
							4.25 + i * 0.6,
							0.14,
							0.18,
							DARK
						)
					end
				elseif low == 1 then
					for i = 0, 2 do
						flat("slot", at - 1.5 + i * 1.2, at - 0.95 + i * 1.2, 1.8, 3.8, 0, 0.16, Shared.TRIM)
					end
				else
					flat("band", at - 3.5, at + 3.5, 9.6, 10, 0, 0.22, Shared.FOOT)
					flat("tag", at + 1, at + 2.6, 8.4, 9.6, 0, 0.12, CLOTH[m % #CLOTH + 1])
				end
			end
		end
		-- Joints in the wall below, and one bundle of cable sagging along it.
		if close then
			for at = a0 + 3, a1 - 2, 4.5 do
				flat("seam", at - 0.08, at + 0.08, 1.5, 12.8, 0, 0.11, Shared.TRIM)
			end
		end
		-- Courses across the wall below, at two heights.
		if close and run.wide >= 6 then
			for _, y in { 5.3, 10.4 } do
				for from = a0 + 0.4, a1 - 1, 4 do
					flat("course", from, math.min(from + 4, a1 - 0.4), y, y + 0.14, 0, 0.13, Shared.TRIM)
				end
			end
		end
		if run.wide >= 10 then
			on("trunk", a0 + 0.3, a1 - 0.3, 13.55, 14.1, 0.1, 0.75 * deep, DARK)
		end
		-- Blade signs, one about every 20 studs.
		local every = if main then 20 else 44
		for at = a0 + every / 2, a1 - 4, every do
			local x, z = at3(at, 2.4)
			if
				not (main or close)
				or not clear(x, z, 8)
				or Layout.gateZone(x, z, 5)
				or Layout.hit(Layout.wells, x, z, 2)
			then
				continue
			end
			seed += 1
			local high = 5 + math.floor(hash(at, run.plane) * 3)
			local wide = 3
			for _, t in twins do
				local q = at * t.sign
				local d = 0.9 + wide / 2
				local px = if n[1] ~= 0 then t.plane + WAY[t.face][1] * d else q
				local pz = if n[1] ~= 0 then q else t.plane + WAY[t.face][2] * d
				LiveSigns.place(k, "panel", {
					face = if n[1] ~= 0 then "+z" else "+x",
					x = px,
					y = 14.6 + high / 2,
					z = pz,
				}, {
					colour = NEONS[seed % #NEONS + 1],
					wide = wide,
					high = high,
					lit = seed % 3 ~= 0,
					pattern = if seed % 7 == 0 then "chase" else "steady",
				})
			end
			for _, y in { 15.2, 13.8 + high } do
				on("arm", at - 0.15, at + 0.15, y, y + 0.3, 0, 0.9, Shared.STEEL, metal)
			end
		end
		-- Cables over the street, from this wall to the one across.
		if main then
			for at = a0 + 7, a1 - 4, 17 do
				local x, z = at3(at, 0)
				local far = if n[1] ~= 0 then reach(x + n[1] * 2, z, n[1]) else nil
				if
					not far
					or math.abs(far - x) < 10
					or math.abs(far - x) > 64
					or not free(math.min(x, far), math.max(x, far), z)
				then
					continue
				end
				for _, t in { 1, -1 } do
					local from = k.V.new(t * x, 23.2, t * z)
					local to = k.V.new(t * far, 22.4, t * (z + 3))
					local mid = (from + to) / 2 - k.V.new(0, 1.6 + hash(at, x), 0)
					for _, seg in { { from, mid }, { mid, to } } do
						local way = seg[2] - seg[1]
						k.part(
							"UnderStreets",
							"cable",
							{ 0.18, 0.18, way.Magnitude },
							k.CF.lookAt((seg[1] + seg[2]) / 2, seg[2]),
							DARK,
							Shared.DECOR
						)
					end
				end
			end
		end
	end

	-- The piers that stand in the outer streets: a sign on each end that one walks towards.
	for _, g in Layout.grid do
		local x, z, hx, hz = g[1], g[2], g[3], g[4]
		if z >= 0 or math.abs(x) < 188 or Layout.radius(x, z) > 330 then
			continue
		end
		for _, side in { -1, 1 } do
			local zz = z + side * (hz + 0.95)
			if not clear(x, zz, 5) or Layout.gateZone(x, zz, 3) or Layout.hit(Layout.solidLow, x, zz, 0) then
				continue
			end
			seed += 1
			local high = 3 + seed % 3 * 0.5
			local wide = math.clamp(hx * 2 - 0.6, 3, 6)
			for _, t in { 1, -1 } do
				LiveSigns.place(k, "panel", {
					face = "+z",
					x = t * x,
					y = 15 + high / 2,
					z = t * zz,
				}, {
					colour = NEONS[seed % #NEONS + 1],
					wide = wide,
					high = high,
					lit = seed % 3 == 0,
				})
				k.box(
					"UnderStreets",
					"arm",
					t * x - 0.3,
					15 + high / 2 - 0.2,
					t * (z + side * hz),
					t * x + 0.3,
					15 + high / 2 + 0.2,
					t * (zz - side * 0.25),
					Shared.STEEL,
					metal
				)
			end
		end
	end

	-- And their long faces: a flat sign high up and vent slots below.
	for _, g in Layout.grid do
		local x, z, hx, hz = g[1], g[2], g[3], g[4]
		if z >= 0 or math.abs(x) < 188 or Layout.radius(x, z) > 330 or hz < 3 then
			continue
		end
		for _, side in { -1, 1 } do
			local xx = x + side * (hx + 0.95)
			if not clear(xx, z, 5) or Layout.gateZone(xx, z, 3) or Layout.hit(Layout.solidLow, xx, z, 0) then
				continue
			end
			seed += 1
			for _, t in { 1, -1 } do
				LiveSigns.place(k, "panel", { face = "+x", x = t * xx, y = 16.2, z = t * z }, {
					colour = NEONS[seed % #NEONS + 1],
					wide = math.clamp(hz * 2 - 1, 3, 7),
					high = 3.5,
					lit = seed % 2 == 0,
				})
				for i = -2, 2 do
					k.box(
						"UnderStreets",
						"pier slot",
						t * (x + side * hx),
						3,
						t * (z + i * 1.1 - 0.3),
						t * (x + side * (hx + 0.16)),
						6,
						t * (z + i * 1.1 + 0.3),
						Shared.TRIM,
						Shared.DECOR
					)
				end
			end
		end
	end

	Settle.apart(k.unit.Parent, before)
end
