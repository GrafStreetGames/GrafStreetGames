--!strict
-- The four tower lifts, last of the pieces: cuts their shafts, the hall under each and the open gallery out of what
-- the other pieces built, then puts in the shaft, the car, the doors, the gallery and the roof.
local Config = require("../../../../src/shared/Config/Lifts")
local Kit = require("../../kit")
local Layout = require("../../layout")

local DARK, EDGE, PALE, FLOOR = { 42, 44, 50 }, { 68, 70, 76 }, { 150, 150, 154 }, { 164, 162, 156 }
local GLASS = { 120, 150, 170 }
local ROOF, BLOCK = { 118, 114, 112 }, { 150, 142, 132 } -- light enough that a body stands out on the roof
local FRAME, WARM, WARMWALL = { 118, 122, 130 }, { 255, 206, 150 }, { 172, 128, 92 }
-- The letters of the sign, as straight strokes in a box 0.6 wide and 1 high: from x, y to x, y.
local LETTERS = {
	L = { { 0, 0, 0, 1 }, { 0, 0, 0.6, 0 } },
	I = { { 0.3, 0, 0.3, 1 }, { 0.1, 0, 0.5, 0 }, { 0.1, 1, 0.5, 1 } },
	F = { { 0, 0, 0, 1 }, { 0, 1, 0.6, 1 }, { 0, 0.55, 0.45, 0.55 } },
	T = { { 0.3, 0, 0.3, 1 }, { 0, 1, 0.6, 1 } },
}
local ACCENT: { [string]: { number } } = {
	ORVANE = { 140, 205, 245 },
	TESSUM = { 196, 112, 34 },
	KALLUM = { 235, 96, 60 },
	BRISK = { 92, 176, 66 },
}

return function(k: Kit.Kit)
	local r, V, CF, C = k.r, k.V, k.CF, k.C

	-- Takes the box lo..hi out of every axis-aligned part built before. `keep` spares a part by name.
	-- `stagger` draws the box in a little for parts of a name, so that parts which overlap are not cut in one plane.
	local function carve(lo: any, hi: any, keep: string?, stagger: { [string]: number }?)
		local found = {}
		for _, item in k.unit.Parent:GetDescendants() do
			if item:IsA("BasePart") and not item:IsDescendantOf(k.unit) and item.Name ~= keep then
				table.insert(found, item)
			end
		end
		for _, item in found do
			local cf, size = item.CFrame, item.Size
			local x, y, z = cf.RightVector, cf.UpVector, cf.LookVector
			local half = V.new(
				math.abs(x.X) * size.X + math.abs(y.X) * size.Y + math.abs(z.X) * size.Z,
				math.abs(x.Y) * size.X + math.abs(y.Y) * size.Y + math.abs(z.Y) * size.Z,
				math.abs(x.Z) * size.X + math.abs(y.Z) * size.Y + math.abs(z.Z) * size.Z
			) / 2
			local a = { cf.Position.X - half.X, cf.Position.Y - half.Y, cf.Position.Z - half.Z }
			local b = { cf.Position.X + half.X, cf.Position.Y + half.Y, cf.Position.Z + half.Z }
			local inset = stagger and stagger[item.Name] or 0
			local from = { lo.X + inset, lo.Y + inset, lo.Z + inset }
			local to = { hi.X - inset, hi.Y - inset, hi.Z - inset }
			local over = true
			for i = 1, 3 do
				if a[i] >= to[i] - 0.02 or b[i] <= from[i] + 0.02 then
					over = false
				end
			end
			if not over then
				continue
			end
			-- A small thing that only decorates goes whole: slices of it would lie in one plane.
			if not item.CanCollide and math.max(size.X, size.Y, size.Z) <= 8 then
				item:Destroy()
				continue
			end
			local straight = true
			for _, v in { x, y, z } do
				if math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 0.999 then
					straight = false
				end
			end
			if not straight or not item:IsA("Part") or item.Shape ~= r.Enum.PartType.Block then
				-- A slanted or round thing that reaches in goes as a whole if nothing can stand on it.
				if item.CanCollide then
					print(`  lifts: {item:GetFullName()} reaches into a shaft and was left`)
				else
					item:Destroy()
				end
				continue
			end
			local rest = {}
			for i = 1, 3 do
				if a[i] < from[i] then
					local top = table.clone(b)
					top[i] = from[i]
					table.insert(rest, { table.clone(a), top })
					a[i] = from[i]
				end
				if b[i] > to[i] then
					local bottom = table.clone(a)
					bottom[i] = to[i]
					table.insert(rest, { bottom, table.clone(b) })
					b[i] = to[i]
				end
			end
			for _, piece in rest do
				local p, q = piece[1], piece[2]
				local whole = V.new(q[1] - p[1], q[2] - p[2], q[3] - p[3])
				if math.min(whole.X, whole.Y, whole.Z) < 0.05 then
					continue
				end
				local made = item:Clone()
				made.Size = V.new(
					math.abs(x.X) * whole.X + math.abs(x.Y) * whole.Y + math.abs(x.Z) * whole.Z,
					math.abs(y.X) * whole.X + math.abs(y.Y) * whole.Y + math.abs(y.Z) * whole.Z,
					math.abs(z.X) * whole.X + math.abs(z.Y) * whole.Y + math.abs(z.Z) * whole.Z
				)
				made.CFrame = cf.Rotation + V.new((p[1] + q[1]) / 2, (p[2] + q[2]) / 2, (p[3] + q[3]) / 2)
				made.Parent = item.Parent
			end
			item:Destroy()
		end
	end

	local moving = k.unit.Parent
	-- Neon this large blooms white in the dark.
	local function dim(c: { number }): { number }
		return { c[1] * 0.55, c[2] * 0.55, c[3] * 0.55 }
	end

	for _, t in Layout.towers do
		local set = (Config.towers :: any)[t.name]
		local stops = Config.stops(t.name)
		local accent = ACCENT[t.name]
		local side = set.side
		local cx, cz = (t.box[1] + t.box[3]) / 2, (t.box[2] + t.box[4]) / 2
		local mx = cx + side * set.at
		local H, D = Config.hole, Config.doorHalf
		local roof, gallery = set.roof, set.gallery
		local top = roof + Config.height + 2

		-- The shaft stands this far out from the middle of the tower; the rectangle of the roof is the tower's own.
		local inset = 14
		local rx0, rx1 = t.box[1] + inset, t.box[3] - inset
		local rz0, rz1 = t.box[2] + inset, t.box[4] - inset
		if t.name == "ORVANE" then
			rx0, rz0, rz1 = rx0 + 7, rz0 + 7, rz1 - 7
		elseif t.name == "KALLUM" then
			rx1, rz0, rz1 = rx1 - 8, rz0 + 11, rz1
		elseif t.name == "BRISK" then
			rx0, rz0, rz1 = rx0 + 5, rz0 + 8.3, rz1 - 8.3
		else
			rx1 = cx - 10
		end
		if t.name == "KALLUM" then
			rz0, rz1 = t.box[2] + inset + 11, t.box[4] - inset
		end

		-- The gallery and the roof deck first, then the hall and the shaft through everything.
		carve(V.new(rx0, gallery - 2, rz0), V.new(rx1, roof, rz1), "corner")
		-- The hall under the tower: along the outer side of the shaft, out to the notch or the tower's edge.
		local way = if cz < 0 then -1 else 1
		local edge = if way < 0 then t.box[2] else t.box[4]
		if t.notch then
			edge = if way < 0 then t.notch[4] else t.notch[2]
		end
		-- TESSUM's notch and BRISK's lie towards the middle of the map, so their halls run that way.
		if t.notch then
			way = -way
		end
		local hx0, hx1 = mx + side * H, mx + side * (H + 12)
		hx0, hx1 = math.min(hx0, hx1), math.max(hx0, hx1)
		local back = cz - way * H
		local hz0, hz1 = math.min(back, edge), math.max(back, edge)
		local past = edge + way * 3
		-- Screens in the hall's wall lose a hair less than their frames, so that no two cuts lie in one plane.
		local back_ = { ["alive back"] = 0.05 }
		carve(V.new(hx0, 0.9, math.min(back, past)), V.new(hx1, 12, math.max(back, past)), nil, back_)
		carve(V.new(mx - H, 0.9, cz - H), V.new(mx + H, top, cz + H), nil, back_)

		-- A hair inside the tower's own corners, so that no two faces share a plane.
		rx0, rz0, rx1, rz1 = rx0 + 0.04, rz0 + 0.04, rx1 - 0.04, rz1 - 0.04

		local function box(name, x0, y0, z0, x1, y1, z1, rgb, material: string?, solid: boolean?)
			return k.box(
				"Lifts",
				name,
				math.min(x0, x1),
				y0,
				math.min(z0, z1),
				math.max(x0, x1),
				y1,
				math.max(z0, z1),
				rgb,
				{
					material = material or "Metal",
					solid = solid,
					far = true,
				}
			)
		end
		local function glow(name, x0, y0, z0, x1, y1, z1, rgb)
			local made = box(name, x0, y0, z0, x1, y1, z1, dim(rgb or accent), "Neon", false)
			made.CastShadow = false
			return made
		end
		local function lamp(x, y, z, rgb, range: number)
			-- A small lens in a dark housing: the light does the work, not a glowing plate.
			box("lift lamp case", x - 0.8, y + 0.1, z - 0.8, x + 0.8, y + 0.32, z + 0.8, DARK, "Metal", false)
			k.light(glow("lift lamp", x - 0.35, y, z - 0.35, x + 0.35, y + 0.1, z + 0.35, rgb), rgb, range, 1)
		end

		local function tube(name, x0, y0, z0, x1, y1, z1, rgb)
			local made = box(name, x0, y0, z0, x1, y1, z1, rgb, "Neon", false)
			made.CastShadow = false
			return made
		end
		-- "LIFT" in thin tubes on a dark box. `at` is the middle of its face, `out` the way it faces.
		local function sign(at, out, tall: number)
			local face = CF.lookAt(at, at + out)
			local wide = tall * 0.6
			local step = wide + tall * 0.3
			-- The tube is as thin against its letter at every size. The small ones are seen close, so they glow less.
			local thick = math.max(tall * 0.057, 0.05)
			local colour = if tall < 2.8 then dim(accent) else accent
			local long = 3 * step + wide
			k.part(
				"Lifts",
				"lift sign",
				{ long + 0.8, tall + 0.8, 0.5 },
				face * CF.new(0, 0, 0.3),
				DARK,
				{ material = "Metal", solid = false, far = true }
			)
			for index, letter in { "L", "I", "F", "T" } do
				for _, stroke in (LETTERS :: any)[letter] do
					local u = -long / 2 + (index - 1) * step + (stroke[1] + stroke[3]) / 2 * tall
					local v = -tall / 2 + (stroke[2] + stroke[4]) / 2 * tall
					local made = k.part(
						"Lifts",
						"lift letter",
						{
							math.abs(stroke[3] - stroke[1]) * tall + thick,
							math.abs(stroke[4] - stroke[2]) * tall + thick,
							0.16,
						},
						face * CF.new(-u, v, -0.02),
						colour,
						{
							material = "Neon",
							solid = false,
							far = true,
						}
					)
					made.CastShadow = false
				end
			end
		end

		box("lift pit", mx - H, 0, cz - H, mx + H, 0.96, cz + H, DARK, "Concrete")

		-- The hall: floor, a ramp at the mouth, two fins that break the view through it, two light lines.
		box("lift hall floor", hx0, 0, hz0, hx1, 1, hz1, EDGE, "Concrete")
		local mouth = CF.lookAt(
			V.new((hx0 + hx1) / 2, 0.5, edge + way * 2),
			V.new((hx0 + hx1) / 2, 0.5, edge + way * 9)
		)
		k.part(
			"Lifts",
			"lift hall ramp",
			{ hx1 - hx0, 1, 4 },
			mouth,
			EDGE,
			{ class = "WedgePart", far = true }
		)
		local long = math.abs(edge - cz)
		for index, share in { 0.4, 0.7 } do
			local z = cz + way * (long * share + 2)
			local from = if index == 1 then hx0 + 0.04 else hx1 - 0.04
			local to = from + (if index == 1 then 4 else -4)
			box("lift hall fin", from, 1, z - 0.6, to, 12, z + 0.6, DARK)
		end
		lamp((hx0 + hx1) / 2, 11.6, cz, accent, 15)
		sign(V.new((hx0 + hx1) / 2, 10.45, edge - way * 0.1), V.new(0, 0, way), 1.6)

		-- The shaft: glass between frames, open for a door at each stop, and two light lines up its height.
		local outer, innerX = mx + side * H, mx - side * H
		local function wall(x0, z0, x1, z1, y0, y1)
			if y1 - y0 > 0.05 then
				local made = box("lift shaft", x0, y0, z0, x1, y1, z1, GLASS, "Glass")
				made.Transparency, made.CastShadow = 0.7, false
				made.CollisionGroup = Config.group
			end
		end
		for _, e in { -1, 1 } do
			local z = cz + e * H
			wall(mx - H, z - e * 0.3, mx + H, z, 0, top)
			for _, x in { mx - H + 0.3, mx + H - 0.3 } do
				box("lift frame", x - 0.35, 0, z - e * 0.7, x + 0.35, top, z - e * 0.06, DARK, "Metal", false)
			end
			local lx = mx - side * (H - 1.05)
			glow("lift line", lx - 0.08, 1, z - e * 0.5, lx + 0.08, top, z - e * 0.34)
		end
		box("lift head", mx - H - 0.5, top, cz - H - 0.5, mx + H + 0.5, top + 1.2, cz + H + 0.5, DARK)
		glow(
			"lift head light",
			mx - H - 0.52,
			top + 0.3,
			cz - H - 0.52,
			mx + H + 0.52,
			top + 0.7,
			cz + H + 0.52
		)

		local model = r.Instance.new("Model")
		model.Name = `Lift {t.name}`
		model:SetAttribute("Lift", t.name)
		model:AddTag(Config.tag)
		model.ModelStreamingMode = r.Enum.ModelStreamingMode.Persistent
		model.Parent = k.unit

		for _, face in { "o", "i" } do
			local x = if face == "o" then outer else innerX
			local into = if x > mx then -1 else 1 -- towards the middle of the shaft
			local open = {}
			for index, y in stops do
				if table.find(Config.doors[index], face) then
					table.insert(open, { index = index, y = y })
				end
			end
			for _, e in { -1, 1 } do
				wall(x, cz + e * D, x + into * 0.3, cz + e * H, 0, top)
			end
			local low = 0
			for _, stop in open do
				local y = stop.y
				wall(x, cz - D, x + into * 0.3, cz + D, low, y - 1)
				box("lift sill", x, y - 1, cz - D, x + into * 0.3, y, cz + D, DARK)
				low = y + Config.height
				local H9 = Config.height
				local doorway = CF.new(x + into * 0.15, y + H9 / 2, cz)
				-- Two leaves of glass with a pale stile at their meeting edges; each draws back into its jamb.
				for _, e in { -1, 1 } do
					local leaf = box(
						"lift door",
						x + into * 0.05,
						y,
						cz,
						x + into * 0.25,
						y + H9,
						cz + e * D,
						GLASS,
						"Glass"
					)
					leaf.Transparency, leaf.CastShadow, leaf.CollisionGroup = 0.55, false, Config.group
					local stile = box(
						"lift door stile",
						x - into * 0.02,
						y,
						cz + e * 0.05,
						x + into * 0.32,
						y + H9,
						cz + e * 0.4,
						FRAME,
						"Metal",
						false
					)
					for _, piece in { leaf, stile } do
						piece:SetAttribute("LiftStop", stop.index)
						piece:SetAttribute("Home", piece.CFrame)
						piece:SetAttribute("Slide", V.new(0, 0, e))
						piece:SetAttribute("Wide", D)
						piece.Parent = model
					end
					stile:SetAttribute("Stile", true)
					if e == 1 then
						leaf:SetAttribute("Doorway", doorway)
					end
				end
				-- The frame: thick and pale, lined with one thin tube. The sides and the top of the tube meet at the corners,
				-- and it glows low enough to keep its colour.
				local out = x - into * 0.7
				local thin, inner = 0.07, D + 0.1
				local high = y + H9 + 0.02 + thin
				for _, e in { -1, 1 } do
					box("lift jamb", x, y, cz + e * D, out, y + H9, cz + e * (D + 0.9), FRAME, "Metal", false)
					tube(
						"lift door light",
						out,
						y,
						cz + e * inner,
						out - into * thin,
						high,
						cz + e * (inner + thin),
						dim(accent)
					):SetAttribute("LiftFrame", stop.index)
				end
				box(
					"lift header",
					x,
					y + H9,
					cz - D - 0.9,
					out,
					y + H9 + 1.4,
					cz + D + 0.9,
					FRAME,
					"Metal",
					false
				)
				tube(
					"lift door light",
					out,
					high - thin,
					cz - inner,
					out - into * thin,
					high,
					cz + inner,
					dim(accent)
				):SetAttribute("LiftFrame", stop.index)
				local facing = if into < 0 then "Right" else "Left"
				-- The call panel beside the door, off the way in: a large square button and what the car is doing.
				-- On the side towards the mouth of the hall below: the other side of the door is solid there.
				-- Narrow on the roof, between the door and the wing wall, where no sign is needed.
				local roofed = stop.index == #stops
				local broad = if roofed then 1.8 else 3.4
				local z0 = if way > 0 then cz + D + 1 else cz - D - 1 - broad
				local z1 = z0 + broad
				local bz = (z0 + z1) / 2 -- the button sits in the middle
				-- Where a core wall stands right behind a door, it is opened for the door and the panel.
				if face == "i" and not roofed then
					carve(
						V.new(math.min(innerX, innerX - side * 4), y + 0.02, math.min(cz - D - 0.9, z0 - 0.3)),
						V.new(math.max(innerX, innerX - side * 4), y + 12, math.max(cz + D + 0.9, z1 + 0.3)),
						"corner",
						{ skirting = 0.06, ["floor zone"] = 0.12 }
					)
				end
				box("lift call post", x, y, bz - 0.3, x - into * 0.3, y + 2, bz + 0.3, DARK, "Metal", false)
				local post = box(
					"lift call",
					x,
					y + 2,
					bz - 0.9,
					x - into * 0.4,
					y + 5.6,
					bz + 0.9,
					DARK,
					"Metal",
					false
				)
				post:SetAttribute("LiftCall", stop.index)
				post.Parent = model
				local face = x - into * 0.4
				for _, v in { 2.4, 3.8 } do
					tube(
						"lift call light",
						face,
						y + v,
						bz - 0.63,
						face - into * 0.12,
						y + v + 0.14,
						bz + 0.57,
						accent
					):SetAttribute("LiftFrame", stop.index)
				end
				for _, z in { bz - 0.63, bz + 0.43 } do
					tube("lift call light", face, y + 2.54, z, face - into * 0.12, y + 3.8, z + 0.14, accent):SetAttribute(
						"LiftFrame",
						stop.index
					)
				end
				local small = box(
					"lift display",
					face,
					y + 4.3,
					bz - 0.8,
					face - into * 0.08,
					y + 5.3,
					bz + 0.8,
					DARK,
					"SmoothPlastic",
					false
				)
				small:SetAttribute("LiftPanel", stop.index)
				small:SetAttribute("Face", facing)
				small.Parent = model
				-- Where the car is, and the sign, above the button at the height of the eyes.
				if not roofed then
					box("lift board", x, y + 5.6, z0, x - into * 0.4, y + 8.3, z1, DARK, "Metal", false)
					local show = box(
						"lift display",
						face,
						y + 5.75,
						z0 + 0.2,
						face - into * 0.08,
						y + 6.75,
						z1 - 0.2,
						DARK,
						"SmoothPlastic",
						false
					)
					show:SetAttribute("LiftDisplay", stop.index)
					show:SetAttribute("Face", facing)
					show.Parent = model
					sign(V.new(face - into * 0.45, y + 7.55, bz), V.new(-into, 0, 0), 0.9)
				end
			end
			wall(x, cz - D, x + into * 0.3, cz + D, low, top)
		end

		-- On the tower's own face towards the middle, above the wall-run height and beside the company's mark:
		-- "LIFT" and where the car is, to be read from the street.
		local fx = if side > 0 then t.box[3] else t.box[1]
		local fz = cz + (if cz < 0 then 15 else -15)
		local base = stops[Config.street]
		sign(V.new(fx + side * 0.6, base + 23.2, fz), V.new(side, 0, 0), 2.8)
		local board = box("lift board", fx, base + 19.3, fz - 4, fx + side * 0.5, base + 21.4, fz + 4, DARK)
		board.CanCollide = false
		local where = box(
			"lift display",
			fx + side * 0.5,
			base + 19.5,
			fz - 3.6,
			fx + side * 0.58,
			base + 21.2,
			fz + 3.6,
			DARK,
			"SmoothPlastic",
			false
		)
		where:SetAttribute("LiftDisplay", 0)
		where:SetAttribute("Face", if side > 0 then "Right" else "Left")
		where.Parent = model

		-- The car, parked at the street. Open towards the doors, glazed on the other two sides.
		local y = stops[Config.street]
		local h = Config.half
		local function car(name, x0, y0, z0, x1, y1, z1, rgb, material: string?, solid: boolean?)
			local made = box(name, x0, y0, z0, x1, y1, z1, rgb, material, solid)
			made:SetAttribute("Home", made.CFrame)
			made.Parent = model
			return made
		end
		car("lift floor", mx - h, y - 1, cz - h, mx + h, y, cz + h, DARK, "DiamondPlate"):SetAttribute(
			"LiftState",
			true
		)
		car("lift roof", mx - h, y + Config.height, cz - h, mx + h, y + Config.height + 0.6, cz + h, DARK)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				car(
					"lift post",
					mx + sx * h,
					y,
					cz + sz * h,
					mx + sx * (h - 0.8),
					y + Config.height,
					cz + sz * (h - 0.8),
					WARMWALL
				)
			end
		end
		-- One warm lamp in the ceiling, small and in a dark case, so that the cabin reads from outside.
		car(
			"lift lamp case",
			mx - 1.1,
			y + Config.height - 0.12,
			cz - 1.1,
			mx + 1.1,
			y + Config.height,
			cz + 1.1,
			DARK,
			nil,
			false
		)
		local ceiling = car(
			"lift lamp",
			mx - 0.6,
			y + Config.height - 0.2,
			cz - 0.6,
			mx + 0.6,
			y + Config.height - 0.12,
			cz + 0.6,
			{ 235, 190, 135 },
			"Neon",
			false
		)
		ceiling.CastShadow = false
		k.light(ceiling, WARM, 14, 1.4)
		for _, e in { -1, 1 } do
			car("lift kick", mx - h + 0.8, y, cz + e * h, mx + h - 0.8, y + 1.5, cz + e * (h - 0.3), WARMWALL)
			local pane = car(
				"lift pane",
				mx - h + 0.8,
				y + 1.5,
				cz + e * (h - 0.05),
				mx + h - 0.8,
				y + Config.height,
				cz + e * (h - 0.2),
				GLASS,
				"Glass"
			)
			pane.Transparency, pane.CastShadow, pane.CollisionGroup = 0.75, false, Config.group
		end
		-- Where the car is, over each of its two open sides: clear of the way out and of what is aimed at through the
		-- glass.
		for _, e in { -1, 1 } do
			local show = car(
				"lift display",
				mx + e * (h - 0.35),
				y + Config.height - 1.1,
				cz - 2,
				mx + e * (h - 0.2),
				y + Config.height - 0.1,
				cz + 2,
				DARK,
				"SmoothPlastic",
				false
			)
			show:SetAttribute("LiftDisplay", 0)
			show:SetAttribute("Face", if e > 0 then "Left" else "Right")
		end
		-- The car's two controls have no place of their own: each client shows them in front of its own eyes.
		for _, b in { "up", "down" } do
			local button =
				car("lift button", mx - 0.2, y + 4, cz - 0.2, mx + 0.2, y + 4.4, cz + 0.2, DARK, nil, false)
			button.Transparency, button.CastShadow = 1, false
			button:SetAttribute("LiftButton", b)
		end

		-- The gallery, 12 clear: a floor, piers, a sill to crouch behind with wide gaps, and two stairs to the roof.
		local rcx, rcz = (rx0 + rx1) / 2, (rz0 + rz1) / 2
		local alongX = t.name ~= "TESSUM"
		local holes = {}
		for _, e in { -1, 1 } do
			local low, dir, xs, zs
			if alongX then
				local z = cz + e * (if t.name == "KALLUM" then 16 else 18)
				local d = -e
				low, dir = { rcx - d * 14, z }, { d, 0 }
				xs, zs = { rcx - 14, rcx + 14 }, { z - 5, z + 5 }
			else
				local x = rcx - 8
				low, dir = { x, cz + e * 36 }, { 0, -e }
				xs, zs =
					{ x - 5, x + 5 }, { math.min(cz + e * 36, cz + e * 8), math.max(cz + e * 36, cz + e * 8) }
			end
			k.stair("lift stair", low, dir, gallery, roof - gallery, 28, 10, PALE, EDGE)
			table.insert(holes, { xs[1], zs[1], xs[2], zs[2] })
		end
		table.insert(holes, { mx - H, cz - H, mx + H, cz + H })
		-- A slab over the whole rectangle with the holes left out, in strips along x.
		local function slab(name, y0, y1, without, rgb)
			local cuts = { rz0, rz1 }
			for _, hole in without do
				table.insert(cuts, math.clamp(hole[2], rz0, rz1))
				table.insert(cuts, math.clamp(hole[4], rz0, rz1))
			end
			table.sort(cuts)
			for i = 1, #cuts - 1 do
				local za, zb = cuts[i], cuts[i + 1]
				if zb - za < 0.05 then
					continue
				end
				local gaps = {}
				for _, hole in without do
					if hole[2] < zb - 0.01 and hole[4] > za + 0.01 then
						table.insert(gaps, { hole[1], hole[3] })
					end
				end
				table.sort(gaps, function(p, q)
					return p[1] < q[1]
				end)
				local at = rx0
				for _, gap in gaps do
					if gap[1] - at > 0.05 then
						box(name, at, y0, za, math.min(gap[1], rx1), y1, zb, rgb, "Concrete")
					end
					at = math.max(at, gap[2])
				end
				if rx1 - at > 0.05 then
					box(name, at, y0, za, rx1, y1, zb, rgb, "Concrete")
				end
			end
		end
		slab("gallery floor", gallery - 2, gallery, { { mx - H, cz - H, mx + H, cz + H } }, FLOOR)
		slab("roof deck", roof - 2.4, roof, holes, ROOF)
		for _, sx in { rx0 + 1.53, rx1 - 1.53 } do
			for _, sz in { rz0 + 1.5, rz1 - 1.5, rcz } do
				-- None where the shaft stands.
				if math.abs(sx - mx) > H + 1.5 or math.abs(sz - cz) > H + 1.5 then
					box("gallery pier", sx - 1.5, gallery, sz - 1.5, sx + 1.5, roof - 2.4, sz + 1.5, DARK)
				end
			end
		end
		-- The edge of the gallery and of the roof: cover, with two lit gaps on the roof for whoever wants to look down.
		local function rim(name, y0, y1, deep, gaps: boolean)
			for _, z in { rz0, rz1 } do
				local into = if z == rz0 then deep else -deep
				if gaps then
					for _, run in { { rx0, rcx - 4 }, { rcx + 4, rx1 } } do
						box(name, run[1], y0, z, run[2], y1, z + into, EDGE, "Concrete")
					end
					glow("lookout light", rcx - 4, y0, z + into, rcx + 4, y0 + 0.2, z + into * 1.2)
				else
					box(name, rx0, y0, z, rx1, y1, z + into, EDGE, "Concrete")
				end
			end
			for _, x in { rx0, rx1 } do
				local into = if x == rx0 then deep else -deep
				local runs = { { rz0 + deep, rz1 - deep } }
				if math.min(x, x + into) < mx + H and math.max(x, x + into) > mx - H then
					runs = { { rz0 + deep, cz - H - 1 }, { cz + H + 1, rz1 - deep } }
				end
				for _, run in runs do
					box(name, x, y0, run[1], x + into, y1, run[2], EDGE, "Concrete")
				end
			end
		end
		rim("gallery sill", gallery, gallery + 3, 1, false)
		rim("roof parapet", roof, roof + 3.4, 3, true)
		-- Two wing walls, so that whoever arrives is not seen from the whole roof.
		for _, e in { -1, 1 } do
			-- Outside the call panel.
			box("lift wing", innerX, roof, cz + e * 7.2, innerX - side * 5, roof + 6, cz + e * 8.2, DARK)
		end
		lamp(rcx, roof - 2.7, cz, { 255, 222, 182 }, 40)
		-- One warm light over the way out of the lift.
		local over = box(
			"lift lamp",
			innerX - side * 0.3,
			top - 0.5,
			cz - 0.4,
			innerX - side * 0.6,
			top - 0.2,
			cz + 0.4,
			WARM,
			"Neon",
			false
		)
		over.CastShadow = false
		k.light(over, WARM, 30, 1.2)
		-- The way out of the lift onto the roof is kept clear of the crown.
		carve(
			V.new(math.min(innerX, innerX - side * 11), roof, cz - D),
			V.new(math.max(innerX, innerX - side * 11), roof + 9, cz + D),
			"corner"
		)
		-- Two big blocks to fight from, one by each lookout.
		for _, e in { -1, 1 } do
			local z = if e < 0 then rz0 + 9 else rz1 - 9
			box("roof cover", rcx - 3.5, roof, z - 1.2, rcx + 3.5, roof + 4.2, z + 1.2, BLOCK, "Concrete")
		end
	end
	-- A moving group that was cut away whole leaves nothing to move.
	for _, item in moving:GetDescendants() do
		if
			item:IsA("Model")
			and item.Parent.Name == "Moving"
			and not item:FindFirstChildWhichIsA("BasePart", true)
		then
			item:Destroy()
		end
	end
end
